@tool
class_name ElizabethGroundPound
extends Node2D

signal impacted(point: Vector2)
signal cooldown_changed(remaining: float, duration: float)

@export var animation_frames: SpriteFrames
## Read at impact, so every present or future sword upgrade carries over.
var damage: int:
	get:
		var wielder := get_parent() as Elizabeth
		return wielder.sword_damage + 1 if is_instance_valid(wielder) else 2
@export_range(0, 30, 0.1) var cooldown: float = 0.0
@export_range(0.05, 1, 0.01) var preparation_duration: float = 0.25
@export_range(200, 2400, 10) var descent_speed: float = 1100.0
@export_range(0.05, 1, 0.01) var impact_duration: float = 0.25
@export_range(0.05, 2, 0.01) var recovery_duration: float = 0.35
@export_range(1, 10, 0.1) var maximum_descent_time: float = 4.0
@export var impact_offset := Vector2(16,0)
@onready var hero: Elizabeth = get_parent() as Elizabeth
@onready var area: Area2D = $ImpactArea
@onready var collision: CollisionShape2D = $ImpactArea/Collision
@onready var effect: AnimatedSprite2D = $Effect
var phase: StringName = &""
var remaining: float = 0.0
var _elapsed: float = 0.0

func with_animations(base: SpriteFrames) -> SpriteFrames:
	if base == null or animation_frames == null: return base
	var combined := base.duplicate() as SpriteFrames
	for clip: StringName in animation_frames.get_animation_names():
		if combined.has_animation(clip): combined.remove_animation(clip)
		combined.add_animation(clip)
		combined.set_animation_loop(clip, animation_frames.get_animation_loop(clip))
		combined.set_animation_speed(clip, animation_frames.get_animation_speed(clip))
		for index: int in animation_frames.get_frame_count(clip):
			combined.add_frame(clip, animation_frames.get_frame_texture(clip,index), animation_frames.get_frame_duration(clip,index))
	return combined

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or hero == null: return
	if remaining > 0 and hero.controls_enabled and not hero.dead:
		remaining = maxf(0, remaining-delta)
		cooldown_changed.emit(remaining, cooldown)

func is_active() -> bool:
	return phase != &""

func start() -> bool:
	if not hero.can_ground_pound or not hero.can_attack or not hero.controls_enabled or hero.is_in_dialogue() or hero.dead or hero.is_stunned() or hero.is_swimming(): return false
	if is_active() or remaining > 0 or hero.is_on_floor() or hero.active_ladder != null or hero._is_hurt() or hero._is_attacking() or hero.action == &"dash": return false
	if hero.crouched and not hero._can_stand(): return false
	if not hero.art.sprite_frames.has_animation(&"pound_prepare"): return false
	hero.crouched = false
	hero._refresh_geometry()
	hero._jump_buffer = 0
	hero._coyote_left = 0
	hero._damage_window = false
	hero.velocity = Vector2.ZERO
	remaining = cooldown
	cooldown_changed.emit(remaining, cooldown)
	_enter(&"pound_prepare", preparation_duration)
	return true

func step(delta: float) -> void:
	_elapsed += delta
	hero._jump_buffer = 0
	hero.velocity.x = 0
	match phase:
		&"pound_prepare":
			hero.velocity.y = 0
			hero._move(delta)
			if _elapsed >= preparation_duration:
				_enter(&"pound_fall")
		&"pound_fall":
			hero.velocity.y = descent_speed
			hero._move(delta)
			if hero.is_on_floor():
				hero.velocity = Vector2.ZERO
				_land()
			elif _elapsed >= maximum_descent_time:
				cancel()
				hero._choose_locomotion()
		&"pound_impact", &"pound_recover":
			hero._apply_gravity(delta)
			hero._move(delta)
			if not hero.is_on_floor():
				cancel()
				hero._choose_locomotion()
			elif phase == &"pound_impact" and _elapsed >= impact_duration:
				_enter(&"pound_recover", recovery_duration)
			elif phase == &"pound_recover" and _elapsed >= recovery_duration:
				cancel()
				hero._choose_locomotion()

func _enter(next: StringName, duration: float = 0) -> void:
	phase = next
	_elapsed = 0
	hero._play_action(next, duration)

func _land() -> void:
	remaining = cooldown
	cooldown_changed.emit(remaining, cooldown)
	_enter(&"pound_impact", impact_duration)
	var point := hero.global_position+Vector2(impact_offset.x*hero.facing,impact_offset.y)
	area.position = Vector2(impact_offset.x*hero.facing,-56+impact_offset.y)
	effect.global_position = point
	effect.show()
	effect.play(&"impact")
	_apply_damage()
	# Ground surfaces opt in; ordinary terrain is never changed.
	for index: int in hero.get_slide_collision_count():
		var contact: KinematicCollision2D = hero.get_slide_collision(index)
		if contact.get_normal().y > -0.55: continue
		var terrain: Object = contact.get_collider()
		if is_instance_valid(terrain) and terrain.has_method("receive_ground_pound"):
			terrain.call("receive_ground_pound",hero.global_position,damage)
			break
	impacted.emit(point)

func _apply_damage() -> void:
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = collision.shape
	query.transform = collision.global_transform
	query.collision_mask = area.collision_mask
	query.collide_with_areas = true
	query.exclude = [hero.get_rid()]
	var receivers: Dictionary = {}
	var hits: Array[Dictionary] = hero.get_world_2d().direct_space_state.intersect_shape(query,128)
	hits.sort_custom(func(a: Dictionary, b: Dictionary):
		return hero._hit_priority(a.collider) > hero._hit_priority(b.collider))
	for result: Dictionary in hits:
		var target := result.collider as Node2D
		if target == null or not target.has_method("receive_hit"): continue
		var receiver: Node2D = target.call("get_hit_receiver") if target.has_method("get_hit_receiver") else target
		if not is_instance_valid(receiver) or receiver == hero or receivers.has(receiver.get_instance_id()): continue
		# Walls and closed doors stop the area attack.
		var aim := target.global_position
		if target is CollisionObject2D:
			var shape_owner: Object = target.shape_owner_get_owner(target.shape_find_owner(result.shape))
			if shape_owner is CollisionShape2D:
				aim = shape_owner.global_transform * shape_owner.shape.get_rect().get_center()
		var ray := PhysicsRayQueryParameters2D.create(area.global_position,aim,1,[hero.get_rid()])
		if not hero.get_world_2d().direct_space_state.intersect_ray(ray).is_empty(): continue
		receivers[receiver.get_instance_id()] = true
		if target.call("receive_hit",hero.global_position,damage):
			hero.attack_hit.emit(receiver)

func cancel(reset: bool = false) -> void:
	if is_active():
		phase = &""
		hero._finish_action()
	_elapsed = 0
	if reset:
		remaining = 0
		effect.stop()
		effect.hide()
		cooldown_changed.emit(remaining,cooldown)
