class_name DeliveryBoss
extends CharacterBody2D
## New full-body bosses. Arena/reward contracts are independent of artwork.
signal died
signal defeat_finished
signal combat_started
signal phase_changed(phase: int)
signal ground_impact(point: Vector2)
signal hit_presented
signal guarded(origin: Vector2)
signal poison_blocked
signal tree_ready

const HEART_PICKUP := preload("res://scenes/items/healing_pickup.tscn")
@export_enum("hare", "blemio", "spider", "dark") var species: String = "hare"
@export var hits_to_defeat: int = 60
@export var phase_thresholds: PackedInt32Array = PackedInt32Array([30])
@export var horizontal_limits := Vector2(-640, 1536)
@export var movement_speed: float = 100.0
@export var attack_distance: float = 180.0
@export var attack_damage: int = 1
@export var intro_duration: float = 1.2
@export var recovery_duration: float = 1.2
@export var gravity: float = 1450.0
@export var jump_impulse: float = 620.0
@export var artwork_scale: float = 0.65
@export var source_faces_right: bool = false
@export var external_npc_interaction: bool = false
@export var shield_recoil_duration: float = 0.18
@export_range(1.0, 60.0) var heart_interval: float = 16.0

@onready var art: AnimatedSprite2D = $Facing/Art
@onready var body: CollisionShape2D = $Body
@onready var tree: Sprite2D = get_node_or_null("Tree") as Sprite2D
var player: Elizabeth
var hero: Elizabeth:
	get: return player
	set(value): player = value
var remaining_hits: int = 60
var dead: bool = false
var active: bool = false
var suspended: bool = false
var phase: int = 1
var facing: int = -1
var state: StringName = &"staged"
var strike_active: bool = false
var _elapsed: float = 0.0
var _duration: float = 1.0
var _action: StringName = &"attack"
var _turn: int = 0
var _combo_remaining: int = 0
var _emitted: bool = false
var _finished: bool = false
var _jump_direction: float = 0.0
var _targets: Dictionary = {}
var _shots: Array[WeakRef] = []
var _flash_left: float = 0.0
var _stun_remaining: float = 0.0
var _poison_elapsed: float = -1.0
var _poison_tick: int = 1
var _heart_wait: float = 0.0
var _arena_heart: HealingPickup

func _ready() -> void:
	remaining_hits = hits_to_defeat
	art.scale = Vector2.ONE * artwork_scale
	collision_layer = 0
	art.play(&"idle")
	if tree != null: tree.hide()

func begin(target: Elizabeth) -> void:
	player = target
	active = true
	suspended = false
	_heart_wait = heart_interval * 0.7
	show()
	_face_player()
	_enter(&"intro", &"idle", intro_duration)

func _physics_process(delta: float) -> void:
	if suspended or not active: return
	if not is_instance_valid(player) or player.dead:
		cancel_attacks()
		return
	_flash_left = maxf(0, _flash_left - delta)
	art.self_modulate = Color(1.6, 1.6, 1.6) if _flash_left > 0 else Color.WHITE
	if dead:
		_elapsed += delta
		velocity.x = 0
		_move(delta)
		if _elapsed >= _duration and is_on_floor() and not _finished:
			_finished = true
			strike_active = false
			if species == "dark":
				restore_tree()
				tree_ready.emit()
			defeat_finished.emit()
		return
	_tick_poison(delta)
	if dead: return
	if state != &"intro": _tick_heart(delta)
	if _stun_remaining > 0:
		_stun_remaining = maxf(0, _stun_remaining - delta)
		velocity.x = 0
		_move(delta)
		return
	_elapsed += delta
	strike_active = false
	match state:
		&"intro":
			velocity.x = 0
			if _elapsed >= _duration:
				collision_layer = 8
				_enter(&"recover", &"idle", 0.6)
				combat_started.emit()
		&"recover":
			velocity.x = 0
			if _elapsed >= _duration: _choose_action()
		&"walk":
			_face_player()
			var distance: float = absf(player.global_position.x - global_position.x)
			velocity.x = facing * movement_speed
			if species == "dark" and distance < 210: velocity.x *= -1
			if distance <= attack_distance:
				_start_attack()
			elif _elapsed >= _duration or is_on_wall():
				if species == "blemio": _enter(&"recover", &"idle", 0.3)
				else: _start_attack()
		&"attack": _step_attack(delta)
		&"jump_prepare":
			velocity.x = 0
			if _elapsed >= _duration:
				velocity = Vector2(_jump_direction, -jump_impulse)
				_enter(&"jump", &"jump", jump_impulse / gravity if species == "hare" else 0.45)
		&"jump":
			velocity.x = _jump_direction
			if velocity.y >= 0 and art.sprite_frames.has_animation(&"fall") and art.animation != &"fall":
				play_clip(&"fall", jump_impulse / gravity if species == "hare" else 0.4)
		&"hurt":
			velocity.x = 0
			if _elapsed >= _duration: _enter(&"recover", &"idle", 0.45)
	_move(delta)
	if state == &"jump" and is_on_floor() and _elapsed > 0.12:
		velocity.x = 0
		_targets.clear()
		_damage_area(Vector2(0,-24), Vector2(220,48))
		ground_impact.emit(global_position)
		var landing_clip := &"land" if art.sprite_frames.has_animation(&"land") else &"idle"
		_enter(&"recover", landing_clip, recovery_duration)
		if species == "hare": art.speed_scale *= maxf(1.0, recovery_duration / 0.65)

func _choose_action() -> void:
	_face_player()
	_turn += 1
	_combo_remaining = phase if species in ["blemio", "dark"] else (2 if species == "hare" and phase > 1 else 1)
	if species in ["hare", "spider"] and _turn % 3 == 0 and is_on_floor():
		var destination: float = clampf(to_local(player.global_position).x, -340, 340)
		_jump_direction = destination * gravity / (2.0 * jump_impulse)
		_enter(&"jump_prepare", &"jump_prepare" if species == "hare" else &"idle", 0.72 if species == "hare" else 0.55)
		return
	_action = &"scratch" if species == "hare" and _turn % 2 == 0 else &"attack"
	if species != "hare" and absf(player.global_position.x - global_position.x) > attack_distance:
		_enter(&"walk", &"walk", 1.5)
	else: _start_attack()

func _start_attack() -> void:
	_face_player()
	_targets.clear()
	_emitted = false
	velocity.x = 0
	var duration: float = clampf(_clip_duration(_action), 0.8, 1.5)
	_enter(&"attack", _action, duration)

func _step_attack(_delta: float) -> void:
	var progress: float = _elapsed / _duration
	strike_active = progress >= 0.34 and progress <= 0.68
	if species == "blemio": strike_active = art.frame in [4, 5, 6]
	if species == "dark":
		if not _emitted: _face_player()
		strike_active = art.frame >= 4
	velocity.x = facing * 340.0 if species == "hare" and _action == &"attack" and strike_active else 0.0
	if strike_active:
		if species == "dark":
			if not _emitted:
				_emitted = true
				_cast.call_deferred()
		else:
			var center := Vector2(facing * (105 if species != "spider" else 145), -90)
			var size := Vector2(130, 120) if species != "spider" else Vector2(140, 150)
			if species == "blemio":
				center = Vector2(facing * 59, -129)
				size = Vector2(64, 54)
			_damage_area(center, size)
	if _elapsed >= _duration:
		_combo_remaining -= 1
		if _combo_remaining > 0:
			if species == "hare": _action = &"scratch"
			_start_attack()
		else:
			_enter(&"recover", &"idle", recovery_duration + (0.45 if species == "dark" else 0.0))

func _damage_area(center: Vector2, size: Vector2) -> void:
	var shape := RectangleShape2D.new()
	shape.size = size
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0, global_position + center)
	query.collision_mask = 2
	for result: Dictionary in get_world_2d().direct_space_state.intersect_shape(query, 8):
		var target := result.collider as Elizabeth
		if target == null or _targets.has(target.get_instance_id()) or EncounterLimit.is_protected(target): continue
		if target.receive_hit(global_position, attack_damage): _targets[target.get_instance_id()] = true

func _cast() -> void:
	if dead or suspended or not active or state != &"attack" or not is_instance_valid(player) or player.dead: return
	var projectile := DeliveryProjectile.new()
	projectile.appearance = "energy"
	projectile.damage = attack_damage
	var aim := player.body.global_position
	var reach: float = minf(108.0, absf(aim.x - global_position.x) * 0.75)
	var origin := global_position + Vector2(facing * reach, -244)
	if is_equal_approx(aim.x, origin.x): aim.x += facing * 2.0
	projectile.configure(self, player, origin, aim, 280 + phase * 25)
	_shots.append(weakref(projectile))
	projectile.spawn_in(get_parent())

func _move(delta: float) -> void:
	velocity.y = minf(950, velocity.y + gravity * delta)
	move_and_slide()
	position.x = clampf(position.x, horizontal_limits.x, horizontal_limits.y)

func _face_player() -> void:
	if is_instance_valid(player):
		facing = 1 if player.global_position.x > global_position.x else -1
	$Facing.scale.x = float(facing) if source_faces_right else -float(facing)

func _enter(next: StringName, clip: StringName, duration: float) -> void:
	state = next
	_elapsed = 0
	_duration = maxf(duration, 0.02)
	strike_active = false
	play_clip(clip, duration)

func _clip_duration(clip: StringName) -> float:
	if not art.sprite_frames.has_animation(clip): return 1.0
	var exposure: float = 0
	for index: int in art.sprite_frames.get_frame_count(clip): exposure += art.sprite_frames.get_frame_duration(clip, index)
	return exposure / maxf(art.sprite_frames.get_animation_speed(clip), 0.01)

func play_clip(clip: StringName, duration: float) -> void:
	if not art.sprite_frames.has_animation(clip): clip = &"idle"
	art.stop()
	art.speed_scale = _clip_duration(clip) / maxf(duration, 0.01)
	art.play(clip)

func can_attack() -> bool:
	return active and not suspended and not dead and is_instance_valid(player) and not player.dead

func vulnerable() -> bool:
	return can_attack() and state not in [&"staged", &"intro", &"audience"] and (species != "dark" or state == &"recover")

func receive_hit(origin: Vector2 = Vector2.INF, damage: int = 1, with_reaction: bool = true) -> bool:
	if not vulnerable():
		if species == "dark" and can_attack(): guarded.emit(origin)
		return false
	remaining_hits = maxi(0, remaining_hits - maxi(1, damage))
	GameAudio.enemy_damaged()
	if with_reaction:
		_flash_left = 0.10
		hit_presented.emit()
	var next_phase: int = 1
	for threshold: int in phase_thresholds:
		if remaining_hits <= threshold: next_phase += 1
	if next_phase != phase:
		phase = next_phase
		phase_changed.emit(phase)
	if remaining_hits == 0:
		dead = true
		collision_layer = 0
		velocity = Vector2.ZERO
		_cancel_projectiles()
		_remove_heart()
		_enter(&"defeat", &"defeat", maxf(1.2, _clip_duration(&"defeat")))
		died.emit()
	elif with_reaction and state == &"walk":
		_enter(&"hurt", &"hurt", 0.25)
	return true

func receive_poison(_origin: Vector2) -> bool:
	if not vulnerable():
		if species == "dark": poison_blocked.emit()
		return false
	_poison_elapsed = 0.0
	_poison_tick = 1
	_stun_remaining = 0.35
	return true

func _tick_poison(delta: float) -> void:
	if _poison_elapsed < 0: return
	_poison_elapsed += delta
	if _poison_tick <= 6 and _poison_elapsed >= _poison_tick:
		_poison_tick += 1
		receive_hit(Vector2.INF, 1, false)
	if _poison_elapsed >= 6: _poison_elapsed = -1

func restore_tree() -> void:
	_remove_heart()
	dead = true
	active = false
	remaining_hits = 0
	collision_layer = 0
	state = &"tree"
	art.hide()
	if tree != null: tree.show()
	show()

func _cancel_projectiles() -> void:
	for reference: WeakRef in _shots:
		var projectile: Node = reference.get_ref()
		if is_instance_valid(projectile): projectile.cancel()
	_shots.clear()

func _tick_heart(delta: float) -> void:
	if is_instance_valid(_arena_heart): return
	_heart_wait -= delta
	if _heart_wait > 0 or not player.is_on_floor(): return
	# Drop on a walkable surface to either side of Elizabeth. Prefer the
	# side away from the boss so that the pickup can be reached safely.
	var away := 1.0 if player.global_position.x > global_position.x else -1.0
	var feet := player.global_position
	var space := get_world_2d().direct_space_state
	for offset: float in [128.0 * away, -128.0 * away, 68.0 * away, -68.0 * away]:
		var top := feet + Vector2(offset, -48)
		if not space.intersect_ray(PhysicsRayQueryParameters2D.create(feet - Vector2(0, 48), top, 1)).is_empty(): continue
		var floor_hit := space.intersect_ray(PhysicsRayQueryParameters2D.create(top, top + Vector2(0, 100), 1))
		if floor_hit.is_empty() or floor_hit.normal.y > -0.7: continue
		var floor_point: Vector2 = floor_hit.position
		_arena_heart = HEART_PICKUP.instantiate() as HealingPickup
		_arena_heart.initial_pop = 0
		_arena_heart.cleanup_y = floor_point.y + 256.0
		_arena_heart.z_as_relative = false
		_arena_heart.z_index = 3
		_arena_heart.spawn_in.call_deferred(get_parent(), floor_point - Vector2(0, 1))
		_heart_wait = heart_interval
		return
	_heart_wait = 1.0

func _remove_heart() -> void:
	if is_instance_valid(_arena_heart): _arena_heart.queue_free()
	_arena_heart = null

func cancel_attacks() -> void:
	suspended = true
	active = false
	strike_active = false
	velocity = Vector2.ZERO
	_cancel_projectiles()
	_remove_heart()
	if is_instance_valid(art): art.pause()

func stop() -> void:
	cancel_attacks()

func _exit_tree() -> void:
	_cancel_projectiles()
	_remove_heart()
