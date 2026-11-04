@tool
class_name BlemioWarrior
extends CharacterBody2D

signal died
signal ground_slammed(wave: BlemioWarriorWave)

@export_group("Resistencia")
@export_range(1, 1000, 1) var hits_to_defeat: int = 16
@export_range(0.05, 2, 0.01) var hurt_recovery: float = 0.25
@export_range(0, 600, 1) var hurt_push: float = 80.0
@export_range(1, 5000, 1) var hurt_braking: float = 650.0

@export_group("Movimiento")
@export_range(1, 600, 1) var patrol_speed: float = 35.0
@export_range(1, 600, 1) var chase_speed: float = 85.0
@export_range(16, 1200, 1) var patrol_distance: float = 256.0
@export_range(0, 3, 0.05) var patrol_pause_min: float = 0.4
@export_range(0, 3, 0.05) var patrol_pause_max: float = 0.8
@export_range(1, 6000, 1) var acceleration: float = 700.0
@export_range(1, 6000, 1) var braking: float = 1400.0
@export_range(1, 5000, 1) var gravity: float = 1450.0
@export_range(1, 3000, 1) var maximum_fall_speed: float = 950.0
@export var cleanup_y: float = 1800.0
@export var random_seed: int = 0

@export_group("Objetivo y ataque")
@export_range(1, 1200, 1) var detection_distance: float = 400.0
@export_range(1, 1600, 1) var lose_distance: float = 560.0
@export_range(16, 200, 1) var attack_distance: float = 112.0
@export_range(0.05, 3, 0.025) var preparation_time: float = 0.8
@export_range(0.05, 2, 0.025) var slam_time: float = 0.375
@export_range(0.05, 3, 0.025) var recovery_time: float = 1.25

@export_range(0, 5, 0.05) var attack_pause: float = 0.6
@export_range(1, 3, 1) var axe_damage: int = 2
@export var shockwave_scene: PackedScene = preload("res://scenes/effects/blemio_warrior_wave.tscn")
@export_range(1, 1500, 1) var wave_speed: float = 320.0
@export_range(1, 3000, 1) var wave_distance: float = 320.0

@export_group("Presentación")
@export var animation_frames: SpriteFrames:
	set(value):
		animation_frames = value
		_refresh_visual()
@export_range(0.05, 2, 0.01) var artwork_scale: float = 0.45:
	set(value):
		artwork_scale = value
		_refresh_visual()
@export var frame_origin := Vector2(384, 704):
	set(value):
		frame_origin = value
		_refresh_visual()
@export_range(1, 300, 1) var walk_stride: float = 64.0
@export_enum("Izquierda:-1", "Derecha:1") var initial_direction: int = -1

@onready var art: AnimatedSprite2D = $Presentation/Visual/Art
@onready var poses: AnimationPlayer = $AttackPoses
@onready var reaction: AnimationPlayer = $HitReaction
@onready var contact: EnemyContactDamage = $Contact
@onready var axe: Area2D = $AxeFacing/Axe
@onready var axe_collision: CollisionShape2D = $AxeFacing/Axe/Collision
@onready var impact_point: Marker2D = $AxeFacing/Impact
@onready var waves: Node2D = $Waves
@onready var ground_cracks: AnimatedSprite2D = $GroundCracks
@onready var detector: Area2D = $Detector
@onready var dust: AnimatedSprite2D = $Dust
@onready var left_floor: RayCast2D = $Probes/LeftFloor
@onready var right_floor: RayCast2D = $Probes/RightFloor
@onready var left_wall: RayCast2D = $Probes/LeftWall
@onready var right_wall: RayCast2D = $Probes/RightWall

var remaining_hits: int = 16
var dead: bool = false
var state: StringName = &"idle"
var facing: int = -1
var _home: Vector2
var _player: Elizabeth
var _phase_elapsed: float = 0.0
var _phase_duration: float = 0.0
var _patrol_wait: float = 0.0
var _walk_travel: float = 0.0
var _random := RandomNumberGenerator.new()
var _suspended: bool = false
var axe_active: bool = false
var _cooldown: float = 0.0
var _impact_issued: bool = false
var _hit_players: Dictionary = {}
var _waves: Array[WeakRef] = []

func _ready() -> void:
	_refresh_visual()
	($Detector/Collision.shape as CircleShape2D).radius = maxf(detection_distance, lose_distance)
	_set_facing(initial_direction)
	if Engine.is_editor_hint(): return
	remaining_hits = hits_to_defeat
	_home = global_position
	if random_seed == 0: _random.randomize()
	else: _random.seed = random_seed
	art.animation_finished.connect(_on_animation_finished)
	dust.animation_finished.connect(dust.hide)
	ground_cracks.animation_finished.connect(ground_cracks.hide)
	for player: Node in get_tree().get_nodes_in_group("player"):
		if player is Elizabeth: player.died.connect(suspend_attacks)
	_enter(&"idle")

func _refresh_visual() -> void:
	if not is_inside_tree() or art == null: return
	$Presentation/Visual.scale = Vector2.ONE * artwork_scale
	art.centered = false
	art.offset = -frame_origin
	if animation_frames != null: art.sprite_frames = animation_frames

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint(): return
	var encounter := get_node_or_null("EncounterLimit") as EncounterLimit
	if encounter != null and encounter.step_recovery(delta): return
	if global_position.y > cleanup_y:
		_cancel_waves()
		queue_free()
		return
	if dead:
		_step_defeat(delta)
		return
	if is_instance_valid(_player) and _player.dead: suspend_attacks()
	if _suspended:
		velocity.x = 0
		_move(delta)
		return
	if $PoisonStatus.is_paralyzed():
		velocity.x = 0
		_move(delta)
		return
	_player = _find_target()
	_cooldown = maxf(0, _cooldown - delta)
	if state == &"windup" and _player == null:
		_cooldown = attack_pause
		_enter(&"idle")
	if not is_on_floor() and state in [&"windup", &"slam", &"recover"]: _enter(&"fall")
	match state:
		&"windup", &"slam", &"recover":
			velocity.x = move_toward(velocity.x, 0, braking * delta)
			var previous: float = _phase_elapsed
			_phase_elapsed += delta
			if state == &"slam":
				_step_axe(previous, _phase_elapsed)
				if dead or _suspended: return
				if not _impact_issued and _phase_elapsed + 0.000001 >= _frame_time(3):
					_impact_issued = true
					_ground_impact()
					if dead or _suspended: return
			_show_phase()
			if _phase_elapsed >= _phase_duration:
				if state == &"windup": _enter(&"slam", slam_time)
				elif state == &"slam": _enter(&"recover", recovery_time)
				else:
					_cooldown = attack_pause
					_enter(&"idle")
		&"hurt":
			_phase_elapsed += delta
			velocity.x = move_toward(velocity.x, 0, hurt_braking * delta)
			if _phase_elapsed >= hurt_recovery: _enter(&"idle" if is_on_floor() else &"fall")
		&"fall":
			velocity.x = move_toward(velocity.x, 0, braking * delta)
		_:
			_choose_movement(delta)
	var before: Vector2 = global_position
	_move(delta)
	if not is_on_floor() and state in [&"idle", &"walk", &"chase"]: _enter(&"fall")
	elif is_on_floor() and state == &"fall": _enter(&"idle")
	if state in [&"idle", &"walk", &"chase"]:
		var travel: float = absf(global_position.x - before.x)
		if travel > 0.01: _show_walk(travel)
		elif art.animation != &"idle" or not art.is_playing(): _play(&"idle")

func _show_walk(travel: float) -> void:
	_walk_travel += travel
	art.stop()
	art.animation = &"walk"
	var exposure: float = 0
	for index: int in art.sprite_frames.get_frame_count(&"walk"):
		exposure += art.sprite_frames.get_frame_duration(&"walk", index)
	var pose: float = fposmod(_walk_travel / walk_stride * exposure, exposure)
	for index: int in art.sprite_frames.get_frame_count(&"walk"):
		var duration: float = art.sprite_frames.get_frame_duration(&"walk", index)
		if pose < duration:
			art.set_frame_and_progress(index, pose / duration)
			return
		pose -= duration

func _choose_movement(delta: float) -> void:
	var desired: float = 0
	if _player != null:
		var difference: float = _player.global_position.x - global_position.x
		if absf(difference) <= attack_distance and absf(_player.global_position.y - global_position.y) <= 96 and is_on_floor():
			if _cooldown <= 0:
				if absf(difference) > 8: _set_facing(1 if difference > 0 else -1)
				velocity.x = 0
				_enter(&"windup", preparation_time)
				return
			state = &"idle"
		else:
			if absf(difference) > 8:
				_set_facing(1 if difference > 0 else -1)
				if _can_advance(facing): desired = facing * chase_speed
			state = &"chase"
	else:
		state = &"walk"
		_patrol_wait = maxf(0, _patrol_wait - delta)
		if _patrol_wait <= 0:
			var beyond: bool = (global_position.x <= _home.x - patrol_distance and facing < 0) or (global_position.x >= _home.x + patrol_distance and facing > 0)
			if beyond or not _can_advance(facing):
				_set_facing(-facing)
				_patrol_wait = _random.randf_range(patrol_pause_min, maxf(patrol_pause_min, patrol_pause_max))
			else: desired = facing * patrol_speed
	velocity.x = move_toward(velocity.x, desired, (acceleration if desired != 0 else braking) * delta)

func _find_target() -> Elizabeth:
	if is_instance_valid(_player) and not _target_allowed(_player, true): _player = null
	if is_instance_valid(_player) and not _player.dead and global_position.distance_to(_player.global_position) <= lose_distance: return _player
	var nearest: Elizabeth
	var distance: float = detection_distance
	for candidate: Node2D in detector.get_overlapping_bodies():
		if not candidate is Elizabeth or candidate.dead or not _target_allowed(candidate): continue
		var current: float = global_position.distance_to(candidate.global_position)
		if current <= distance and _can_see(candidate):
			nearest = candidate
			distance = current
	return nearest

func _can_see(candidate: Elizabeth) -> bool:
	var ray := PhysicsRayQueryParameters2D.create(global_position + Vector2(0, -136), candidate.body.global_position, 1)
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()

func _can_advance(direction: int) -> bool:
	var limit := get_node_or_null("EncounterLimit") as EncounterLimit
	if limit != null and not limit.allows_point(global_position+Vector2(direction*48,0)): return false
	var ground: RayCast2D = left_floor if direction < 0 else right_floor
	var wall: RayCast2D = left_wall if direction < 0 else right_wall
	ground.force_raycast_update()
	wall.force_raycast_update()
	return ground.is_colliding() and ground.get_collision_normal().y < -0.55 and not wall.is_colliding()

func _enter(next: StringName, duration: float = 0) -> void:
	poses.stop()
	axe_active = false
	state = next
	_phase_elapsed = 0
	_phase_duration = duration
	if next == &"slam":
		_impact_issued = false
		_hit_players = {}
	if next in [&"windup", &"slam", &"recover"]:
		art.stop()
		art.animation = next
		art.frame = 0
		poses.play(next)
		poses.pause()
		_show_phase()
	elif next == &"hurt": _play(&"hurt" if is_on_floor() else &"hurt_air", hurt_recovery)
	elif next == &"fall": _play(&"fall")
	else: _play(&"idle")

func _move(delta: float) -> void:
	velocity.y = minf(velocity.y + gravity * delta, maximum_fall_speed)
	move_and_slide()

func _set_facing(direction: int) -> void:
	facing = -1 if direction < 0 else 1
	if art != null: art.flip_h = facing > 0
	$AxeFacing.scale.x = -float(facing)

func _play(clip: StringName, duration: float = 0) -> void:
	if art.sprite_frames == null or not art.sprite_frames.has_animation(clip): return
	art.speed_scale = 1
	if duration > 0:
		var exposure: float = 0
		for index: int in art.sprite_frames.get_frame_count(clip): exposure += art.sprite_frames.get_frame_duration(clip, index)
		art.speed_scale = exposure / art.sprite_frames.get_animation_speed(clip) / duration
	art.play(clip)

func receive_hit(hit_origin: Vector2 = Vector2.INF, damage: int = 1, with_reaction: bool = true) -> bool:
	if dead or _suspended or _is_recovering(): return false
	remaining_hits = maxi(0, remaining_hits - maxi(1, damage))
	GameAudio.enemy_damaged()
	if with_reaction:
		reaction.stop()
		reaction.play(&"hit")
		reaction.advance(0)
	if remaining_hits == 0:
		dead = true
		poses.stop()
		_cancel_waves()
		axe_active = false
		contact.active = false
		collision_layer = 0
		velocity.x = 0
		state = &"defeat" if is_on_floor() else &"defeat_air"
		_play(state)
		died.emit()
	elif with_reaction and state != &"slam" and $HitResponse.try_stagger():
		_cooldown = attack_pause
		var direction: float = -float(facing)
		if hit_origin.is_finite() and absf(global_position.x-hit_origin.x) > 0.1: direction = signf(global_position.x-hit_origin.x)
		velocity.x = direction * hurt_push
		_enter(&"hurt", hurt_recovery)
	return true

func can_deal_contact_damage() -> bool:
	return not dead and not _suspended and not _is_recovering() and (not is_instance_valid(_player) or not _player.dead)

func occupied_rect() -> Rect2:
	var rectangle := Rect2(-128, -304, 256, 304)
	if dead: rectangle = Rect2(-160, -192 if not is_on_floor() else -112, 320, 192 if not is_on_floor() else 112)
	return Rect2(global_position + rectangle.position, rectangle.size)

func _step_defeat(delta: float) -> void:
	_move(delta)
	if is_on_floor() and state == &"defeat_air":
		state = &"defeat"
		_play(&"defeat")
		# The first two ground poses start upright; an airborne corpse lands
		# directly into the collapse instead of standing up again.
		art.frame = mini(2, art.sprite_frames.get_frame_count(&"defeat") - 1)

func _on_animation_finished() -> void:
	if dead and state == &"defeat" and art.animation == &"defeat": queue_free()


func _exposure(clip: StringName) -> float:
	var total: float = 0
	for index: int in art.sprite_frames.get_frame_count(clip): total += art.sprite_frames.get_frame_duration(clip, index)
	return total

func _pose_at(elapsed: float) -> Vector2:
	var exposure: float = clampf(elapsed / maxf(_phase_duration, 0.001), 0, 0.999999) * _exposure(state)
	for index: int in art.sprite_frames.get_frame_count(state):
		var weight: float = art.sprite_frames.get_frame_duration(state, index)
		if exposure < weight: return Vector2(index, exposure / weight)
		exposure -= weight
	return Vector2.ZERO

func _seek_pose(elapsed: float) -> void:
	var animation: Animation = poses.get_animation(state)
	if animation == null: return
	var drawing: Vector2 = _pose_at(elapsed)
	var progress: float = (drawing.x + drawing.y) / maxf(1, art.sprite_frames.get_frame_count(state))
	poses.seek(minf(progress * animation.length + 0.000001, animation.length), true)

func _show_phase() -> void:
	var drawing: Vector2 = _pose_at(_phase_elapsed)
	art.set_frame_and_progress(int(drawing.x), drawing.y)
	_seek_pose(_phase_elapsed)

func _frame_time(index: int) -> float:
	var before: float = 0
	for frame: int in mini(index, art.sprite_frames.get_frame_count(&"slam")):
		before += art.sprite_frames.get_frame_duration(&"slam", frame)
	return slam_time * before / maxf(_exposure(&"slam"), 0.001)

func _step_axe(previous: float, current: float) -> void:
	var start: float = _frame_time(2)
	var end: float = _frame_time(4)
	axe_active = current >= start and current < end
	if dead or _suspended or previous >= end or current < start or axe_collision.shape == null: return
	var rectangle: Rect2 = axe_collision.shape.get_rect()
	var corners := PackedVector2Array([rectangle.position, Vector2(rectangle.end.x, rectangle.position.y), rectangle.end, Vector2(rectangle.position.x, rectangle.end.y)])
	var points := PackedVector2Array()
	# Sweep the complete blade volume across the active part of this physics tick.
	for time: float in [maxf(previous, start), minf(current, end - 0.000001)]:
		_seek_pose(time)
		for corner: Vector2 in corners: points.append(axe_collision.global_transform * corner)
	var swept := ConvexPolygonShape2D.new()
	var hull: PackedVector2Array = Geometry2D.convex_hull(points)
	if hull.size() > 3 and hull[0].is_equal_approx(hull[-1]): hull.remove_at(hull.size() - 1)
	swept.points = hull
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = swept
	query.transform = Transform2D.IDENTITY
	query.collision_mask = axe.collision_mask
	for result: Dictionary in get_world_2d().direct_space_state.intersect_shape(query, 16):
		var player: Node2D = result.collider
		if not player is Elizabeth or player.dead or EncounterLimit.is_protected(player) or _hit_players.has(player.get_instance_id()): continue
		var sight := PhysicsRayQueryParameters2D.create(global_position + Vector2(0, -100), player.body.global_position, 1)
		if not get_world_2d().direct_space_state.intersect_ray(sight).is_empty(): continue
		var ground_sight := PhysicsRayQueryParameters2D.create(global_position + Vector2(0, -12), player.global_position + Vector2(0, -12), 1)
		if not get_world_2d().direct_space_state.intersect_ray(ground_sight).is_empty(): continue
		if player.receive_hit(axe_collision.global_position, axe_damage): _hit_players[player.get_instance_id()] = true
		if dead or _suspended: break

func _ground_impact() -> void:
	if dead or _suspended or shockwave_scene == null: return
	var point: Vector2 = impact_point.global_position
	var ray := PhysicsRayQueryParameters2D.create(point + Vector2(0, -24), point + Vector2(0, 32), 1)
	var ground: Dictionary = get_world_2d().direct_space_state.intersect_ray(ray)
	if ground.is_empty() or ground.normal.y > -0.55 or absf(ground.position.y - point.y) > 6: return
	point = ground.position
	for effect: AnimatedSprite2D in [dust, ground_cracks]:
		effect.position = to_local(point)
		effect.show()
		effect.stop()
		effect.play(&"dust" if effect == dust else &"ground")
	var created: Node = shockwave_scene.instantiate()
	if not created is BlemioWarriorWave:
		created.free()
		return
	var wave := created as BlemioWarriorWave
	wave.speed = wave_speed
	wave.maximum_distance = wave_distance
	wave.prepare(self, facing, _hit_players, point)
	_waves = _waves.filter(func(reference: WeakRef): return is_instance_valid(reference.get_ref()))
	_waves.append(weakref(wave))
	wave.spawn_in.call_deferred(waves)
	ground_slammed.emit(wave)

func _cancel_waves() -> void:
	for reference: WeakRef in _waves:
		var wave := reference.get_ref() as BlemioWarriorWave
		if is_instance_valid(wave): wave.cancel()
	_waves.clear()

func suspend_attacks() -> void:
	_suspended = true
	axe_active = false
	contact.active = false
	_cancel_waves()
	if not dead: _enter(&"idle")

func _exit_tree() -> void:
	if not Engine.is_editor_hint(): _cancel_waves()

func _target_allowed(candidate: Elizabeth, tracking: bool = false) -> bool:
	if EncounterLimit.is_protected(candidate): return false
	var limit := get_node_or_null("EncounterLimit") as EncounterLimit
	return limit == null or (limit.allows_tracking(candidate) if tracking else limit.allows_target(candidate))

func receive_poison(origin: Vector2) -> bool:
	if dead or _suspended or _is_recovering(): return false
	return $PoisonStatus.apply(origin)

func _is_recovering() -> bool:
	var encounter := get_node_or_null("EncounterLimit") as EncounterLimit
	return encounter != null and encounter.recovering
