@tool
class_name DevilFly
extends CharacterBody2D

signal died

@export_group("Resistencia")
@export_range(1, 100, 1) var hits_to_defeat: int = 6
@export_range(0.05, 1, 0.01) var hurt_recovery: float = 0.25
@export var hurt_push: float = 100.0

@export_group("Vuelo")
@export var detection_distance: float = 400.0
@export var lose_distance: float = 640.0
@export var patrol_speed: float = 45.0
@export var chase_speed: float = 145.0
@export var acceleration: float = 650.0
@export var patrol_radius := Vector2(100, 24)
@export var hover_distance: float = 160.0
@export var hover_height: float = 60.0
@export var flight_bounds := Rect2(-4096, -4096, 8192, 8192)
@export var cleanup_y: float = 1800.0

@export_group("Picadura")
@export var attack_distance: float = 175.0
@export var preparation_time: float = 0.40
@export var sting_time: float = 0.32
@export var sting_speed: float = 600.0
@export var recovery_time: float = 0.65
@export var attack_pause: float = 0.90

@export_group("Presentación")
@export var animation_frames: SpriteFrames
@export var artwork_scale: float = 0.225
@export var frame_origin := Vector2(256, 320)
@export_enum("Izquierda:-1", "Derecha:1") var initial_direction: int = -1
@export var gravity: float = 1450.0
@export var corpse_duration: float = 0.8

@onready var art: AnimatedSprite2D = $Presentation/Visual/Art
@onready var contact: EnemyContactDamage = $Contact
@onready var sting: EnemyContactDamage = $StingFacing/Sting
@onready var poses: AnimationPlayer = $StingPoses
@onready var hit_response: EnemyHitResponse = $HitResponse
@onready var poison: EnemyPoisonStatus = $PoisonStatus
var remaining_hits: int = 6
var dead: bool = false
var fell_into_void: bool = false
var state: StringName = &"idle"
var facing: int = -1
var _player: Elizabeth
var _home := Vector2.ZERO
var _clock: float = 0.0
var _elapsed: float = 0.0
var _duration: float = 0.0
var _attack_wait: float = 0.0
var _attack_direction := Vector2.LEFT
var _suspended: bool = false
var _corpse_fading: bool = false
var _falling: bool = false


func _ready() -> void:
	$Presentation/Visual.scale = Vector2.ONE * artwork_scale
	art.centered = false
	art.offset = -frame_origin
	if animation_frames != null: art.sprite_frames = animation_frames
	_set_facing(initial_direction)
	if Engine.is_editor_hint(): return
	remaining_hits = hits_to_defeat
	_home = global_position
	($Detector/Collision.shape as CircleShape2D).radius = maxf(detection_distance, lose_distance)
	_enter(&"idle")


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint(): return
	if dead:
		_step_defeat(delta)
		return
	if global_position.y > flight_bounds.end.y + 128.0:
		_defeat_from_fall()
		return
	if not _falling and not flight_bounds.grow(128).has_point(global_position):
		global_position = _bounded(_home)
		velocity = Vector2.ZERO
	_clock += delta
	_attack_wait = maxf(0.0, _attack_wait - delta)
	var hero := get_tree().get_first_node_in_group("player") as Elizabeth
	if is_instance_valid(hero) and hero.dead:
		suspend_attacks()
	if _suspended:
		velocity = Vector2.ZERO
		return
	if poison.is_paralyzed() or _falling:
		motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED
		velocity.x = move_toward(velocity.x, 0.0, acceleration * delta)
		velocity.y = minf(950.0, velocity.y + gravity * delta)
		move_and_slide()
		_falling = not is_on_floor() and global_position.y > flight_bounds.end.y
		return
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	_player = _find_target()
	_elapsed += delta
	match state:
		&"windup":
			velocity = velocity.move_toward(-_attack_direction * 45.0, acceleration * delta)
			_move_flying(delta)
			if _elapsed >= _duration: _enter(&"sting", sting_time)
		&"sting":
			velocity = _attack_direction * sting_speed
			var blocked: bool = _move_flying(delta)
			poses.seek(minf(1.0, _elapsed / maxf(_duration, 0.001)), true)
			if blocked or _elapsed >= _duration: _enter(&"recover", recovery_time)
		&"recover":
			velocity = velocity.move_toward(Vector2(0, -32), acceleration * delta)
			_move_flying(delta)
			if _elapsed >= _duration:
				_attack_wait = attack_pause
				_enter(&"idle")
		&"hurt":
			velocity = velocity.move_toward(Vector2.ZERO, acceleration * delta)
			_move_flying(delta)
			if _elapsed >= _duration: _enter(&"idle")
		_:
			_choose_flight(delta)


func _body_center(hero: Elizabeth) -> Vector2:
	return hero.body.global_position


func _find_target() -> Elizabeth:
	if is_instance_valid(_player) and not _player.dead and not EncounterLimit.is_protected(_player):
		if global_position.distance_to(_body_center(_player)) <= lose_distance: return _player
	var nearest: Elizabeth
	var distance: float = detection_distance
	for candidate: Node2D in $Detector.get_overlapping_bodies():
		if not candidate is Elizabeth or candidate.dead or EncounterLimit.is_protected(candidate): continue
		var current: float = global_position.distance_to(_body_center(candidate))
		if current <= distance and _can_see(candidate):
			nearest = candidate
			distance = current
	return nearest


func _can_see(hero: Elizabeth) -> bool:
	var ray := PhysicsRayQueryParameters2D.create(global_position, _body_center(hero), 1, [get_rid()])
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()


func _choose_flight(delta: float) -> void:
	var desired: Vector2
	if is_instance_valid(_player):
		var aim: Vector2 = _body_center(_player)
		var difference: Vector2 = aim - global_position
		if difference.length() <= attack_distance and _attack_wait <= 0.0 and _can_see(_player):
			_attack_direction = difference.normalized() if difference.length() > 1 else Vector2(facing, 0)
			if absf(difference.x) > 8: _set_facing(1 if difference.x > 0 else -1)
			_enter(&"windup", preparation_time)
			return
		if absf(difference.x) > 32: _set_facing(1 if difference.x > 0 else -1)
		desired = _bounded(aim + Vector2(-facing * hover_distance, -hover_height)) - global_position
		desired = desired.limit_length(chase_speed)
	else:
		var target: Vector2 = _home + Vector2(sin(_clock * 0.7) * patrol_radius.x, sin(_clock * 1.4) * patrol_radius.y)
		desired = (_bounded(target) - global_position).limit_length(patrol_speed)
		if absf(desired.x) > 5: _set_facing(1 if desired.x > 0 else -1)
	velocity = velocity.move_toward(desired, acceleration * delta)
	_move_flying(delta)


func _bounded(point: Vector2) -> Vector2:
	return point.clamp(flight_bounds.position, flight_bounds.end)


func _move_flying(delta: float) -> bool:
	var collision: KinematicCollision2D = move_and_collide(velocity * delta)
	var point: Vector2 = _bounded(global_position)
	var reached_limit: bool = not point.is_equal_approx(global_position)
	global_position = point
	return collision != null or reached_limit


func _enter(next: StringName, duration: float = 0.0) -> void:
	poses.stop()
	sting.active = false
	state = next
	_elapsed = 0.0
	_duration = duration
	_play(&"fly" if next == &"idle" else next, duration)
	if next == &"sting":
		art.pause()
		poses.play(&"sting")
		poses.pause()
		poses.seek(0.0, true)


func _play(clip: StringName, duration: float = 0.0) -> void:
	if not art.sprite_frames.has_animation(clip): return
	art.stop()
	art.speed_scale = 1.0
	if duration > 0:
		var exposure: float = 0.0
		for index: int in art.sprite_frames.get_frame_count(clip):
			exposure += art.sprite_frames.get_frame_duration(clip, index)
		art.speed_scale = exposure / art.sprite_frames.get_animation_speed(clip) / duration
	art.play(clip)


func _set_facing(direction: int) -> void:
	facing = -1 if direction < 0 else 1
	art.flip_h = facing > 0
	$StingFacing.scale.x = -float(facing)


func receive_hit(hit_origin: Vector2 = Vector2.INF, damage: int = 1, with_reaction: bool = true) -> bool:
	if dead or _suspended: return false
	remaining_hits = maxi(0, remaining_hits - maxi(1, damage))
	if with_reaction:
		GameAudio.enemy_damaged()
		hit_response.flash()
	if remaining_hits == 0:
		dead = true
		motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED
		contact.active = false
		sting.active = false
		collision_layer = 0
		poison.clear()
		velocity.x *= 0.2
		_enter(&"defeat_air")
		died.emit()
	elif with_reaction and state != &"sting" and hit_response.try_stagger():
		var away: Vector2 = global_position - hit_origin if hit_origin.is_finite() else Vector2(-facing, 0)
		velocity = away.normalized() * hurt_push if away.length() > 1 else Vector2(-facing * hurt_push, -20)
		_enter(&"hurt", hurt_recovery)
		_attack_wait = maxf(_attack_wait, 0.15)
	return true


func _defeat_from_fall() -> void:
	if dead: return
	fell_into_void = true
	remaining_hits = 0
	dead = true
	contact.active = false
	sting.active = false
	poses.stop()
	collision_layer = 0
	poison.clear()
	died.emit()
	queue_free()


func _step_defeat(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, acceleration * delta)
	velocity.y = minf(950.0, velocity.y + gravity * delta)
	move_and_slide()
	if state == &"defeat_air" and is_on_floor():
		_enter(&"defeat", 0.4)
	elif state == &"defeat":
		_elapsed += delta
		if _elapsed >= corpse_duration and not _corpse_fading:
			_corpse_fading = true
			var fade := create_tween()
			fade.tween_property(self, "modulate:a", 0.0, 0.25)
			fade.tween_callback(queue_free)
	if global_position.y > cleanup_y: queue_free()


func can_deal_contact_damage() -> bool:
	return not dead and not _suspended and (not is_instance_valid(_player) or not _player.dead)


func receive_poison(origin: Vector2) -> bool:
	return poison.apply(origin) if not dead and not _suspended else false


func suspend_attacks() -> void:
	if _suspended: return
	_suspended = true
	poses.stop()
	sting.active = false
	contact.active = false
	poison.clear()
	velocity = Vector2.ZERO
	if not dead: _play(&"fly")


func occupied_rect() -> Rect2:
	return Rect2(global_position + Vector2(-40, -50 if not dead else -18), Vector2(80, 74 if not dead else 36))
