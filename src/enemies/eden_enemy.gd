class_name EdenEnemy
extends CharacterBody2D

## Shared combat/animation contract; each Eden creature supplies its locomotion.
signal died
signal state_changed(current: StringName)

@export_group("Combat")
@export_range(1, 100, 1) var hits_to_defeat: int = 10
@export var gravity: float = 1450.0
@export var hurt_duration: float = 0.25
@export var cleanup_y: float = 1600.0
@export var initial_direction: int = -1
@export_group("Detection")
@export var detection_distance: float = 360.0
@export var loss_distance: float = 560.0
@export_group("Presentation")
@export var idle_cycle_duration: float = 1.75
@export var defeat_duration: float = 0.65
@export var corpse_duration: float = 0.7
@export var fade_duration: float = 0.35

var remaining_hits: int
var dead: bool = false
var state: StringName = &"idle"
var state_elapsed: float = 0.0
var facing: int = 1
var attack_enabled: bool = false
var _suspended: bool = false
var _tracking: bool = false
var _player: Elizabeth
var _origin := Vector2.ZERO
var _death_elapsed: float = 0.0
var _attack_targets: Dictionary = {}
var _previous_attack := Vector2.ZERO
var _attack_home := Vector2.ZERO

@onready var art: AnimatedSprite2D = $Presentation/Facing/Visual/Art
@onready var facing_node: Node2D = $Presentation/Facing
@onready var poses: AnimationPlayer = $Poses
@onready var contact: EnemyContactDamage = $Contact
@onready var hit_response: EnemyHitResponse = $HitResponse
@onready var poison_status: EnemyPoisonStatus = $PoisonStatus
@onready var attack_collision: CollisionShape2D = $Presentation/Facing/Attack/Collision
@onready var body: CollisionShape2D = $Body

func _ready() -> void:
	remaining_hits = hits_to_defeat
	_origin = global_position
	_set_facing(initial_direction)
	_player = get_tree().get_first_node_in_group("player") as Elizabeth
	poses.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_attack_home = attack_collision.get_parent().position
	_enter(&"idle")
	_previous_attack = attack_collision.global_position

func _physics_process(delta: float) -> void:
	if dead:
		_step_death(delta)
		return
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Elizabeth
	if is_instance_valid(_player) and _player.dead:
		if not _suspended:
			_suspended = true
			_cancel_attacks()
			_enter(&"idle")
			art.pause()
		velocity = Vector2.ZERO
		return
	if _suspended:
		_suspended = false
		_enter(&"idle")
	if global_position.y > cleanup_y:
		_cancel_attacks()
		queue_free()
		return
	if poison_status.is_paralyzed():
		attack_enabled = false
		velocity.x = 0.0
		if gravity <= 0.0: velocity.y = 0.0
		_move(delta)
		return
	state_elapsed += delta
	poses.advance(delta)
	if state == &"hurt":
		velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
		if state_elapsed >= hurt_duration: _enter(&"idle")
	else:
		_tick_species(delta)
	_move(delta)
	if attack_enabled: _apply_attack()
	_previous_attack = attack_collision.global_position

func _tick_species(_delta: float) -> void:
	pass

func initialize_spawn() -> void:
	_origin = global_position

func _move(delta: float) -> void:
	velocity.y += gravity * delta
	move_and_slide()

func _enter(next: StringName) -> void:
	state = next
	state_elapsed = 0.0
	attack_enabled = false
	poses.stop()
	if next in [&"idle", &"rest", &"prepare", &"hurt", &"defeat"]:
		attack_collision.get_parent().position = _attack_home
	_play(next)
	state_changed.emit(next)

func _play(clip: StringName, duration: float = 0.0) -> void:
	if not art.sprite_frames.has_animation(clip): clip = &"idle"
	if duration <= 0.0 and clip in [&"idle", &"rest"]: duration = idle_cycle_duration
	art.stop()
	art.speed_scale = 1.0
	if duration > 0.0:
		var exposure: float = 0.0
		for i: int in art.sprite_frames.get_frame_count(clip):
			exposure += art.sprite_frames.get_frame_duration(clip, i)
		art.speed_scale = exposure / art.sprite_frames.get_animation_speed(clip) / duration
	art.play(clip)

func _pose(clip: StringName, duration: float) -> void:
	if not poses.has_animation(clip): return
	poses.play(clip, -1.0, poses.get_animation(clip).length / maxf(duration, 0.01))
	poses.advance(0.0)
	_previous_attack = attack_collision.global_position

func _set_facing(direction: int) -> void:
	if direction == 0: return
	facing = 1 if direction > 0 else -1
	facing_node.scale.x = float(facing)

func _target() -> bool:
	if not is_instance_valid(_player) or _player.dead or EncounterLimit.is_protected(_player):
		_tracking = false
		return false
	var distance: float = global_position.distance_to(_player.global_position)
	if distance > (loss_distance if _tracking else detection_distance):
		_tracking = false
		return false
	if not _line_clear(global_position + Vector2(0, -64), _player.global_position + Vector2(0, -64)):
		return false
	_tracking = true
	return true

func _line_clear(from: Vector2, to: Vector2) -> bool:
	var ray := PhysicsRayQueryParameters2D.create(from, to, 1, [get_rid()])
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()

func _floor_ahead(distance: float) -> bool:
	var point := global_position + Vector2(float(facing) * distance, -12)
	var ray := PhysicsRayQueryParameters2D.create(point, point + Vector2(0, 52), 1, [get_rid()])
	return not get_world_2d().direct_space_state.intersect_ray(ray).is_empty()

func _begin_attack() -> void:
	_attack_targets.clear()
	_previous_attack = attack_collision.global_position

func _apply_attack() -> void:
	var destination := attack_collision.global_position
	# Sample the entire editable mouth/claw trajectory, including fast frames.
	var steps := maxi(1, ceili(destination.distance_to(_previous_attack) / 8.0))
	for i: int in range(steps + 1):
		var query := PhysicsShapeQueryParameters2D.new()
		query.shape = attack_collision.shape
		query.transform = attack_collision.global_transform
		query.transform.origin = _previous_attack.lerp(destination, float(i) / float(steps))
		query.collision_mask = 2
		for result: Dictionary in get_world_2d().direct_space_state.intersect_shape(query, 8):
			var player := result.collider as Elizabeth
			if player == null or _attack_targets.has(player.get_instance_id()): continue
			if not _line_clear(global_position + Vector2(0, -32), player.global_position + Vector2(0, -48)): continue
			if player.receive_hit(query.transform.origin): _attack_targets[player.get_instance_id()] = true

func receive_hit(hit_origin: Vector2 = Vector2.INF, damage: int = 1, with_reaction: bool = true) -> bool:
	if dead or _suspended: return false
	remaining_hits = maxi(0, remaining_hits - maxi(1, damage))
	GameAudio.enemy_damaged()
	if with_reaction: hit_response.flash()
	if remaining_hits == 0:
		dead = true
		collision_layer = 0
		contact.active = false
		_cancel_attacks()
		poison_status.clear()
		velocity.x = 0.0
		_enter(&"defeat")
		_play(&"defeat", defeat_duration)
		died.emit()
	elif with_reaction and not _committed() and hit_response.try_stagger():
		_enter(&"hurt")
		_play(&"hurt", hurt_duration)
	return true

func _committed() -> bool:
	return false

func _cancel_attacks() -> void:
	attack_enabled = false
	poses.stop()

func receive_poison(origin: Vector2) -> bool:
	if dead or _suspended: return false
	return poison_status.apply(origin)

func can_deal_contact_damage() -> bool:
	return not dead and not _suspended and not (is_instance_valid(_player) and _player.dead)

func _step_death(delta: float) -> void:
	if global_position.y > cleanup_y:
		queue_free()
		return
	if gravity <= 0.0:
		velocity = Vector2.ZERO
	_move(delta)
	# An airborne corpse finishes its collapse only after reaching the ground.
	if gravity > 0.0 and not is_on_floor():
		if art.frame >= 1: art.pause()
		return
	if not art.is_playing() and _death_elapsed == 0.0: art.play()
	_death_elapsed += delta
	var fade_start := defeat_duration + corpse_duration
	if _death_elapsed > fade_start:
		modulate.a = 1.0 - clampf((_death_elapsed - fade_start) / maxf(fade_duration, 0.01), 0.0, 1.0)
	if _death_elapsed >= fade_start + fade_duration: queue_free()

func occupied_rect() -> Rect2:
	# The full current drawing also reserves space when the corpse is no longer
	# a physics/sword target. A fallen stem or cap cannot be spawned through.
	var texture := art.sprite_frames.get_frame_texture(art.animation, art.frame)
	var image := texture.get_image()
	var used := image.get_used_rect()
	var rectangle := Rect2(Vector2(used.position) + art.offset, Vector2(used.size))
	var transform := art.global_transform
	return transform * rectangle
