@tool
class_name RabbitStatueEnemy
extends CharacterBody2D

signal died
signal engaged

@export_group("Golpes")
@export_range(1, 1000, 1) var hits_to_defeat: int = 20:
	set(value):
		hits_to_defeat = maxi(1, value)
		remaining_hits = mini(remaining_hits, hits_to_defeat)
		_refresh_cracks()

@export_group("Grietas: fraccion de golpes recibidos")
@export_range(0, 1, 0.01) var first_crack_threshold: float = 0.25:
	set(value):
		first_crack_threshold = clampf(value, 0.0, 1.0)
		_refresh_cracks()
@export_range(0, 1, 0.01) var second_crack_threshold: float = 0.50:
	set(value):
		second_crack_threshold = clampf(value, 0.0, 1.0)
		_refresh_cracks()
@export_range(0, 1, 0.01) var third_crack_threshold: float = 0.75:
	set(value):
		third_crack_threshold = clampf(value, 0.0, 1.0)
		_refresh_cracks()

@export_group("Decisiones")
@export_range(0, 1, 0.01) var small_jump_probability: float = 0.60
@export_range(1, 5, 1) var maximum_approach_hops: int = 2
@export_range(1, 1600, 1) var lose_distance: float = 720.0
@export_range(0.05, 3, 0.01) var minimum_decision_pause: float = 0.20
@export_range(0.05, 3, 0.01) var maximum_decision_pause: float = 0.40

@export_group("Saltos pequeños")
@export_range(0.05, 3, 0.01) var small_preparation: float = 0.15
@export_range(0, 600, 1) var maximum_small_advance: float = 65.0
@export_range(0, 300, 1) var stop_short_distance: float = 48.0
@export_range(1, 1500, 1) var small_jump_impulse: float = 285.0
@export_range(1, 1000, 1) var small_horizontal_speed: float = 180.0
@export_range(0.05, 3, 0.01) var small_landing_recovery: float = 0.15

@export_group("Gran salto")
@export_range(0.10, 3, 0.01) var charge_time: float = 0.75
@export_range(0, 1000, 1) var maximum_big_advance: float = 260.0
@export_range(1, 2000, 1) var big_jump_impulse: float = 800.0
@export_range(1, 1500, 1) var big_horizontal_speed: float = 240.0
@export_range(0.10, 8, 0.01) var big_landing_recovery: float = 2.0

@export_group("Ondas")
@export var shockwave_scene: PackedScene
@export_range(1, 1500, 1) var wave_speed: float = 320.0
@export_range(1, 1000, 1) var wave_distance: float = 200.0
@export_range(0, 200, 1) var wave_start_offset: float = 40.0

@export_group("Física")
@export_range(1, 5000, 1) var gravity: float = 1450.0
@export_range(1, 3000, 1) var maximum_fall_speed: float = 1100.0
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

@onready var art: AnimatedSprite2D = $Visual/HitVisual/Art
@onready var cracks: AnimatedSprite2D = $Visual/HitVisual/Cracks
@onready var hit_reaction: AnimationPlayer = $HitReaction
@onready var motion: AnimationPlayer = $Motion
@onready var body: CollisionShape2D = $Body
@onready var detector: Area2D = $Detector
@onready var landing_probe: RayCast2D = $LandingProbe
@onready var landing_clearance: ShapeCast2D = $LandingClearance
@onready var up_clearance: ShapeCast2D = $UpClearance
@onready var path_probe: ShapeCast2D = $PathProbe
@onready var impact: AnimatedSprite2D = $Impact
@onready var armor_spark: AnimatedSprite2D = $ArmorSpark
@onready var dust: AnimatedSprite2D = $Dust
@onready var ground_cracks: AnimatedSprite2D = $GroundCracks
@onready var waves: Node2D = $Waves
@onready var _visual_origin: Vector2 = $Visual.position
@onready var _impact_origin: Vector2 = $Impact.position
@onready var _spark_origin: Vector2 = $ArmorSpark.position

var remaining_hits: int = 20
var dead: bool = false
var _encounter_announced: bool = false
var facing: int = -1
var state: StringName = &"idle"
var _rng := RandomNumberGenerator.new()
var _player: Elizabeth
var _phase_left: float = 0.0
var _small_aim_x: float = 0.0
var _landing_position: Vector2 = Vector2.INF
var _flight_target: Vector2 = Vector2.INF
var _flight_speed: float = 0.0
var _flight_cancelled: bool = false
var _death_waits_for_ground: bool = false
var _death_finished: bool = false
var _fading: bool = false
var _approach_hops: int = 0


func _ready() -> void:
	_refresh_visual()
	_set_facing(initial_direction)
	_show_pose(&"idle")
	for effect: AnimatedSprite2D in [impact, armor_spark, dust, ground_cracks]: effect.hide()
	if Engine.is_editor_hint():
		return
	_rng.randomize()
	remaining_hits = hits_to_defeat
	_refresh_cracks()
	art.frame_changed.connect(_on_frame_changed)
	art.animation_finished.connect(_on_art_finished)
	motion.animation_finished.connect(_on_motion_finished)
	for effect: AnimatedSprite2D in [impact, armor_spark, dust, ground_cracks]:
		effect.animation_finished.connect(effect.hide)


func _refresh_visual() -> void:
	if not is_inside_tree() or art == null:
		return
	$Visual.scale = Vector2.ONE * artwork_scale
	art.centered = false
	art.offset = -frame_origin
	cracks.centered = false
	cracks.offset = -frame_origin
	if animation_frames != null: art.sprite_frames = animation_frames
	_refresh_cracks()


func _refresh_cracks() -> void:
	if not is_inside_tree() or cracks == null:
		return
	var received_fraction: float = float(hits_to_defeat - remaining_hits) / hits_to_defeat
	var stage: int = -1
	var thresholds: Array[float] = [first_crack_threshold, second_crack_threshold, third_crack_threshold]
	for index: int in thresholds.size():
		if received_fraction >= thresholds[index]: stage = index
	cracks.stop()
	cracks.visible = not dead and stage >= 0 and cracks.sprite_frames != null and cracks.sprite_frames.has_animation(&"damage") and stage < cracks.sprite_frames.get_frame_count(&"damage")
	if cracks.visible:
		cracks.animation = &"damage"
		cracks.frame = stage


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint(): return
	if $EncounterLimit.step_recovery(delta): return
	if global_position.y > cleanup_y:
		_cancel_waves()
		queue_free()
		return
	if dead:
		_step_defeat(delta)
		return
	_phase_left = maxf(0.0, _phase_left - delta)
	if is_instance_valid(_player) and _player.dead:
		_cancel_waves()
		_flight_cancelled = true
		_flight_speed = 0.0
		_player = null
		if state not in [&"small_jump", &"big_jump", &"fall"]: _enter_idle()
	match state:
		&"idle":
			velocity.x = 0.0
			var target: Elizabeth = _target_in_range()
			if target != null and is_on_floor():
				_player = target
				_announce_encounter()
				_enter_wait()
		&"wait":
			velocity.x = 0.0
			var target: Elizabeth = _target_in_range()
			if target == null: _enter_idle()
			elif _phase_left <= 0.0: _choose_action(target)
		&"small_prepare":
			velocity.x = 0.0
			if _target_in_range() == null: _enter_idle()
			elif _phase_left <= 0.0:
				var destination: Vector2 = _small_destination(_small_aim_x)
				if destination.is_finite(): _launch_jump(false, destination)
				else: _enter_wait()
		&"charge":
			velocity.x = 0.0
			var target: Elizabeth = _target_in_range()
			if target == null:
				_enter_idle()
			else:
				_landing_position = _big_destination(target.global_position.x)
				if not _landing_position.is_finite(): _begin_small(target)
				elif _phase_left <= 0.0: _launch_jump(true, _landing_position)
		&"small_jump", &"big_jump":
			velocity.x = clampf((_flight_target.x - global_position.x) / delta, -_flight_speed, _flight_speed)
		&"small_land", &"recover":
			velocity.x = 0.0
			if _phase_left <= 0.0:
				if _target_in_range() != null: _enter_wait()
				else: _enter_idle()
		&"fall":
			velocity.x = 0.0
	_move_with_gravity(delta)
	if state in [&"small_jump", &"big_jump"]:
		if is_on_wall() or is_on_ceiling():
			_flight_speed = 0.0
			_flight_cancelled = true
		if is_on_floor() and velocity.y >= 0.0: _finish_jump()
	elif not is_on_floor():
		_stop_motion()
		state = &"fall"
		_show_pose(&"fall")
	elif state == &"fall":
		_enter_idle()


func _target_in_range() -> Elizabeth:
	var tracked_limit := get_node_or_null("EncounterLimit") as EncounterLimit
	if is_instance_valid(_player) and not _player.dead and not EncounterLimit.is_protected(_player) and global_position.distance_to(_player.global_position) <= lose_distance:
		if tracked_limit == null or tracked_limit.allows_tracking(_player): return _player
	for candidate: Node2D in detector.get_overlapping_bodies():
		if candidate is Elizabeth and not candidate.dead:
			if EncounterLimit.is_protected(candidate): continue
			var limit: EncounterLimit = get_node_or_null("EncounterLimit") as EncounterLimit
			if limit != null and not limit.allows_target(candidate): continue
			return candidate as Elizabeth
	return null


func _enter_idle() -> void:
	state = &"idle"
	_phase_left = 0.0
	_stop_motion()
	_show_pose(&"idle")


func _enter_wait() -> void:
	state = &"wait"
	_phase_left = _rng.randf_range(minimum_decision_pause, maxf(minimum_decision_pause, maximum_decision_pause))
	_stop_motion()
	_show_pose(&"idle")


func _choose_action(target: Elizabeth) -> void:
	_player = target
	var close: bool = absf(target.global_position.x-global_position.x) <= stop_short_distance+16.0
	var choose_small: bool = not close and _approach_hops < maximum_approach_hops and _rng.randf() < small_jump_probability
	var destination: Vector2 = _big_destination(target.global_position.x) if not choose_small else Vector2.INF
	if not choose_small and destination.is_finite():
		state = &"charge"
		_phase_left = charge_time
		_landing_position = destination
		_face_target(destination.x)
		_show_pose(&"charge")
		motion.play(&"charge")
		_play_effect(dust, &"dust")
	else:
		_begin_small(target)


func _begin_small(target: Elizabeth) -> void:
	_stop_motion()
	_player = target
	_small_aim_x = target.global_position.x
	var destination: Vector2 = _small_destination(_small_aim_x)
	if not destination.is_finite() or absf(destination.x-global_position.x) < 4.0:
		_enter_wait()
		return
	state = &"small_prepare"
	_phase_left = small_preparation
	_face_target(_small_aim_x)
	_show_pose(&"small_prepare")


func _small_destination(target_x: float) -> Vector2:
	var difference: float = target_x - global_position.x
	var desired: float = signf(difference) * maxf(0.0, absf(difference) - stop_short_distance)
	var maximum: float = minf(maximum_small_advance, small_horizontal_speed * 2.0 * small_jump_impulse / gravity)
	var x: float = global_position.x + clampf(desired, -maximum, maximum)
	x = $EncounterLimit.clamp_destination_x(x, body.shape.get_rect().size.x * 0.5 + 3.0)
	if not _horizontal_clear(x): return Vector2.INF
	var ground: Vector2 = _ground_at(x)
	if not ground.is_finite() or global_position.y - ground.y > small_jump_impulse * small_jump_impulse / (2.0 * gravity) - 2.0:
		return Vector2.INF
	return ground if _landing_fits(ground) else Vector2.INF


func _big_destination(target_x: float) -> Vector2:
	var height: float = big_jump_impulse * big_jump_impulse / (2.0 * gravity)
	up_clearance.shape = body.shape
	up_clearance.position = body.position + Vector2(0, -1)
	up_clearance.target_position = Vector2(0, -height - 2)
	up_clearance.force_shapecast_update()
	if up_clearance.is_colliding(): return Vector2.INF
	var maximum: float = minf(maximum_big_advance, big_horizontal_speed * 2.0 * big_jump_impulse / gravity)
	var x: float = global_position.x + clampf(target_x - global_position.x, -maximum, maximum)
	x = $EncounterLimit.clamp_destination_x(x, body.shape.get_rect().size.x * 0.5 + 3.0)
	var ground: Vector2 = _ground_at(x)
	if not ground.is_finite() or not _landing_fits(ground): return Vector2.INF
	return ground


func _ground_at(x: float) -> Vector2:
	var half_width: float = body.shape.get_rect().size.x * 0.5 - 3.0
	var found: Array[Vector2] = []
	for offset: float in [-half_width, 0.0, half_width]:
		landing_probe.global_position = Vector2(x + offset, global_position.y - 32.0)
		landing_probe.force_raycast_update()
		if not landing_probe.is_colliding() or landing_probe.get_collision_normal().y > -0.5: return Vector2.INF
		found.append(landing_probe.get_collision_point())
	if absf(found[0].y - found[1].y) > 4.0 or absf(found[2].y - found[1].y) > 4.0: return Vector2.INF
	return Vector2(x, found[1].y)


func _landing_fits(point: Vector2) -> bool:
	landing_clearance.shape = body.shape
	landing_clearance.global_position = point + body.position + Vector2(0, -1)
	landing_clearance.force_shapecast_update()
	return not landing_clearance.is_colliding()


func _horizontal_clear(x: float) -> bool:
	path_probe.shape = body.shape
	path_probe.position = body.position + Vector2(0, -1)
	path_probe.target_position = Vector2(x - global_position.x, 0)
	path_probe.force_shapecast_update()
	return not path_probe.is_colliding()


func _launch_jump(big: bool, destination: Vector2) -> void:
	_approach_hops = 0 if big else _approach_hops+1
	_stop_motion()
	_flight_cancelled = false
	_flight_target = destination
	_landing_position = destination
	var impulse: float = big_jump_impulse if big else small_jump_impulse
	var flight_time: float = (impulse + sqrt(maxf(0, impulse * impulse + 2.0 * gravity * (destination.y - global_position.y)))) / gravity
	_flight_speed = minf(absf(destination.x - global_position.x) / maxf(flight_time, 0.01), big_horizontal_speed if big else small_horizontal_speed)
	velocity = Vector2(signf(destination.x - global_position.x) * _flight_speed, -impulse)
	_face_target(destination.x)
	state = &"big_jump" if big else &"small_jump"
	_show_pose(state)
	_play_effect(dust, &"dust")


func _move_with_gravity(delta: float) -> void:
	velocity.y = minf(velocity.y + gravity * delta, maximum_fall_speed)
	move_and_slide()


func _finish_jump() -> void:
	var big: bool = state == &"big_jump"
	velocity = Vector2.ZERO
	state = &"recover" if big else &"small_land"
	_phase_left = big_landing_recovery if big else small_landing_recovery
	_show_pose(state)
	_play_effect(dust, &"dust")
	if big and not _flight_cancelled and is_instance_valid(_player) and not _player.dead:
		GameAudio.play_effect(&"ground_wave", self)
		_play_effect(ground_cracks, &"ground")
		_spawn_waves()


func _spawn_waves() -> void:
	if shockwave_scene == null: return
	var hit_players: Dictionary = {}
	for direction: int in [-1, 1]:
		var wave: StatueShockwave = shockwave_scene.instantiate() as StatueShockwave
		if wave == null: continue
		waves.add_child(wave)
		wave.global_position = global_position + Vector2(direction * wave_start_offset, 0)
		wave.speed = wave_speed
		wave.maximum_distance = wave_distance
		wave.launch(self, direction, hit_players)


func _cancel_waves() -> void:
	for wave: Node in waves.get_children():
		wave.queue_free()


func _announce_encounter() -> void:
	if not _encounter_announced:
		_encounter_announced = true
		engaged.emit()

func receive_hit(hit_origin: Vector2 = Vector2.INF, damage: int = 1) -> bool:
	if dead or remaining_hits <= 0 or EncounterLimit.is_recovering_host(self): return false
	if state in [&"charge", &"big_jump"]:
		GameAudio.play_effect(&"armor", self)
		_place_impact(armor_spark, _spark_origin, hit_origin)
		_play_effect(armor_spark, &"armor")
		return false
	remaining_hits = maxi(0, remaining_hits - maxi(1, damage))
	GameAudio.enemy_damaged()
	_announce_encounter()
	_refresh_cracks()
	hit_reaction.stop()
	hit_reaction.play(&"hit")
	hit_reaction.advance(0.0)
	if remaining_hits > 0 and art.sprite_frames.has_animation(&"hurt"):
		art.speed_scale = 1.0
		art.play(&"hurt")
	_place_impact(impact, _impact_origin, hit_origin)
	_play_effect(impact, &"impact")
	if remaining_hits == 0:
		dead = true
		GameAudio.play_effect(&"stone_break", self)
		_refresh_cracks()
		collision_layer = 0
		_cancel_waves()
		_stop_motion()
		state = &"defeat"
		velocity.x = 0.0
		art.stop()
		art.speed_scale = 1.0
		art.play(&"defeat")
		died.emit()
	return true


func _place_impact(effect: AnimatedSprite2D, origin: Vector2, hit_origin: Vector2) -> void:
	effect.position = origin
	if hit_origin.is_finite():
		effect.position.x = signf(hit_origin.x - global_position.x) * body.shape.get_rect().size.x * 0.4
		effect.position.y = clampf(hit_origin.y - global_position.y - 54.0, -body.shape.get_rect().size.y + 15.0, -15.0)

func _begin_encounter_recovery() -> void:
	_cancel_waves()
	_flight_cancelled = true
	_flight_speed = 0.0
	_enter_idle()
	state = &"fall"
	_show_pose(&"fall")


func _step_defeat(delta: float) -> void:
	velocity.x = 0.0
	_move_with_gravity(delta)
	if _death_waits_for_ground and is_on_floor():
		_death_waits_for_ground = false
		art.set_frame_and_progress(4, 0.0)
		art.play(&"defeat")
	if _death_finished and is_on_floor() and not _fading:
		_fading = true
		motion.play(&"vanish")


func _on_frame_changed() -> void:
	if dead and art.animation == &"defeat" and art.frame >= 4 and not is_on_floor():
		_death_waits_for_ground = true
		art.pause()
		art.set_frame_and_progress(3, 1.0)


func _on_art_finished() -> void:
	if dead and art.animation == &"defeat": _death_finished = true
	elif not dead and art.animation == &"hurt":
		_show_pose(state if art.sprite_frames.has_animation(state) else &"idle")


func _on_motion_finished(clip: StringName) -> void:
	if dead and clip == &"vanish": queue_free()


func _face_target(x: float) -> void:
	if absf(x - global_position.x) > 0.1: _set_facing(1 if x > global_position.x else -1)


func _set_facing(direction: int) -> void:
	facing = -1 if direction < 0 else 1
	if art != null: art.flip_h = facing > 0
	if cracks != null: cracks.flip_h = facing > 0


func _stop_motion() -> void:
	motion.stop()
	$Visual.position = _visual_origin


func _show_pose(clip: StringName) -> void:
	art.stop()
	art.speed_scale = 1.0
	if not art.sprite_frames.has_animation(clip): return
	var duration: float = charge_time if clip == &"charge" else big_landing_recovery if clip == &"recover" else small_preparation if clip == &"small_prepare" else small_landing_recovery if clip == &"small_land" else 0.0
	if duration > 0:
		var exposure: float = 0
		for index: int in art.sprite_frames.get_frame_count(clip): exposure += art.sprite_frames.get_frame_duration(clip, index)
		art.speed_scale = exposure / art.sprite_frames.get_animation_speed(clip) / duration
	art.play(clip)


func _play_effect(effect: AnimatedSprite2D, clip: StringName) -> void:
	effect.show()
	effect.stop()
	effect.play(clip)
