@tool
class_name SpectralSpider
extends CharacterBody2D

signal died
signal combat_started
signal defeat_finished
signal silk_requested(origin: Vector2, aim: Vector2, targets: Dictionary)
signal summon_requested
signal landed

@export_group("Resistencia")
@export_range(1, 1000, 1) var hits_to_defeat: int = 100
@export var random_seed: int = 0
@export var gravity: float = 1450.0
@export var horizontal_limits := Vector2(448, 1856)
@export_group("Presentación")
@export var ghost_duration: float = 2.5
@export var departure_duration: float = 0.6
@export var transformation_duration: float = 0.85
@export var defeat_duration: float = 1.6
@export var decision_pause: float = 0.50
@export_group("Patas")
@export var leg_preparation: float = 0.70
@export var leg_duration: float = 0.38
@export var leg_recovery: float = 1.35
@export var leg_attack_distance: float = 480.0
@export var leg_damage: int = 2
@export var leg_radius: float = 22.0
@export_group("Salto")
@export var jump_preparation: float = 0.50
@export var jump_impulse: float = 720.0
@export var jump_reach: float = 360.0
@export var landing_recovery: float = 1.50
@export_group("Seda e invocación")
@export var web_preparation: float = 0.65
@export var web_duration: float = 0.40
@export var web_recovery: float = 1.35
@export var summon_duration: float = 1.25
@export var summon_recovery: float = 3.5
@export var summon_cooldown: float = 18.0
@export var attacks_between_summons: int = 4
@export var minions_present: int = 0

@onready var art: AnimatedSprite2D = $Facing/Art
@onready var ghost: AnimatedSprite2D = $Ghost
@onready var timeline: AnimationPlayer = $Timeline
@onready var strike_point: Marker2D = $Facing/StrikePoint
@onready var mouth: Marker2D = $Facing/Mouth
@onready var hit_response: EnemyHitResponse = $HitResponse
@onready var poison_effect: AnimatedSprite2D = $PoisonEffect
var player: Elizabeth
var remaining_hits: int = 100
var dead: bool = false
var active: bool = false
var state: StringName = &"staged"
var facing: int = -1
var _elapsed: float = 0
var _duration: float = 0
var _clock: float = 0
var _jump_x: float = 0
var _event_issued: bool = false
var _hit_players: Dictionary = {}
var _normals: int = 0
var _summon_wait: float = 3.0
var _last_attack: StringName
var _rng := RandomNumberGenerator.new()
var _cancelled: bool = false
var _poison_elapsed: float = -1
var _poison_tick: int = 1
var _poison_origin := Vector2.ZERO
var _stun_left: float = 0


func _ready() -> void:
	if Engine.is_editor_hint(): return
	remaining_hits = hits_to_defeat
	if random_seed == 0: _rng.randomize()
	else: _rng.seed = random_seed
	ghost.hide()
	poison_effect.hide()
	poison_effect.animation_finished.connect(poison_effect.hide)
	_enable_parts(false)


func begin(hero: Elizabeth) -> void:
	player = hero
	active = true
	_enter(&"ghost", ghost_duration)


func can_attack() -> bool:
	return active and not dead and not _cancelled and is_instance_valid(player) and not player.dead and state not in [&"staged", &"ghost", &"depart", &"transform"]


func vulnerable() -> bool:
	return can_attack()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or _cancelled or not active: return
	if not is_instance_valid(player) or player.dead:
		cancel_attacks()
		return
	_clock += delta
	if dead:
		_step_defeat(delta)
		return
	_tick_poison(delta)
	if dead: return
	if _stun_left > 0:
		_stun_left = maxf(0, _stun_left - delta)
		velocity.x = 0
		_move(delta)
		if _stun_left <= 0: art.play()
		return
	var old_point: Vector2 = strike_point.global_position
	var old_elapsed: float = _elapsed
	_elapsed += delta
	_summon_wait = maxf(0, _summon_wait - delta)
	if state in [&"ghost", &"depart", &"transform"]:
		ghost.position.y = -8.0 + sin(_clock * 2.4) * 4.0 if state == &"ghost" else -8.0
		if _elapsed >= _duration:
			if state == &"ghost": _enter(&"depart", departure_duration)
			elif state == &"depart": _enter(&"transform", transformation_duration)
			else:
				_enable_parts(true)
				_enter(&"recover", 0.55)
				combat_started.emit()
		return
	if state == &"jump":
		velocity.x = _jump_x
		if velocity.y >= 0: _enter(&"fall", jump_impulse / gravity)
	elif state == &"fall": velocity.x = _jump_x
	else: velocity.x = 0
	_move(delta)
	if state in [&"jump", &"fall"]:
		# The body and travelling legs are safe to pass through, even in the air.
		if is_on_floor():
			_enter(&"land", landing_recovery)
			landed.emit()
		return
	if state == &"leg_strike":
		timeline.seek(clampf(_elapsed / maxf(_duration, 0.01), 0, 1) * timeline.current_animation_length, true)
		var first: float = _duration * 0.25
		if _elapsed >= first and old_elapsed <= _duration:
			var from: Vector2 = old_point.lerp(strike_point.global_position, clampf((first - old_elapsed) / maxf(delta, 0.0001), 0, 1))
			_damage_swept(from, strike_point.global_position, Vector2.ONE * leg_radius * 2, leg_damage)
	elif state == &"web" and not _event_issued and _elapsed >= _duration * 0.5:
		_event_issued = true
		silk_requested.emit(mouth.global_position, player.body.global_position, _hit_players)
	elif state == &"summon" and not _event_issued and _elapsed >= _duration * 0.6:
		_event_issued = true
		_summon_wait = summon_cooldown
		_normals = 0
		summon_requested.emit()
	if _elapsed < _duration: return
	match state:
		&"idle": _choose_attack()
		&"leg_prepare": _enter(&"leg_strike", leg_duration)
		&"leg_strike": _normals += 1; _enter(&"leg_recover", leg_recovery)
		&"jump_prepare":
			var destination: float = clampf(player.global_position.x, global_position.x - jump_reach, global_position.x + jump_reach)
			destination = clampf(destination, get_parent().global_position.x + horizontal_limits.x, get_parent().global_position.x + horizontal_limits.y)
			_jump_x = (destination - global_position.x) / (2.0 * jump_impulse / gravity)
			velocity = Vector2(_jump_x, -jump_impulse)
			_normals += 1
			_enter(&"jump", jump_impulse / gravity)
		&"web_prepare": _enter(&"web", web_duration)
		&"web": _normals += 1; _enter(&"recover", web_recovery)
		&"summon": _enter(&"recover", summon_recovery)
		_: _enter(&"idle", decision_pause * (0.75 if remaining_hits <= hits_to_defeat / 2 else 1.0))


func _move(delta: float) -> void:
	velocity.y = minf(950, velocity.y + gravity * delta)
	move_and_slide()
	if is_on_wall(): _jump_x = 0


func _choose_attack() -> void:
	_set_facing(-1 if player.global_position.x < global_position.x else 1)
	var choices: Array[StringName] = [&"leg", &"jump", &"web"]
	if absf(player.global_position.x - global_position.x) > leg_attack_distance: choices = [&"jump", &"web"]
	if minions_present == 0 and _summon_wait <= 0 and _normals >= attacks_between_summons: choices.append(&"summon")
	if choices.size() > 1 and _last_attack in choices: choices.erase(_last_attack)
	var choice: StringName = choices[_rng.randi_range(0, choices.size() - 1)]
	_last_attack = choice
	start_attack(choice)


func start_attack(kind: StringName) -> void:
	if not can_attack(): return
	_set_facing(-1 if player.global_position.x < global_position.x else 1)
	match kind:
		&"leg": _enter(&"leg_prepare", leg_preparation)
		&"jump": _enter(&"jump_prepare", jump_preparation)
		&"web": _enter(&"web_prepare", web_preparation)
		&"summon": _enter(&"summon", summon_duration)


func _set_facing(direction: int) -> void:
	facing = direction
	$Facing.scale.x = -float(direction)


func _enter(next: StringName, duration: float = 0.0) -> void:
	state = next
	_elapsed = 0
	_duration = duration
	_event_issued = false
	ghost.visible = next in [&"ghost", &"depart"]
	art.visible = not ghost.visible
	var clip: StringName = next
	if next == &"ghost": clip = &"idle"
	elif next == &"depart": clip = &"depart"
	elif next in [&"recover", &"leg_recover"]: clip = &"recover"
	var sprite: AnimatedSprite2D = ghost if ghost.visible else art
	if not sprite.sprite_frames.has_animation(clip): clip = &"idle"
	sprite.stop()
	sprite.speed_scale = 1.0
	if duration > 0 and not sprite.sprite_frames.get_animation_loop(clip):
		var exposures: float = 0
		for i: int in sprite.sprite_frames.get_frame_count(clip): exposures += sprite.sprite_frames.get_frame_duration(clip, i)
		sprite.speed_scale = exposures / sprite.sprite_frames.get_animation_speed(clip) / duration
	sprite.play(clip)
	if next in [&"leg_strike", &"jump", &"web"]: _hit_players = {}
	if next == &"leg_strike":
		timeline.play(&"stab")
		timeline.pause()
		timeline.seek(0, true)
	else:
		timeline.stop()
		strike_point.position = Vector2(-110, -160)


func _damage_swept(from: Vector2, to: Vector2, size: Vector2, damage: int) -> void:
	if state != &"leg_strike" or not can_attack() or _stun_left > 0: return
	var shape := RectangleShape2D.new()
	shape.size = size
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.collision_mask = 2
	var steps: int = maxi(1, ceili(from.distance_to(to) / 12.0))
	for i: int in range(steps + 1):
		query.transform = Transform2D(0, from.lerp(to, float(i) / steps))
		for result: Dictionary in get_world_2d().direct_space_state.intersect_shape(query, 8):
			var hero := result.collider as Elizabeth
			if not is_instance_valid(hero) or hero.dead or _hit_players.has(hero.get_instance_id()): continue
			var wall := PhysicsRayQueryParameters2D.create(query.transform.origin, hero.body.global_position, 1)
			if not get_world_2d().direct_space_state.intersect_ray(wall).is_empty(): continue
			if hero.receive_hit(query.transform.origin, damage): _hit_players[hero.get_instance_id()] = true


func _enable_parts(enabled: bool) -> void:
	for part: Area2D in $Facing/Parts.get_children(): part.collision_layer = 8 if enabled else 0


func receive_hit(origin: Vector2 = Vector2.INF, damage: int = 1, with_reaction: bool = true) -> bool:
	if not vulnerable(): return false
	remaining_hits = maxi(0, remaining_hits - maxi(1, damage))
	GameAudio.enemy_damaged()
	if with_reaction: hit_response.flash()
	if remaining_hits == 0:
		dead = true
		_enable_parts(false)
		_poison_elapsed = -1
		_stun_left = 0
		poison_effect.hide()
		velocity.x = 0
		_enter(&"defeat" if is_on_floor() else &"defeat_air", defeat_duration)
		died.emit()
	return true


func receive_poison(origin: Vector2) -> bool:
	if not vulnerable() or _poison_elapsed >= 0: return false
	_poison_elapsed = 0
	_poison_tick = 1
	_poison_origin = origin
	_stun_left = 1.0
	art.pause()
	poison_effect.show()
	poison_effect.play(&"impact")
	return true


func _tick_poison(delta: float) -> void:
	if _poison_elapsed < 0: return
	_poison_elapsed += delta
	while _poison_tick <= 6 and _poison_elapsed + 0.00001 >= _poison_tick:
		_poison_tick += 1
		receive_hit(_poison_origin, 1, false)
		if dead: return
		poison_effect.show()
		poison_effect.stop()
		poison_effect.play(&"impact")
	if _poison_elapsed >= 6: _poison_elapsed = -1


func _step_defeat(delta: float) -> void:
	_move(delta)
	if state == &"defeat_air":
		if is_on_floor(): _enter(&"defeat", defeat_duration)
		return
	_elapsed += delta
	if _elapsed >= defeat_duration:
		active = false
		state = &"finished"
		defeat_finished.emit()


func cancel_attacks() -> void:
	_cancelled = true
	active = false
	_enable_parts(false)
	velocity = Vector2.ZERO
	_poison_elapsed = -1
	_stun_left = 0
	art.pause()
	ghost.pause()
	poison_effect.hide()
