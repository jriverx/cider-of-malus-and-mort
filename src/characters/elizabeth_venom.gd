@tool
class_name ElizabethVenom
extends Node2D

signal released
@export var animation_frames: SpriteFrames
@export_range(32,600,1) var reach: float = 240.0
@export_range(1,30,0.1) var cooldown: float = 6.0
@export_range(0.1,1,0.01) var cast_duration: float = 0.25
@export var hand_offset := Vector2(38,-106)
@export var airborne_hand_offset := Vector2(54,-116)
@onready var hero: Elizabeth = get_parent() as Elizabeth
@onready var effect: AnimatedSprite2D = $Effect
var active: bool = false
var remaining: float = 0
var _elapsed: float = 0
var _released: bool = false

func with_animations(base: SpriteFrames) -> SpriteFrames:
	if base == null or animation_frames == null: return base
	var combined := base.duplicate() as SpriteFrames
	for clip: StringName in animation_frames.get_animation_names():
		if combined.has_animation(clip): combined.remove_animation(clip)
		combined.add_animation(clip)
		combined.set_animation_loop(clip,false)
		combined.set_animation_speed(clip,animation_frames.get_animation_speed(clip))
		# A stolen sword must not reappear in the armed casting drawings. Keep
		# the unarmed body's idle/fall poses, retaining the four cast exposures
		# and the same burst timing. Armed casts keep their existing drawings.
		var unarmed_pose: StringName = &"fall" if clip == &"venom_air" else &"idle"
		var use_unarmed_pose: bool = not base.has_animation(&"attack") and base.has_animation(unarmed_pose)
		for index: int in animation_frames.get_frame_count(clip):
			var texture: Texture2D = base.get_frame_texture(unarmed_pose, mini(index, base.get_frame_count(unarmed_pose) - 1)) if use_unarmed_pose else animation_frames.get_frame_texture(clip,index)
			combined.add_frame(clip,texture,animation_frames.get_frame_duration(clip,index))
	return combined

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint(): return
	if hero.controls_enabled and not hero.dead: remaining = maxf(0,remaining-delta)

func start() -> bool:
	# Venom is a learned power, independent of carrying the sword.
	if not hero.can_poison or not hero.controls_enabled or hero.is_in_dialogue() or hero.dead or hero.is_stunned() or hero.is_swimming(): return false
	if remaining > 0 or active or hero.ground_pound.is_active() or hero.active_ladder != null or hero.action not in [&"",&"jump_start"]: return false
	if EncounterLimit.is_protected(hero) or (hero.crouched and not hero._can_stand()): return false
	if not hero.art.sprite_frames.has_animation(&"venom"): return false
	hero.crouched = false
	hero._refresh_geometry()
	hero._jump_buffer = 0
	hero._damage_window = false
	hero.velocity.x = 0
	active = true
	remaining = cooldown
	_elapsed = 0
	_released = false
	hero._play_action(&"venom" if hero.is_on_floor() else &"venom_air",cast_duration)
	return true

func step(delta: float) -> void:
	_elapsed += delta
	hero._jump_buffer = 0
	hero.velocity.x = 0
	hero._apply_gravity(delta)
	hero._move(delta)
	var clip: StringName = &"venom" if hero.is_on_floor() else &"venom_air"
	if hero.action != clip:
		hero._play_action(clip,cast_duration)
		var pose: float = minf(_elapsed/cast_duration,0.999)*hero.art.sprite_frames.get_frame_count(clip)
		hero.art.set_frame_and_progress(int(pose),fposmod(pose,1))
	var before: float = 0
	var exposure: float = 0
	for index: int in hero.art.sprite_frames.get_frame_count(clip):
		var weight: float = hero.art.sprite_frames.get_frame_duration(clip,index)
		exposure += weight
		if index < 2: before += weight
	if not _released and _elapsed+0.00001 >= cast_duration*before/maxf(exposure,0.001):
		_released = true
		_release()
	if _elapsed >= cast_duration:
		cancel()
		hero._choose_locomotion()

func _release() -> void:
	if hero.dead or not hero.controls_enabled: return
	var hand: Vector2 = hand_offset if hero.is_on_floor() else airborne_hand_offset
	var origin := hero.global_position+Vector2(hand.x*hero.facing,hand.y)
	var world: PhysicsDirectSpaceState2D = hero.get_world_2d().direct_space_state
	var ray := PhysicsRayQueryParameters2D.create(origin,origin+Vector2(hero.facing*reach,0),1,[hero.get_rid()])
	var wall: Dictionary = world.intersect_ray(ray)
	var distance: float = reach if wall.is_empty() else maxf(0,origin.distance_to(wall.position)-2)
	effect.global_position = origin
	effect.scale = Vector2(hero.facing*maxf(distance,1)/416.0,0.45)
	effect.show()
	effect.stop()
	effect.play(&"burst")
	if distance <= 2:
		released.emit()
		return
	var cone := ConvexPolygonShape2D.new()
	cone.points = PackedVector2Array([Vector2(0,-12),Vector2(distance,-40),Vector2(distance,40),Vector2(0,12)])
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = cone
	query.transform = Transform2D(0,origin).scaled_local(Vector2(hero.facing,1))
	query.collision_mask = 8
	query.collide_with_areas = true
	var candidates: Array[Dictionary] = world.intersect_shape(query,64)
	candidates.sort_custom(func(a: Dictionary,b: Dictionary): return _front_distance(a,origin)<_front_distance(b,origin))
	for result: Dictionary in candidates:
		var target := result.collider as Node2D
		if target == null or not target.has_method("receive_poison") or target.get("dead") == true: continue
		var aim: Vector2 = target.global_position
		if target is CollisionObject2D:
			var owner_node: Object = target.shape_owner_get_owner(target.shape_find_owner(result.shape))
			if owner_node is CollisionShape2D: aim = owner_node.global_transform*owner_node.shape.get_rect().get_center()
		var sight := PhysicsRayQueryParameters2D.create(origin,aim,1,[hero.get_rid()])
		if not world.intersect_ray(sight).is_empty(): continue
		target.call("receive_poison",origin)
		break
	released.emit()

func _front_distance(hit: Dictionary, origin: Vector2) -> float:
	var target := hit.collider as CollisionObject2D
	if target == null: return INF
	var shape_node: Object = target.shape_owner_get_owner(target.shape_find_owner(hit.shape))
	if not shape_node is CollisionShape2D: return absf(target.global_position.x-origin.x)
	var rectangle: Rect2 = shape_node.shape.get_rect()
	var nearest: float = INF
	for corner: Vector2 in [rectangle.position,rectangle.end,Vector2(rectangle.position.x,rectangle.end.y),Vector2(rectangle.end.x,rectangle.position.y)]:
		nearest = minf(nearest,((shape_node.global_transform*corner).x-origin.x)*hero.facing)
	return maxf(0,nearest)

func cancel(reset: bool = false) -> void:
	if active:
		active = false
		hero._finish_action()
	if reset:
		remaining = 0
		effect.stop()
		effect.hide()
