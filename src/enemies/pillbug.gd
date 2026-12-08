@tool
class_name PillbugEnemy
extends CharacterBody2D

signal died

@export_group("Golpes")
@export_range(1, 100, 1) var hits_to_defeat: int = 2:
	set(value):
		hits_to_defeat = maxi(1, value)
		remaining_hits = mini(remaining_hits, hits_to_defeat)
@export_range(0.05, 2, 0.01) var hurt_recovery: float = 0.25
@export_range(0, 600, 1) var hurt_push: float = 130.0
@export_range(1, 5000, 1) var hurt_braking: float = 650.0

@export_group("Movimiento")
@export_range(1, 600, 1) var walk_speed: float = 45.0
@export_range(1, 1500, 1) var roll_speed: float = 420.0
@export_range(1, 600, 1) var flee_speed: float = 100.0
@export_range(1, 10000, 1) var acceleration: float = 1800.0
@export_range(1, 10000, 1) var braking: float = 2800.0
@export_range(1, 5000, 1) var gravity: float = 1450.0
@export_range(1, 3000, 1) var maximum_fall_speed: float = 950.0
@export var cleanup_y: float = 1800.0
@export_enum("Izquierda:-1", "Derecha:1") var initial_direction: int = -1

@export_group("Giros y aproximación")
@export_range(1, 1600, 1) var lose_distance: float = 560.0
@export_range(1, 120, 1) var arrival_distance: float = 24.0
@export_range(1, 240, 1) var turn_distance: float = 48.0
@export_range(0.05, 1, 0.01) var turn_interval: float = 0.20

@export_group("Ciclo")
@export_range(0.05, 3, 0.01) var alert_time: float = 0.25
@export_range(0.05, 3, 0.01) var curl_time: float = 0.30
@export_range(0.05, 5, 0.01) var roll_time: float = 1.0
@export_range(0.05, 3, 0.01) var brake_time: float = 0.15
@export_range(0.05, 3, 0.01) var uncurl_time: float = 0.30
@export_range(0.05, 5, 0.01) var flee_time: float = 2.0

@export_group("Caída y recompensa")
@export_range(1, 600, 1) var drop_bounce_speed: float = 180.0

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

@onready var art: AnimatedSprite2D = $Visual/Art
@onready var body: CollisionShape2D = $Body
@onready var ball_body: CollisionShape2D = $BallBody
@onready var detector: Area2D = $Detector
@onready var ground_probe: RayCast2D = $GroundProbe
@onready var wall_probe: RayCast2D = $WallProbe
@onready var roll_clearance: ShapeCast2D = $RollClearance
@onready var dust: AnimatedSprite2D = $Dust
@onready var armor_spark: AnimatedSprite2D = $ArmorSpark
@onready var _spark_origin: Vector2 = $ArmorSpark.position

var remaining_hits: int = 2
var dead: bool = false
var armored: bool = false
var facing: int = -1
var state: StringName = &"wander"
var actual_motion: Vector2 = Vector2.ZERO
var _closed: bool = false
var _phase_left: float = 0.0
var _walk_direction: int = -1
var _steer_direction: int = -1
var _turn_left: float = 0.0
var _player: Elizabeth
var _death_animation_finished: bool = false
var arena_exiting: bool = false
var _ceiling_bounced: bool = false
var _exit_cleanup_y: float = 1800.0


func _ready() -> void:
	_refresh_visual()
	_set_facing(initial_direction)
	_walk_direction = facing
	dust.hide()
	armor_spark.hide()
	_show_static(&"idle")
	if Engine.is_editor_hint():
		return
	remaining_hits = hits_to_defeat
	art.animation_finished.connect(_on_animation_finished)
	dust.animation_finished.connect(dust.hide)
	armor_spark.animation_finished.connect(armor_spark.hide)
	_enter_wander()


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
	if arena_exiting:
		_move_with_gravity(delta)
		if global_position.y > _exit_cleanup_y:
			queue_free()
		return
	if state == &"ceiling_drop":
		velocity.x = 0.0
		_move_with_gravity(delta)
		if is_on_floor():
			if not _ceiling_bounced:
				_ceiling_bounced = true
				velocity.y = -drop_bounce_speed
			else:
				floor_snap_length = 6.0
				_player = _target_in_range()
				_enter_uncurl()
		return
	if dead:
		_step_defeat(delta)
		return
	_phase_left = maxf(0.0, _phase_left - delta)
	_turn_left = maxf(0.0, _turn_left - delta)
	if is_instance_valid(_player) and _player.dead:
		_player = null
		if _closed and state != &"uncurl":
			_enter_uncurl()
		elif state in [&"alert", &"curl", &"flee"]:
			if state == &"curl":
				_cancel_curl()
			else:
				_enter_wander()
	if state == &"hurt":
		_step_hurt(delta)
		return
	var target_speed: float = 0.0
	match state:
		&"wander":
			if is_on_floor():
				var target: Elizabeth = _target_in_range()
				if target != null:
					_player = target
					_enter_phase(&"alert", alert_time)
				else:
					if not _can_step(_walk_direction, walk_speed, delta):
						_walk_direction *= -1
					if _can_step(_walk_direction, walk_speed, delta):
						target_speed = _walk_direction * walk_speed
		&"alert":
			if _target_in_range() == null:
				_enter_wander()
			elif _phase_left <= 0:
				if _can_roll():
					_enter_phase(&"curl", curl_time)
				else:
					_enter_flee()
		&"curl":
			if _target_in_range() == null:
				_cancel_curl()
			elif _phase_left <= 0:
				if _can_roll():
					_set_closed(true)
					armored = true
					_enter_phase(&"roll", roll_time)
				else:
					_cancel_curl()
		&"roll":
			if _phase_left <= 0 or not _has_player():
				_enter_phase(&"brake", brake_time)
			else:
				var desired_speed: float = _roll_target_speed()
				var direction: int = int(signf(velocity.x)) if absf(velocity.x) > 1.0 else int(signf(desired_speed))
				if direction != 0 and not _can_step(direction, maxf(absf(velocity.x), absf(desired_speed)), delta):
					_enter_phase(&"brake", brake_time)
				else:
					target_speed = desired_speed
		&"brake":
			if _phase_left <= 0:
				velocity.x = 0.0
				_enter_uncurl()
		&"uncurl":
			if _phase_left <= 0:
				_set_closed(false)
				armored = false
				_enter_flee()
		&"flee":
			if _phase_left <= 0 or not _has_player():
				_enter_wander()
			else:
				var direction: int = _steering_direction(true)
				_walk_direction = direction
				if is_on_floor() and _can_step(direction, flee_speed, delta):
					target_speed = direction * flee_speed
	var slowing: bool = absf(target_speed) < absf(velocity.x) or signf(target_speed) != signf(velocity.x)
	var response: float = braking if slowing else acceleration
	# Reach zero before accelerating in the opposite direction.
	var next_speed: float = 0.0 if velocity.x * target_speed < 0.0 else target_speed
	velocity.x = move_toward(velocity.x, next_speed, response * delta)
	if state in [&"alert", &"curl", &"uncurl"]:
		velocity.x = 0.0
	_move_with_gravity(delta)
	if state == &"roll" and is_on_wall():
		_enter_phase(&"brake", brake_time)
	if not is_on_floor() and state in [&"wander", &"flee", &"alert", &"curl"]:
		if state == &"curl":
			_cancel_curl()
		else:
			_enter_phase(&"fall", 0.0)
	elif is_on_floor() and state == &"fall":
		if is_instance_valid(_player) and not _player.dead:
			_enter_flee()
		else:
			_enter_wander()
	_update_locomotion()


func _target_in_range() -> Elizabeth:
	if _has_player() and global_position.distance_to(_player.global_position) <= lose_distance: return _player
	var nearest: Elizabeth
	var distance: float = ($Detector/Collision.shape as CircleShape2D).radius
	for player: Node2D in detector.get_overlapping_bodies():
		if player is Elizabeth and not player.dead:
			var limit: EncounterLimit = get_node_or_null("EncounterLimit") as EncounterLimit
			if EncounterLimit.is_protected(player) or (limit != null and not limit.allows_detection(player, distance)): continue
			var current: float = global_position.distance_to(player.global_position)
			if current <= distance:
				var ray := PhysicsRayQueryParameters2D.create(global_position + Vector2(0, -24), player.body.global_position, 1)
				if not get_world_2d().direct_space_state.intersect_ray(ray).is_empty(): continue
				nearest = player as Elizabeth
				distance = current
	return nearest


func _toward_player() -> int:
	if not _has_player():
		return 0
	var distance: float = _player.global_position.x - global_position.x
	return int(signf(distance)) if absf(distance) > 8.0 else 0


func _has_player() -> bool:
	var limit: EncounterLimit = get_node_or_null("EncounterLimit") as EncounterLimit
	return is_instance_valid(_player) and not _player.dead and not EncounterLimit.is_protected(_player) and global_position.distance_to(_player.global_position) <= lose_distance and (limit == null or limit.allows_detection(_player, lose_distance))


func _steering_direction(away: bool = false) -> int:
	if not _has_player():
		return 0
	var distance: float = _player.global_position.x - global_position.x
	var desired: int = int(signf(distance)) * (-1 if away else 1)
	if desired != 0 and desired != _steer_direction and absf(distance) >= maxf(turn_distance, arrival_distance) and _turn_left <= 0.0:
		_steer_direction = desired
		_turn_left = turn_interval
	return _steer_direction


func _roll_target_speed() -> float:
	# A committed roll passes the observed position instead of reversing
	# underneath a player who jumps across it.
	return _steer_direction * roll_speed


func _can_step(direction: int, speed: float, delta: float) -> bool:
	var bounds: Rect2 = (ball_body if _closed else body).shape.get_rect()
	var reach: float = bounds.size.x * 0.5 + speed * delta + 3.0
	var limit: EncounterLimit = get_node_or_null("EncounterLimit") as EncounterLimit
	if limit != null and not limit.allows_point(global_position + Vector2(direction * reach, 0)):
		return false
	wall_probe.position.y = -bounds.size.y * 0.5
	wall_probe.target_position = Vector2(direction * reach, 0.0)
	wall_probe.force_raycast_update()
	if wall_probe.is_colliding():
		return false
	ground_probe.position = Vector2(direction * reach, -2.0)
	ground_probe.force_raycast_update()
	return ground_probe.is_colliding() and ground_probe.get_collision_normal().y < -0.5


func _can_roll() -> bool:
	roll_clearance.force_shapecast_update()
	return not roll_clearance.is_colliding()


func _move_with_gravity(delta: float) -> void:
	velocity.y = minf(velocity.y + gravity * delta, maximum_fall_speed)
	var before: Vector2 = global_position
	move_and_slide()
	actual_motion = (global_position - before) / delta
	if absf(actual_motion.x) > 1.0 and state != &"hurt" and not dead:
		_set_facing(1 if actual_motion.x > 0.0 else -1)


func _enter_wander() -> void:
	state = &"wander"
	_phase_left = 0.0
	_player = null
	_show_static(&"idle")


func _enter_flee() -> void:
	dust.stop()
	dust.hide()
	if not _has_player():
		_walk_direction = facing
		_enter_wander()
		return
	state = &"flee"
	_phase_left = flee_time
	_steer_direction = -_toward_player()
	if _steer_direction == 0:
		_steer_direction = facing
	_turn_left = turn_interval
	_walk_direction = _steer_direction
	_show_static(&"idle")


func _enter_uncurl() -> void:
	dust.stop()
	dust.hide()
	_enter_phase(&"uncurl", uncurl_time)


func _cancel_curl() -> void:
	var progress: float = clampf(1.0 - _phase_left / curl_time, 0.0, 1.0)
	_enter_uncurl()
	_phase_left = maxf(0.001, uncurl_time * progress)
	var position_in_clip: float = (1.0 - progress) * art.sprite_frames.get_frame_count(&"uncurl")
	position_in_clip = minf(position_in_clip, art.sprite_frames.get_frame_count(&"uncurl") - 0.001)
	art.set_frame_and_progress(int(position_in_clip), fposmod(position_in_clip, 1.0))


func _enter_phase(next: StringName, duration: float) -> void:
	state = next
	_phase_left = duration
	if next == &"roll":
		_steer_direction = _toward_player()
		if _steer_direction == 0:
			_steer_direction = facing
		_turn_left = turn_interval
	_play_clip(next, duration)


func _set_closed(value: bool) -> void:
	_closed = value
	body.set_deferred("disabled", value)
	ball_body.set_deferred("disabled", not value)
	$Contact/OpenCollision.set_deferred("disabled", value)
	$Contact/BallCollision.set_deferred("disabled", not value)


func _update_locomotion() -> void:
	if state in [&"wander", &"flee"]:
		if absf(actual_motion.x) <= 1.0:
			_show_static(&"idle")
		else:
			if art.animation != &"walk" or not art.is_playing():
				art.play(&"walk")
			art.speed_scale = absf(actual_motion.x) / walk_speed
	elif state == &"roll":
		if art.animation != &"roll":
			art.play(&"roll")
		if absf(actual_motion.x) <= 1.0:
			art.pause()
		else:
			art.play(&"roll")
			var radius: float = (ball_body.shape as CircleShape2D).radius
			var exposure: float = 0.0
			for frame: int in art.sprite_frames.get_frame_count(&"roll"):
				exposure += art.sprite_frames.get_frame_duration(&"roll", frame)
			art.speed_scale = absf(actual_motion.x) * exposure / (TAU * radius * art.sprite_frames.get_animation_speed(&"roll"))
			if not dust.is_playing():
				_play_effect(dust, &"dust")


func receive_hit(hit_origin: Vector2 = Vector2.INF, damage: int = 1) -> bool:
	if dead or arena_exiting or is_queued_for_deletion() or remaining_hits <= 0 or EncounterLimit.is_recovering_host(self):
		return false
	if armored:
		GameAudio.play_effect(&"armor", self)
		armor_spark.position = _spark_origin
		if hit_origin.is_finite():
			armor_spark.position.x += signf(hit_origin.x - global_position.x) * (ball_body.shape as CircleShape2D).radius * 0.8
		_play_effect(armor_spark, &"armor")
		return false
	remaining_hits = maxi(0, remaining_hits - maxi(1, damage))
	GameAudio.enemy_damaged()
	$HitResponse.flash()
	if remaining_hits == 0:
		dead = true
		collision_layer = 0
		_death_animation_finished = false
		_play_clip(&"defeat" if is_on_floor() else &"defeat_air")
		state = art.animation
		died.emit()
	elif $HitResponse.try_stagger():
		var direction: float = signf(global_position.x - hit_origin.x) if hit_origin.is_finite() else -float(facing)
		velocity.x = (direction if not is_zero_approx(direction) else -float(facing)) * hurt_push
		_set_facing(-int(signf(velocity.x)))
		dust.stop()
		dust.hide()
		_player = _target_in_range()
		state = &"hurt"
		_phase_left = hurt_recovery
		_play_clip(&"hurt" if is_on_floor() else &"hurt_air", hurt_recovery)
	return true


func begin_ceiling_drop() -> void:
	if dead or arena_exiting:
		return
	_ceiling_bounced = false
	_player = null
	_turn_left = 0.0
	state = &"ceiling_drop"
	velocity = Vector2.ZERO
	floor_snap_length = 0.0
	_set_closed(true)
	armored = true
	art.stop()
	art.speed_scale = 1.0
	art.play(&"roll")


func begin_arena_fall() -> void:
	if arena_exiting:
		return
	arena_exiting = true
	_exit_cleanup_y = global_position.y + 600.0
	collision_layer = 0
	collision_mask = 0
	floor_snap_length = 0.0
	$Contact.active = false
	velocity = Vector2(0, 80)
	_player = null
	dust.hide()
	armor_spark.hide()
	if not dead:
		state = &"arena_fall"
		_play_clip(&"fall")


func can_deal_contact_damage() -> bool:
	return not dead and not arena_exiting and not EncounterLimit.is_recovering_host(self)

func _begin_encounter_recovery() -> void:
	_set_closed(false)
	armored = false
	_enter_wander()
	_play_clip(&"fall")


func _step_hurt(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, hurt_braking * delta)
	_move_with_gravity(delta)
	var clip: StringName = &"hurt" if is_on_floor() else &"hurt_air"
	if art.animation != clip:
		var progress: float = (art.frame + art.frame_progress) / art.sprite_frames.get_frame_count(art.animation)
		_play_clip(clip, hurt_recovery)
		var frame_position: float = minf(progress, 0.999) * art.sprite_frames.get_frame_count(clip)
		art.set_frame_and_progress(int(frame_position), fposmod(frame_position, 1.0))
	if _phase_left <= 0:
		if is_on_floor():
			_enter_flee()
		else:
			_enter_phase(&"fall", 0.0)


func _step_defeat(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, hurt_braking * delta)
	_move_with_gravity(delta)
	if state == &"defeat_air" and is_on_floor():
		state = &"defeat_land"
		_play_clip(state)
	if _death_animation_finished and is_on_floor():
		queue_free()


func _set_facing(direction: int) -> void:
	facing = -1 if direction < 0 else 1
	if art != null:
		art.flip_h = facing > 0


func _show_static(clip: StringName) -> void:
	art.stop()
	art.animation = clip
	art.frame = 0
	art.speed_scale = 1.0


func _play_clip(clip: StringName, duration: float = 0.0) -> void:
	art.stop()
	art.speed_scale = 1.0
	if duration > 0:
		var units: float = 0.0
		for frame in art.sprite_frames.get_frame_count(clip):
			units += art.sprite_frames.get_frame_duration(clip, frame)
		art.speed_scale = units / art.sprite_frames.get_animation_speed(clip) / duration
	art.play(clip)


func _play_effect(effect: AnimatedSprite2D, clip: StringName) -> void:
	effect.show()
	effect.stop()
	effect.play(clip)


func _on_animation_finished() -> void:
	if dead and art.animation in [&"defeat", &"defeat_land"]:
		_death_animation_finished = true
