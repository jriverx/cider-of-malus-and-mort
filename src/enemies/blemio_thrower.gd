@tool
class_name BlemioThrower
extends CharacterBody2D

signal died
signal arm_thrown(arm: BlemioArm)

@export_group("Resistencia")
@export_range(1, 1000, 1) var hits_to_defeat: int = 10
@export_range(0.05, 2, 0.01) var hurt_recovery: float = 0.25
@export_range(0.1, 3, 0.05) var defeat_duration: float = 0.75

@export_group("Objetivo y lanzamiento")
@export_range(1, 1600, 1) var detection_distance: float = 520.0
@export_range(1, 2000, 1) var lose_distance: float = 640.0
@export_range(1, 1600, 1) var attack_distance: float = 520.0
@export_range(0.05, 3, 0.025) var preparation_time: float = 0.65
@export_range(0.05, 2, 0.025) var throw_time: float = 0.25
@export_range(0.05, 3, 0.025) var recovery_time: float = 0.5
@export_range(0, 5, 0.05) var attack_pause: float = 1.25
@export var arm_scene: PackedScene = preload("res://scenes/enemies/blemio_arm.tscn")
@export_node_path("Node2D") var projectiles_path: NodePath

@export_group("Terreno")
@export_range(1, 5000, 1) var gravity: float = 1450.0
@export var cleanup_y: float = 1800.0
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
@export_enum("Izquierda:-1", "Derecha:1") var initial_direction: int = -1

@onready var art: AnimatedSprite2D = $Presentation/Facing/Visual/Art
@onready var poses: AnimationPlayer = $AttackPoses
@onready var reaction: AnimationPlayer = $HitReaction
@onready var contact: EnemyContactDamage = $Facing/Contact
@onready var release: Marker2D = $Facing/Release
@onready var detector: Area2D = $Detector

var remaining_hits: int = 10
var dead: bool = false
var state: StringName = &"idle"
var facing: int = -1
var _player: Elizabeth
var _elapsed: float = 0.0
var _duration: float = 0.0
var _cooldown: float = 0.0
var _released: bool = false
var _suspended: bool = false
var _arms: Array[WeakRef] = []
var _committed_aim := Vector2.ZERO

func _ready() -> void:
	_refresh_visual()
	($Detector/Collision.shape as CircleShape2D).radius = maxf(detection_distance, lose_distance)
	_set_facing(initial_direction)
	if Engine.is_editor_hint(): return
	remaining_hits = hits_to_defeat
	art.animation_finished.connect(_on_animation_finished)
	for player: Node in get_tree().get_nodes_in_group("player"):
		if player is Elizabeth: player.died.connect(suspend_attacks)
	_enter(&"idle")

func _refresh_visual() -> void:
	if not is_inside_tree() or art == null: return
	$Presentation/Facing/Visual.scale = Vector2.ONE * artwork_scale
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
	velocity.x = 0
	velocity.y += gravity * delta
	move_and_slide()
	if dead or _suspended: return
	if $PoisonStatus.is_paralyzed(): return
	if is_instance_valid(_player) and _player.dead:
		suspend_attacks()
		return
	_player = _find_target()
	_cooldown = maxf(0, _cooldown - delta)
	if state == &"windup" or (state == &"throw" and not _released):
		if not _can_release():
			_cooldown = attack_pause
			_enter(&"idle")
			return
	match state:
		&"windup", &"throw", &"recover":
			_elapsed += delta
			_show_phase()
			if state == &"throw" and not _released and _elapsed >= _release_time():
				_released = true
				_throw_arm()
			if _elapsed >= _duration:
				if state == &"windup": _enter(&"throw", throw_time)
				elif state == &"throw": _enter(&"recover", recovery_time)
				else:
					_cooldown = attack_pause
					_enter(&"idle")
		&"hurt":
			_elapsed += delta
			if _elapsed >= hurt_recovery: _enter(&"idle")
		_:
			if _cooldown <= 0 and _player != null and is_on_floor() and global_position.distance_to(_player.global_position) <= attack_distance:
				_set_facing(1 if _player.global_position.x > global_position.x else -1)
				_enter(&"windup", preparation_time)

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
	var ray := PhysicsRayQueryParameters2D.create(global_position + Vector2(0, -82), candidate.body.global_position, 1)
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()

func _can_release() -> bool:
	if _player == null or _player.dead or not is_on_floor(): return false
	return global_position.distance_to(_player.global_position) <= lose_distance and _target_allowed(_player, true)

func _enter(next: StringName, duration: float = 0) -> void:
	poses.stop()
	state = next
	_elapsed = 0
	_duration = duration
	if next == &"windup" and is_instance_valid(_player): _committed_aim = _player.body.global_position
	if next == &"throw": _released = false
	if next in [&"windup", &"throw", &"recover"]:
		art.stop()
		art.animation = next
		art.frame = 0
		if poses.has_animation(next):
			poses.play(next)
			poses.pause()
		_show_phase()
	elif next == &"hurt": _play(&"hurt", hurt_recovery)
	elif next == &"defeat": _play(&"defeat", defeat_duration)
	else: _play(&"idle")

func _exposure(clip: StringName) -> float:
	var total: float = 0
	for index: int in art.sprite_frames.get_frame_count(clip): total += art.sprite_frames.get_frame_duration(clip, index)
	return total

func _show_phase() -> void:
	var progress: float = clampf(_elapsed / maxf(_duration, 0.001), 0, 0.999999)
	var exposure: float = progress * _exposure(state)
	for index: int in art.sprite_frames.get_frame_count(state):
		var frame_duration: float = art.sprite_frames.get_frame_duration(state, index)
		if exposure < frame_duration:
			art.set_frame_and_progress(index, exposure / frame_duration)
			break
		exposure -= frame_duration
	var animation: Animation = poses.get_animation(state)
	if animation != null: poses.seek(progress * animation.length, true)

func _release_time() -> float:
	# The third drawing starts after the first two exposures, even if edited.
	var before_release: float = 0
	for index: int in mini(2, art.sprite_frames.get_frame_count(&"throw")):
		before_release += art.sprite_frames.get_frame_duration(&"throw", index)
	return throw_time * before_release / maxf(_exposure(&"throw"), 0.001)

func _throw_arm() -> void:
	if not _can_release() or arm_scene == null: return
	var container := get_node_or_null(projectiles_path) as Node2D if not projectiles_path.is_empty() else null
	if container == null:
		var ancestor: Node = get_parent()
		while ancestor != null and not ancestor.has_node("Projectiles"): ancestor = ancestor.get_parent()
		container = ancestor.get_node("Projectiles") as Node2D if ancestor != null else get_parent() as Node2D
	var created: Node = arm_scene.instantiate()
	if not created is BlemioArm:
		created.free()
		return
	var arm := created as BlemioArm
	arm.level_bounds = projectile_bounds
	var aim: Vector2 = _player.body.global_position if (_player.body.global_position.x-release.global_position.x)*facing > 0 else _committed_aim
	arm.configure(self, _player, release.global_position, aim)
	_arms = _arms.filter(func(reference: WeakRef): return is_instance_valid(reference.get_ref()))
	_arms.append(weakref(arm))
	# Keep spawning outside the physics query flush, and preserve this aim snapshot.
	arm.spawn_in.call_deferred(container)
	arm_thrown.emit(arm)

func _play(clip: StringName, duration: float = 0) -> void:
	art.speed_scale = 1
	if duration > 0:
		art.speed_scale = _exposure(clip) / art.sprite_frames.get_animation_speed(clip) / duration
	art.play(clip)

func _set_facing(direction: int) -> void:
	facing = -1 if direction < 0 else 1
	$Facing.scale.x = -float(facing)
	$Presentation/Facing.scale.x = -float(facing)

func receive_hit(_hit_origin: Vector2 = Vector2.INF, damage: int = 1, with_reaction: bool = true) -> bool:
	if dead or _suspended or _is_recovering(): return false
	remaining_hits = maxi(0, remaining_hits - maxi(1, damage))
	GameAudio.enemy_damaged()
	if with_reaction:
		reaction.stop()
		reaction.play(&"hit")
		reaction.advance(0)
	if remaining_hits == 0:
		dead = true
		contact.active = false
		collision_layer = 0
		cancel_projectiles()
		_enter(&"defeat")
		died.emit()
	elif with_reaction and state != &"throw" and $HitResponse.try_stagger():
		_cooldown = attack_pause
		_enter(&"hurt", hurt_recovery)
	return true

func can_deal_contact_damage() -> bool:
	return not dead and not _suspended and not _is_recovering() and (not is_instance_valid(_player) or not _player.dead)

func occupied_rect() -> Rect2:
	var center: float = -facing * 24.0
	return Rect2(global_position + Vector2(center - 96, -136), Vector2(192, 136))

func cancel_projectiles() -> void:
	for reference: WeakRef in _arms:
		var arm: BlemioArm = reference.get_ref() as BlemioArm
		if is_instance_valid(arm): arm.cancel()
	_arms.clear()

func suspend_attacks() -> void:
	_suspended = true
	contact.active = false
	cancel_projectiles()
	if not dead: _enter(&"idle")

func _exit_tree() -> void:
	if not Engine.is_editor_hint(): cancel_projectiles()

func _on_animation_finished() -> void:
	if dead and art.animation == &"defeat": queue_free()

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
