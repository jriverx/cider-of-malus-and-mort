@tool
class_name BlemioSpitter
extends CharacterBody2D

signal died
signal drop_emitted(drop: BlemioSpit)

@export_group("Resistencia")
@export_range(1, 1000, 1) var hits_to_defeat: int = 10
@export_range(0.05, 2, 0.01) var hurt_recovery: float = 0.25
@export_range(0, 600, 1) var hurt_push: float = 120.0
@export_range(1, 5000, 1) var hurt_braking: float = 650.0

@export_group("Movimiento")
@export_range(1, 600, 1) var patrol_speed: float = 45.0
@export_range(1, 600, 1) var chase_speed: float = 110.0
@export_range(16, 1200, 1) var patrol_distance: float = 256.0
@export_range(0, 3, 0.05) var patrol_pause_min: float = 0.4
@export_range(0, 3, 0.05) var patrol_pause_max: float = 0.8
@export_range(1, 6000, 1) var acceleration: float = 900.0
@export_range(1, 6000, 1) var braking: float = 1400.0
@export_range(1, 5000, 1) var gravity: float = 1450.0
@export_range(1, 3000, 1) var maximum_fall_speed: float = 950.0
@export var cleanup_y: float = 1800.0
@export var random_seed: int = 0

@export_group("Objetivo y ataque")
@export_range(1, 1200, 1) var detection_distance: float = 400.0
@export_range(1, 1600, 1) var lose_distance: float = 560.0
@export_range(16, 1200, 1) var attack_distance: float = 320.0
@export_range(48, 320, 8) var approach_distance: float = 144.0
@export_range(0.05, 3, 0.025) var preparation_time: float = 0.65
@export_range(0.05, 2, 0.025) var spit_time: float = 0.375
@export_range(0.05, 3, 0.025) var recovery_time: float = 0.625

@export_range(0, 5, 0.05) var attack_pause: float = 1.5
@export_range(1, 12, 1) var burst_count: int = 5
@export_range(0, 45, 0.5) var burst_spread_degrees: float = 8.0
@export var spit_scene: PackedScene = preload("res://scenes/enemies/blemio_spit.tscn")
@export_node_path("Node2D") var projectiles_path: NodePath
@export var projectile_bounds := Rect2(-4096, -4096, 32768, 32768)

@export_group("Presentación")
@export var animation_frames: SpriteFrames:
	set(value):
		animation_frames = value
		_refresh_visual()
@export_range(0.05, 2, 0.01) var artwork_scale: float = 0.45:
	set(value):
		artwork_scale = value
		_refresh_visual()
@export var frame_origin := Vector2(256, 448):
	set(value):
		frame_origin = value
		_refresh_visual()
@export_range(1, 300, 1) var walk_stride: float = 55.0
@export_enum("Izquierda:-1", "Derecha:1") var initial_direction: int = -1

@onready var art: AnimatedSprite2D = $Presentation/Visual/Art
@onready var poses: AnimationPlayer = $AttackPoses
@onready var reaction: AnimationPlayer = $HitReaction
@onready var contact: EnemyContactDamage = $Contact
@onready var mouth: Marker2D = $MouthFacing/Mouth
@onready var detector: Area2D = $Detector
@onready var left_floor: RayCast2D = $Probes/LeftFloor
@onready var right_floor: RayCast2D = $Probes/RightFloor
@onready var left_wall: RayCast2D = $Probes/LeftWall
@onready var right_wall: RayCast2D = $Probes/RightWall

var remaining_hits: int = 10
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
var _cooldown: float = 0.0
var _shots_emitted: int = 0
var _committed_aim := Vector2.ZERO
var _burst_direction := Vector2.ZERO
var _burst_target: WeakRef
var _hit_players: Dictionary = {}
var _drops: Array[WeakRef] = []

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
		cancel_projectiles()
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
	if state == &"windup" or (state == &"spit" and _shots_emitted == 0):
		if not _can_release():
			_cooldown = attack_pause
			_enter(&"idle")
	if not is_on_floor() and state in [&"windup", &"spit", &"recover"]: _enter(&"fall")
	match state:
		&"windup", &"spit", &"recover":
			velocity.x = move_toward(velocity.x, 0, braking * delta)
			_phase_elapsed += delta
			_show_phase()
			if state == &"spit": _step_burst()
			if dead or _suspended: return
			if _phase_elapsed >= _phase_duration:
				if state == &"windup": _enter(&"spit", spit_time)
				elif state == &"spit": _enter(&"recover", recovery_time)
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
		if global_position.distance_to(_player.global_position) <= attack_distance and is_on_floor():
			if _cooldown <= 0:
				if absf(difference) > 1: _set_facing(1 if difference > 0 else -1)
				velocity.x = 0
				_enter(&"windup", preparation_time)
				return
			state = &"idle"
			if absf(difference) > approach_distance:
				_set_facing(1 if difference > 0 else -1)
				if _can_advance(facing): desired = facing * chase_speed
				state = &"chase"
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
	var ray := PhysicsRayQueryParameters2D.create(mouth.global_position, candidate.body.global_position, 1)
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
	state = next
	_phase_elapsed = 0
	_phase_duration = duration
	if next == &"windup" and is_instance_valid(_player): _committed_aim = _player.body.global_position
	if next == &"spit":
		_shots_emitted = 0
		_burst_direction = Vector2.ZERO
		_burst_target = null
		_hit_players = {}
	if next in [&"windup", &"spit", &"recover"]:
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
	$MouthFacing.scale.x = -float(facing)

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
		cancel_projectiles()
		contact.active = false
		collision_layer = 0
		velocity.x = 0
		state = &"defeat" if is_on_floor() else &"defeat_air"
		_play(state)
		died.emit()
	elif with_reaction and state != &"spit" and $HitResponse.try_stagger():
		_cooldown = attack_pause
		var direction: float = -float(facing)
		if hit_origin.is_finite() and absf(global_position.x-hit_origin.x) > 0.1: direction = signf(global_position.x-hit_origin.x)
		velocity.x = direction * hurt_push
		_enter(&"hurt", hurt_recovery)
	return true

func can_deal_contact_damage() -> bool:
	return not dead and not _suspended and not _is_recovering() and (not is_instance_valid(_player) or not _player.dead)

func occupied_rect() -> Rect2:
	var rectangle := Rect2(-33, -172, 66, 172)
	if dead: rectangle = Rect2(-104, -172 if not is_on_floor() else -64, 208, 172 if not is_on_floor() else 64)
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
	for index: int in art.sprite_frames.get_frame_count(clip):
		total += art.sprite_frames.get_frame_duration(clip, index)
	return total

func _show_phase() -> void:
	var progress: float = clampf(_phase_elapsed / maxf(_phase_duration, 0.001), 0, 0.999999)
	var exposure: float = progress * _exposure(state)
	for index: int in art.sprite_frames.get_frame_count(state):
		var weight: float = art.sprite_frames.get_frame_duration(state, index)
		if exposure < weight:
			art.set_frame_and_progress(index, exposure / weight)
			break
		exposure -= weight
	var animation: Animation = poses.get_animation(state)
	if animation != null:
		# Pose tracks describe drawings; altered exposures must not move the mouth early.
		var pose: float = (art.frame + art.frame_progress) / maxf(1, art.sprite_frames.get_frame_count(state))
		poses.seek(minf(pose * animation.length + 0.000001, animation.length), true)

func _can_release() -> bool:
	if _player == null or _player.dead or not is_on_floor(): return false
	return global_position.distance_to(_player.global_position) <= lose_distance and _target_allowed(_player, true)

func _release_time() -> float:
	var before: float = 0
	for index: int in mini(2, art.sprite_frames.get_frame_count(&"spit")):
		before += art.sprite_frames.get_frame_duration(&"spit", index)
	return spit_time * before / maxf(_exposure(&"spit"), 0.001)

func _shot_time(index: int) -> float:
	var start: float = _release_time()
	return start + index * (spit_time - start) * 0.5 / maxi(1, burst_count - 1)

func _step_burst() -> void:
	while not dead and not _suspended and state == &"spit" and _shots_emitted < burst_count and _phase_elapsed + 0.000001 >= _shot_time(_shots_emitted):
		if _shots_emitted == 0:
			if not _can_release(): return
			_burst_target = weakref(_player)
			var aim: Vector2 = _player.body.global_position if (_player.body.global_position.x-mouth.global_position.x)*facing > 0 else _committed_aim
			_burst_direction = (aim - mouth.global_position).normalized()
		_emit_drop(_shots_emitted)
		_shots_emitted += 1

func _emit_drop(index: int) -> void:
	if dead or _suspended: return
	var target: Elizabeth = _burst_target.get_ref() if _burst_target != null else null
	if spit_scene == null or not is_instance_valid(target) or target.dead: return
	var container := get_node_or_null(projectiles_path) as Node2D if not projectiles_path.is_empty() else null
	if container == null:
		var ancestor: Node = get_parent()
		while ancestor != null and not ancestor.has_node("Projectiles"): ancestor = ancestor.get_parent()
		container = ancestor.get_node("Projectiles") as Node2D if ancestor != null else get_parent() as Node2D
	var created: Node = spit_scene.instantiate()
	if not created is BlemioSpit:
		created.free()
		return
	var drop := created as BlemioSpit
	var spread: float = lerpf(-burst_spread_degrees, burst_spread_degrees, float(index) / maxi(1, burst_count - 1)) if burst_count > 1 else 0.0
	drop.level_bounds = projectile_bounds
	drop.configure(self, target, mouth.global_position, _burst_direction.rotated(deg_to_rad(spread)), _hit_players)
	_drops = _drops.filter(func(reference: WeakRef): return is_instance_valid(reference.get_ref()))
	_drops.append(weakref(drop))
	drop.spawn_in.call_deferred(container)
	drop_emitted.emit(drop)

func cancel_projectiles() -> void:
	for reference: WeakRef in _drops:
		var drop := reference.get_ref() as BlemioSpit
		if is_instance_valid(drop): drop.cancel()
	_drops.clear()

func suspend_attacks() -> void:
	_suspended = true
	contact.active = false
	cancel_projectiles()
	if not dead: _enter(&"idle")

func _exit_tree() -> void:
	if not Engine.is_editor_hint(): cancel_projectiles()

func _target_allowed(candidate: Elizabeth, tracking: bool = false) -> bool:
	if EncounterLimit.is_protected(candidate): return false
	var limit := get_node_or_null("EncounterLimit") as EncounterLimit
	return limit == null or limit.allows_detection(candidate, lose_distance if tracking else detection_distance)

func receive_poison(origin: Vector2) -> bool:
	if dead or _suspended or _is_recovering(): return false
	return $PoisonStatus.apply(origin)

func _is_recovering() -> bool:
	var encounter := get_node_or_null("EncounterLimit") as EncounterLimit
	return encounter != null and encounter.recovering
