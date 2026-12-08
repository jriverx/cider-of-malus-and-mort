@tool
class_name OchreArachnid
extends CharacterBody2D

signal died
signal emerged

@export_group("Resistencia")
@export_range(1, 100, 1) var hits_to_defeat: int = 6
@export var hurt_recovery: float = 0.25
@export var hurt_push: float = 80.0

@export_group("Movimiento")
@export var patrol_speed: float = 38.0
@export var chase_speed: float = 100.0
@export var acceleration: float = 650.0
@export var patrol_distance: float = 192.0
@export var detection_distance: float = 420.0
@export var lose_distance: float = 680.0
@export var gravity: float = 1450.0
@export var cleanup_y: float = 1800.0
## Global feet-position limits. Empty means unrestricted.
@export var movement_bounds := Rect2()
@export var turn_margin: float = 24.0
@export var minimum_turn_interval: float = 0.25
@export_enum("Izquierda:-1", "Derecha:1") var initial_direction: int = -1

@export_group("Saltos de contacto")
@export var jump_enabled: bool = true
@export var jump_distance: float = 160.0
@export var jump_impulse: float = 300.0
@export var jump_speed: float = 150.0
@export var preparation_duration: float = 0.20
@export var landing_duration: float = 0.18
@export var jump_cooldown: float = 0.55

@export_group("PresentaciÃƒÂ³n")
@export var animation_frames: SpriteFrames
@export var artwork_scale: float = 0.45
@export var frame_origin := Vector2(256, 448)
@export var walk_cycle_distance: float = 64.0
@export var footprint := Vector2(96, 64)
@export var body_size := Vector2(46, 50)
@export var corpse_duration: float = 0.9
@export_group("Aparición")
@export var emergence_frames: SpriteFrames
@export_range(0.4, 2, 0.05) var emergence_duration: float = 0.8

@onready var art: AnimatedSprite2D = $Presentation/Visual/Art
@onready var contact: EnemyContactDamage = $Contact
@onready var poison: EnemyPoisonStatus = $PoisonStatus
@onready var hit_response: EnemyHitResponse = $HitResponse
@onready var sleep_indicator: Sprite2D = $SleepIndicator
var remaining_hits: int = 6
var dead: bool = false
var facing: int = -1
var state: StringName = &"idle"
var _home := Vector2.ZERO
var _elapsed: float = 0.0
var _cooldown: float = 0.35
var _walk_phase: float = 0.0
var _jump_velocity: float = 0.0
var _suspended: bool = false
var _corpse_fading: bool = false
var _player: Elizabeth
var light_sleeping: bool = false
var _light_room: Node
var _sleep_clock: float = 0
var _turn_wait: float = 0
var _emergence_lit: bool = true
var _active_layer: int = 8


func _ready() -> void:
	sleep_indicator.scale = Vector2.ONE * 48.0 / sleep_indicator.texture.get_size()
	sleep_indicator.position = Vector2(10, -footprint.y - 20)
	sleep_indicator.hide()
	$Presentation/Visual.scale = Vector2.ONE * artwork_scale
	art.centered = false
	art.offset = -frame_origin
	if animation_frames != null: art.sprite_frames = animation_frames
	if emergence_frames != null:
		art.sprite_frames = art.sprite_frames.duplicate() as SpriteFrames
		art.sprite_frames.add_animation(&"emerge")
		art.sprite_frames.set_animation_loop(&"emerge", false)
		art.sprite_frames.set_animation_speed(&"emerge", 16)
		for i: int in emergence_frames.get_frame_count(&"emerge"):
			art.sprite_frames.add_frame(&"emerge", emergence_frames.get_frame_texture(&"emerge", i), emergence_frames.get_frame_duration(&"emerge", i))
	_set_facing(initial_direction)
	_enter(&"idle")
	if Engine.is_editor_hint(): return
	remaining_hits = hits_to_defeat
	_home = global_position
	_active_layer = collision_layer

func begin_emergence() -> void:
	if dead or _suspended: return
	velocity = Vector2.ZERO
	contact.active = false
	collision_layer = 0
	light_sleeping = false
	sleep_indicator.hide()
	_enter(&"emerge")


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint(): return
	if dead:
		_step_defeat(delta)
		return
	var hero := get_tree().get_first_node_in_group("player") as Elizabeth
	if is_instance_valid(hero) and hero.dead: suspend_attacks()
	if _suspended: return
	_turn_wait = maxf(0, _turn_wait - delta)
	if state == &"emerge":
		_elapsed += delta
		_move(delta)
		if _elapsed >= emergence_duration:
			collision_layer = _active_layer
			_enter(&"idle")
			contact.active = true
			if is_instance_valid(_light_room): set_room_light_state(_light_room, _emergence_lit)
			emerged.emit()
		return
	if light_sleeping:
		_sleep_clock += delta
		velocity.x = 0
		_jump_velocity = 0
		_player = null
		if state != &"sleep":
			_enter(&"sleep")
			art.frame = 0
		art.pause()
		$Presentation.position.y = 1.2 * sin(_sleep_clock * 1.7)
		_move(delta)
		_update_sleep_indicator()
		return
	if global_position.y > cleanup_y or (movement_bounds.has_area() and not movement_bounds.grow(256).has_point(global_position)):
		global_position = _home
		velocity = Vector2.ZERO
		_enter(&"idle")
	_cooldown = maxf(0, _cooldown - delta)
	if poison.is_paralyzed():
		velocity.x = move_toward(velocity.x, 0, acceleration * delta)
		_move(delta)
		return
	var target: Elizabeth = _target()
	var previous := global_position
	var grounded: bool = is_on_floor()
	match state:
		&"hurt":
			_elapsed += delta
			velocity.x = move_toward(velocity.x, 0, acceleration * delta)
			if _elapsed >= hurt_recovery: _enter(&"idle" if grounded else &"fall")
		&"prepare":
			velocity.x = 0
			_elapsed += delta
			# Once committed, a small step or crossing overhead does not cancel it.
			if _elapsed >= preparation_duration and grounded:
				if _safe_path(facing, absf(_jump_velocity) * 2.0 * jump_impulse / gravity):
					velocity = Vector2(_jump_velocity, -jump_impulse)
					_enter(&"jump")
				else:
					_cooldown = jump_cooldown
					_enter(&"idle")
		&"jump", &"fall":
			velocity.x = _jump_velocity
			if state == &"jump" and velocity.y >= 0: _enter(&"fall")
		&"land":
			velocity.x = 0
			_elapsed += delta
			if _elapsed >= landing_duration: _enter(&"idle")
		&"attack":
			_elapsed += delta
			velocity.x = facing * 75.0 if _elapsed > 0.25 and _elapsed < 0.5 and _safe_path(facing, 16) else 0.0
			if _elapsed >= 0.8:
				_cooldown = jump_cooldown
				_enter(&"idle")
		_:
			var direction: int = facing
			if target != null:
				var dx: float = target.global_position.x - global_position.x
				direction = (1 if dx > 0 else -1) if absf(dx) > turn_margin else 0
			elif global_position.x <= _home.x - patrol_distance: direction = 1
			elif global_position.x >= _home.x + patrol_distance: direction = -1
			if direction != 0 and not _safe_path(direction, 12):
				if target == null and _turn_wait <= 0 and _safe_path(-direction, 12): direction = -direction
				else: direction = 0
			if direction != 0 and direction != facing:
				if _turn_wait > 0: direction = 0
				else:
					_set_facing(direction)
					_turn_wait = minimum_turn_interval
			var desired: float = direction * (chase_speed if target != null else patrol_speed)
			velocity.x = move_toward(velocity.x, desired, acceleration * delta)
			var flight_time := 2.0 * jump_impulse / gravity
			var travel := minf(absf(target.global_position.x - global_position.x), jump_speed * flight_time) if target != null else 0.0
			if grounded and target != null and _cooldown <= 0 and absf(target.global_position.x - global_position.x) <= 80 and absf(target.global_position.y - global_position.y) < 80:
				_set_facing(1 if target.global_position.x > global_position.x else -1)
				velocity.x = 0
				_enter(&"attack")
			elif grounded and direction != 0 and jump_enabled and target != null and _cooldown <= 0 and travel > turn_margin and absf(target.global_position.x - global_position.x) <= jump_distance and _safe_path(facing, travel):
				_jump_velocity = facing * travel / flight_time
				velocity.x = 0
				_enter(&"prepare")
	_move(delta)
	if state in [&"jump", &"fall"] and is_on_floor():
		velocity.x = 0
		_cooldown = jump_cooldown
		_enter(&"land")
	elif not is_on_floor() and state in [&"idle", &"walk"]:
		_jump_velocity = velocity.x
		_enter(&"fall")
	if state in [&"idle", &"walk"]:
		_show_locomotion(absf(global_position.x - previous.x))


func _target() -> Elizabeth:
	if is_instance_valid(_player) and not _player.dead and not EncounterLimit.is_protected(_player) and absf(global_position.y - _player.global_position.y) <= 384 and global_position.distance_to(_player.global_position) <= lose_distance:
		return _player
	_player = null
	var candidate := get_tree().get_first_node_in_group("player") as Elizabeth
	if not is_instance_valid(candidate) or candidate.dead or EncounterLimit.is_protected(candidate): return null
	if global_position.distance_to(candidate.global_position) > detection_distance: return null
	if absf(global_position.y - candidate.global_position.y) > 384: return null
	var ray := PhysicsRayQueryParameters2D.create(global_position + Vector2(0, -body_size.y * 0.5), candidate.body.global_position, 1)
	if get_world_2d().direct_space_state.intersect_ray(ray).is_empty(): _player = candidate
	return _player


func _safe_path(direction: int, distance: float) -> bool:
	if direction == 0: return false
	var destination := global_position + Vector2(direction * distance, 0)
	if movement_bounds.has_area() and not movement_bounds.has_point(destination): return false
	var space := get_world_2d().direct_space_state
	var wall := PhysicsRayQueryParameters2D.create(global_position + Vector2(0, -body_size.y * 0.5), destination + Vector2(direction * body_size.x * 0.5, -body_size.y * 0.5), 1)
	if not space.intersect_ray(wall).is_empty(): return false
	for fraction: float in [0.5, 1.0]:
		var point := global_position.lerp(destination, fraction)
		var ray := PhysicsRayQueryParameters2D.create(point + Vector2(0, -24), point + Vector2(0, 48), 1)
		var floor_hit: Dictionary = space.intersect_ray(ray)
		if floor_hit.is_empty() or floor_hit.normal.y > -0.5: return false
	return true


func _move(delta: float) -> void:
	velocity.y = minf(950.0, velocity.y + gravity * delta)
	move_and_slide()
	if is_on_wall() and state in [&"jump", &"fall"]: _jump_velocity = 0


func _set_facing(direction: int) -> void:
	facing = -1 if direction < 0 else 1
	art.flip_h = facing > 0


func _show_locomotion(distance: float) -> void:
	if distance < 0.05:
		if state != &"idle": _enter(&"idle")
		return
	state = &"walk"
	_walk_phase = fposmod(_walk_phase + distance / walk_cycle_distance, 1.0)
	art.animation = &"walk"
	art.pause()
	var frame_position: float = _walk_phase * art.sprite_frames.get_frame_count(&"walk")
	art.set_frame_and_progress(int(frame_position), fposmod(frame_position, 1.0))


func _enter(next: StringName) -> void:
	state = next
	_elapsed = 0
	var clip: StringName = next
	if not art.sprite_frames.has_animation(clip): clip = &"idle"
	art.stop()
	art.speed_scale = 1.0
	var duration: float = 0.8 if next == &"attack" else emergence_duration if next == &"emerge" else preparation_duration if next == &"prepare" else landing_duration if next == &"land" else hurt_recovery if next == &"hurt" else 0.0
	if duration > 0:
		var exposures: float = 0
		for i: int in art.sprite_frames.get_frame_count(clip): exposures += art.sprite_frames.get_frame_duration(clip, i)
		art.speed_scale = exposures / art.sprite_frames.get_animation_speed(clip) / duration
	art.play(clip)


func receive_hit(hit_origin: Vector2 = Vector2.INF, damage: int = 1, with_reaction: bool = true) -> bool:
	if dead or _suspended or state == &"emerge": return false
	remaining_hits = maxi(0, remaining_hits - maxi(1, damage))
	GameAudio.enemy_damaged()
	if with_reaction: hit_response.flash()
	if remaining_hits == 0:
		dead = true
		_reset_sleep_pose()
		collision_layer = 0
		contact.active = false
		poison.clear()
		velocity.x *= 0.2
		_enter(&"defeat" if is_on_floor() else &"defeat_air")
		died.emit()
	elif with_reaction and not light_sleeping and hit_response.try_stagger():
		var away: int = -facing if not hit_origin.is_finite() else 1 if global_position.x >= hit_origin.x else -1
		velocity.x = away * hurt_push
		_enter(&"hurt")
	return true


func _step_defeat(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0, acceleration * delta)
	_move(delta)
	if state == &"defeat_air" and is_on_floor(): _enter(&"defeat")
	if state == &"defeat":
		_elapsed += delta
		if _elapsed >= corpse_duration and not _corpse_fading:
			_corpse_fading = true
			var fade := create_tween()
			fade.tween_property(self, "modulate:a", 0.0, 0.25)
			fade.tween_callback(queue_free)
	if global_position.y > cleanup_y: queue_free()


func receive_poison(origin: Vector2) -> bool:
	return poison.apply(origin) if not dead and not _suspended and state != &"emerge" else false


func can_deal_contact_damage() -> bool:
	if dead or _suspended or light_sleeping or state == &"emerge": return false
	var hero := get_tree().get_first_node_in_group("player") as Elizabeth
	return not is_instance_valid(hero) or not hero.dead


func suspend_attacks() -> void:
	if _suspended: return
	_suspended = true
	sleep_indicator.hide()
	contact.active = false
	poison.clear()
	velocity = Vector2.ZERO
	art.pause()


func occupied_rect() -> Rect2:
	return Rect2(global_position - Vector2(footprint.x * 0.5, footprint.y), footprint)


func set_room_light_state(room_owner: Node, is_lit: bool) -> void:
	if dead or _suspended: return
	_light_room = room_owner
	_emergence_lit = is_lit
	if state == &"emerge": return
	var sleep_now: bool = not is_lit
	if sleep_now == light_sleeping: return
	light_sleeping = sleep_now
	_player = null
	velocity.x = 0
	_jump_velocity = 0
	contact.active = not sleep_now
	if sleep_now:
		_sleep_clock = 0
		_enter(&"sleep")
		art.frame = 0
		art.pause()
	else:
		_reset_sleep_pose()
		_cooldown = maxf(_cooldown, 0.25)
		_enter(&"idle" if is_on_floor() else &"fall")
	_update_sleep_indicator()

func release_room_light(room_owner: Node) -> void:
	if _light_room != room_owner: return
	set_room_light_state(room_owner, true)
	_light_room = null

func _reset_sleep_pose() -> void:
	light_sleeping = false
	$Presentation.position.y = 0
	sleep_indicator.hide()

func _update_sleep_indicator() -> void:
	sleep_indicator.visible = light_sleeping and not dead and not _suspended
	if not sleep_indicator.visible: return
	sleep_indicator.position = Vector2(10, -footprint.y - 20 - sin(_sleep_clock * 1.5) * 3)
	sleep_indicator.modulate.a = 0.85 + 0.15 * sin(_sleep_clock * 1.5)
