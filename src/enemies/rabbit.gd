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

@export_group("Encuentro")
@export var encounter_id: StringName = &""
## Bounds relative to the initial feet position; an empty rectangle disables
## confinement for existing scenes. A fall never counts as a sword defeat.
@export var encounter_bounds := Rect2()
@export_range(1, 1600, 1) var lose_distance: float = 640.0

@export_group("Patrulla")
@export var patrol_enabled: bool = true
@export_range(16, 160, 1) var patrol_hop_distance: float = 80.0
@export_range(0.1, 3, 0.05) var patrol_pause_min: float = 0.45
@export_range(0.1, 3, 0.05) var patrol_pause_max: float = 0.90
@export var patrol_seed: int = 0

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
var _home: Vector2
var _patrolling: bool = false
var _random := RandomNumberGenerator.new()
var _player: Elizabeth
var _attack_wait: float = 0.0


func _ready() -> void:
	_refresh_visual()
	_set_facing(initial_direction)
	if patrol_seed == 0: _random.randomize()
	else: _random.seed = patrol_seed
	_set_idle()
	if Engine.is_editor_hint():
		return
	remaining_hits = hits_to_defeat
	_home = global_position
	if encounter_bounds.has_area(): $EncounterLimit.bounds = encounter_bounds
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
	if $EncounterLimit.step_recovery(delta): return
	if global_position.y > cleanup_y:
		queue_free()
		return
	if dead:
		_step_defeat(delta)
		return
	if state == &"hurt":
		_step_hurt(delta)
		return

	var was_grounded: bool = is_on_floor()
	_attack_wait = maxf(0, _attack_wait - delta)
	match state:
		&"idle":
			velocity.x = move_toward(velocity.x, 0, hurt_braking * delta)
			var target: Elizabeth = _target_in_range()
			if was_grounded and target != null:
				_aim_x = target.global_position.x
				if absf(_aim_x - global_position.x) > 0.1:
					_set_facing(1 if _aim_x > global_position.x else -1)
				if absf(_aim_x - global_position.x) <= 72 and _attack_wait <= 0:
					state = &"attack"
					_phase_left = 0.65
					_attack_wait = 1.1
					_play_clip(&"attack", 0.65)
				else:
					state = &"prepare"
					_phase_left = preparation_time
					_play_clip(&"prepare", preparation_time)
			elif was_grounded and patrol_enabled:
				_phase_left = maxf(0, _phase_left - delta)
				if _phase_left <= 0:
					var return_direction: int = $EncounterLimit.return_direction(48.0)
					if return_direction != 0: _set_facing(return_direction)
					if not _can_patrol(facing): _set_facing(-facing)
					if _can_patrol(facing):
						_patrolling = true
						_aim_x = global_position.x + facing * patrol_hop_distance
						state = &"prepare"
						_phase_left = preparation_time
						_play_clip(&"prepare", preparation_time)
					else: _set_idle()
		&"prepare":
			velocity.x = 0
			_phase_left = maxf(0, _phase_left - delta)
			var target: Elizabeth = _target_in_range()
			if _patrolling and target != null:
				_patrolling = false
				_aim_x = target.global_position.x
				_set_facing(1 if _aim_x > global_position.x else -1)
			if not _patrolling and target == null:
				_set_idle()
			elif _phase_left <= 0 and was_grounded:
				_launch_hop()
		&"attack":
			_phase_left = maxf(0, _phase_left - delta)
			velocity.x = facing * 90.0 if _phase_left < 0.4 and _phase_left > 0.2 and _can_patrol(facing) else 0.0
			if _phase_left <= 0: _set_idle()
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


func _target_in_range() -> Elizabeth:
	if is_instance_valid(_player) and not _player.dead and not EncounterLimit.is_protected(_player) and global_position.distance_to(_player.global_position) <= lose_distance:
		if not encounter_bounds.has_area() or _encounter_rect().grow_individual(256,0,256,0).has_point(_player.global_position): return _player
	for body: Node2D in detector.get_overlapping_bodies():
		if body is Elizabeth and not body.dead:
			if EncounterLimit.is_protected(body): continue
			if encounter_bounds.has_area() and not _encounter_rect().has_point(body.global_position):
				continue
			_player = body as Elizabeth
			return _player
	_player = null
	return null


func _launch_hop() -> void:
	GameAudio.play_effect(&"rabbit_jump", self)
	var flight_time: float = 2.0 * jump_speed / gravity
	if encounter_bounds.has_area():
		var bounds: Rect2 = _movement_rect()
		_aim_x = clampf(_aim_x, bounds.position.x + 48.0, bounds.end.x - 48.0)
	_hop_x = clampf((_aim_x - global_position.x) / flight_time, -hop_speed, hop_speed)
	velocity = Vector2(_hop_x, -jump_speed)
	state = &"air"
	_play_clip(&"jump")


func _encounter_rect() -> Rect2:
	return Rect2(_home + encounter_bounds.position, encounter_bounds.size)

func _movement_rect() -> Rect2:
	var rectangle: Rect2 = _encounter_rect()
	if not _patrolling and is_instance_valid(_player) and not _player.dead and not EncounterLimit.is_protected(_player) and global_position.distance_to(_player.global_position) <= lose_distance:
		return rectangle.grow_individual(192,0,192,0)
	return rectangle

func _can_patrol(direction: int) -> bool:
	var destination := global_position + Vector2(direction * patrol_hop_distance, 0)
	if encounter_bounds.has_area():
		var bounds: Rect2 = _encounter_rect()
		if destination.x < bounds.position.x + 48 or destination.x > bounds.end.x - 48:
			if $EncounterLimit.return_direction(48.0) != direction: return false
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var wall := PhysicsRayQueryParameters2D.create(global_position + Vector2(0, -20), destination + Vector2(direction * 44, -20), 1)
	if not space.intersect_ray(wall).is_empty(): return false
	for fraction: float in [0.5, 1.0]:
		var point: Vector2 = global_position.lerp(destination, fraction) + Vector2(direction * 44, 0)
		var ground := PhysicsRayQueryParameters2D.create(point + Vector2(0, -24), point + Vector2(0, 48), 1)
		var result: Dictionary = space.intersect_ray(ground)
		if result.is_empty() or result.normal.y > -0.5: return false
	return true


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


func receive_hit(hit_origin: Vector2 = Vector2.INF, damage: int = 1) -> bool:
	if dead or remaining_hits <= 0 or EncounterLimit.is_recovering_host(self):
		return false
	remaining_hits = maxi(0, remaining_hits - maxi(1, damage))
	GameAudio.enemy_damaged()
	$HitResponse.flash()
	if remaining_hits == 0:
		dead = true
		collision_layer = 0
		contact.set_deferred("monitoring", false)
		state = &"defeat" if is_on_floor() else &"defeat_air"
		_play_clip(state)
		died.emit()
	elif $HitResponse.try_stagger():
		var push_direction: float = -float(facing)
		if hit_origin.is_finite() and absf(global_position.x - hit_origin.x) > 0.1:
			push_direction = signf(global_position.x - hit_origin.x)
			_set_facing(-int(push_direction))
		velocity.x = push_direction * hurt_push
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
		# The airborne reaction already played; land directly in the collapse.
		art.frame = mini(2, art.sprite_frames.get_frame_count(&"defeat") - 1)

func _begin_encounter_recovery() -> void:
	_set_idle()
	_hop_x = 0.0
	state = &"air"
	_play_clip(&"fall")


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
	_patrolling = false
	_phase_left = _random.randf_range(patrol_pause_min, maxf(patrol_pause_min, patrol_pause_max))
	if art.sprite_frames == null or not art.sprite_frames.has_animation(&"idle"):
		return
	art.speed_scale = 1.0
	art.play(&"idle")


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
