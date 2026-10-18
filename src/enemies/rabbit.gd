@tool
class_name RabbitEnemy
extends CharacterBody2D

signal died

@export_group("Golpes")
@export_range(1, 100, 1) var hits_to_defeat: int = 2:
	set(value):
		hits_to_defeat = maxi(1, value)
		remaining_hits = mini(remaining_hits, hits_to_defeat)
@export_range(0.05, 2, 0.01) var hurt_recovery: float = 0.25
@export_range(0, 600, 1) var hurt_push: float = 130.0
@export_range(1, 10000, 1) var hurt_braking: float = 650.0

@export_group("Saltos")
@export_range(1, 1000, 1) var hop_speed: float = 185.0
@export_range(1, 1500, 1) var jump_speed: float = 360.0
@export_range(1, 5000, 1) var gravity: float = 1450.0
@export_range(1, 3000, 1) var maximum_fall_speed: float = 950.0
@export_range(0.05, 2, 0.01) var preparation_time: float = 0.25
@export_range(0.05, 2, 0.01) var landing_recovery: float = 0.20
@export var cleanup_y: float = 1800.0

@export_group("Presentación")
@export var animation_frames: SpriteFrames:
	set(value):
		animation_frames = value
		_refresh_visual()
@export_range(0.05, 2, 0.01) var artwork_scale: float = 0.45:
	set(value):
		artwork_scale = maxf(0.05, value)
		_refresh_visual()
@export var frame_origin: Vector2 = Vector2(256, 448):
	set(value):
		frame_origin = value
		_refresh_visual()
@export_enum("Izquierda:-1", "Derecha:1") var initial_direction: int = -1

@onready var art: AnimatedSprite2D = $Visual/Art
@onready var detector: Area2D = $Detector
@onready var contact: Area2D = $Contact
@onready var contact_shape: CollisionShape2D = $Contact/Collision
@onready var _body_origin: Vector2 = $Body.position
@onready var _contact_origin: Vector2 = $Contact/Collision.position

var remaining_hits: int = 2
var dead: bool = false
var facing: int = -1
var state: StringName = &"idle"
var _phase_left: float = 0.0
var _aim_x: float = 0.0
var _hop_x: float = 0.0


func _ready() -> void:
	_refresh_visual()
	_set_facing(initial_direction)
	_set_idle()
	if Engine.is_editor_hint():
		return
	remaining_hits = hits_to_defeat
	art.animation_finished.connect(_on_animation_finished)


func _refresh_visual() -> void:
	if not is_inside_tree() or art == null:
		return
	$Visual.scale = Vector2.ONE * artwork_scale
	art.centered = false
	art.offset = -frame_origin
	if animation_frames != null:
		art.sprite_frames = animation_frames


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if global_position.y > cleanup_y:
		queue_free()
		return
	if dead:
		_step_defeat(delta)
		return
	if state == &"hurt":
		_step_hurt(delta)
		_apply_contact()
		return

	var was_grounded: bool = is_on_floor()
	match state:
		&"idle":
			velocity.x = move_toward(velocity.x, 0, hurt_braking * delta)
			var target: Elizabeth = _target_in_range()
			if was_grounded and target != null:
				_aim_x = target.global_position.x
				if absf(_aim_x - global_position.x) > 0.1:
					_set_facing(1 if _aim_x > global_position.x else -1)
				state = &"prepare"
				_phase_left = preparation_time
				_play_clip(&"prepare", preparation_time)
		&"prepare":
			velocity.x = 0
			_phase_left = maxf(0, _phase_left - delta)
			if _target_in_range() == null:
				_set_idle()
			elif _phase_left <= 0 and was_grounded:
				_launch_hop()
		&"air":
			velocity.x = _hop_x
		&"land":
			velocity.x = 0
			_phase_left = maxf(0, _phase_left - delta)
			if _phase_left <= 0:
				_set_idle()

	_move_with_gravity(delta)
	if not is_on_floor():
		if state != &"air":
			state = &"air"
			_hop_x = velocity.x
		_show_air_pose()
	elif state == &"air":
		state = &"land"
		velocity.x = 0
		_phase_left = landing_recovery
		_play_clip(&"land", landing_recovery)
	_apply_contact()


func _target_in_range() -> Elizabeth:
	for body: Node2D in detector.get_overlapping_bodies():
		if body is Elizabeth and not body.dead:
			return body as Elizabeth
	return null


func _launch_hop() -> void:
	var flight_time: float = 2.0 * jump_speed / gravity
	_hop_x = clampf((_aim_x - global_position.x) / flight_time, -hop_speed, hop_speed)
	velocity = Vector2(_hop_x, -jump_speed)
	state = &"air"
	_play_clip(&"jump")


func _move_with_gravity(delta: float) -> void:
	velocity.y = minf(velocity.y + gravity * delta, maximum_fall_speed)
	move_and_slide()


func _show_air_pose() -> void:
	var clip: StringName = &"jump" if velocity.y < 0 else &"fall"
	if art.animation != clip:
		_play_clip(clip)


func _step_hurt(delta: float) -> void:
	_phase_left = maxf(0, _phase_left - delta)
	velocity.x = move_toward(velocity.x, 0, hurt_braking * delta)
	_move_with_gravity(delta)
	var clip: StringName = &"hurt" if is_on_floor() else &"hurt_air"
	if art.animation != clip:
		var progress: float = clampf((art.frame + art.frame_progress) / art.sprite_frames.get_frame_count(art.animation), 0, 0.9999)
		_play_clip(clip, hurt_recovery)
		var frame_position: float = progress * art.sprite_frames.get_frame_count(clip)
		art.set_frame_and_progress(int(frame_position), fposmod(frame_position, 1.0))
	if _phase_left <= 0:
		if is_on_floor():
			_set_idle()
		else:
			state = &"air"
			_hop_x = velocity.x
			_show_air_pose()


func _apply_contact() -> void:
	if dead or contact_shape.disabled or contact_shape.shape == null:
		return
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = contact_shape.shape
	query.transform = contact_shape.global_transform
	query.collision_mask = contact.collision_mask
	query.exclude = [get_rid()]
	for result: Dictionary in get_world_2d().direct_space_state.intersect_shape(query, 16):
		var target: Node2D = result.collider
		if target is Elizabeth:
			target.receive_hit(global_position)


func receive_hit(hit_origin: Vector2 = Vector2.INF) -> bool:
	if dead or remaining_hits <= 0:
		return false
	var push_direction: float = -float(facing)
	if hit_origin.is_finite() and absf(global_position.x - hit_origin.x) > 0.1:
		push_direction = signf(global_position.x - hit_origin.x)
		_set_facing(-int(push_direction))
	remaining_hits -= 1
	velocity.x = push_direction * hurt_push
	if remaining_hits == 0:
		dead = true
		collision_layer = 0
		contact.set_deferred("monitoring", false)
		state = &"defeat" if is_on_floor() else &"defeat_air"
		_play_clip(state)
		died.emit()
	else:
		state = &"hurt"
		_phase_left = hurt_recovery
		_play_clip(&"hurt" if is_on_floor() else &"hurt_air", hurt_recovery)
	return true


func _step_defeat(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0, hurt_braking * delta)
	_move_with_gravity(delta)
	if is_on_floor() and state == &"defeat_air":
		state = &"defeat"
		_play_clip(&"defeat")


func _on_animation_finished() -> void:
	if dead and art.animation == &"defeat":
		queue_free()


func _set_facing(direction: int) -> void:
	facing = -1 if direction < 0 else 1
	if art != null:
		art.flip_h = facing > 0
	if not Engine.is_editor_hint() and contact_shape != null:
		$Body.position = _body_origin * Vector2(-facing, 1)
		contact_shape.position = _contact_origin * Vector2(-facing, 1)


func _set_idle() -> void:
	state = &"idle"
	if art.sprite_frames == null or not art.sprite_frames.has_animation(&"idle"):
		return
	art.stop()
	art.animation = &"idle"
	art.frame = 0
	art.speed_scale = 1.0


func _play_clip(clip: StringName, duration: float = 0.0) -> void:
	if art.sprite_frames == null or not art.sprite_frames.has_animation(clip):
		return
	art.stop()
	art.speed_scale = 1.0
	if duration > 0:
		var units: float = 0
		for frame in art.sprite_frames.get_frame_count(clip):
			units += art.sprite_frames.get_frame_duration(clip, frame)
		art.speed_scale = units / maxf(art.sprite_frames.get_animation_speed(clip), 0.01) / duration
	art.play(clip)
