class_name EdenHazard
extends Node2D

@export_enum("Apple", "Rot") var kind: int = 0
@export var fall_gravity: float = 900.0
@export var maximum_lifetime: float = 4.0
@export var damage: int = 1
@export var puddle_width: float = 136.0
@export var puddle_duration: float = 3.0
@export var dry_duration: float = 0.5
@export var draw_scale: float = 0.3
@onready var art: AnimatedSprite2D = $Art
var source: Node2D
var player: Elizabeth
var velocity := Vector2.ZERO
var dead: bool = false
var generation: int = 0
var puddle: bool = false
var elapsed: float = 0.0
var hit_targets: Dictionary = {}
var level_bounds := Rect2()
var _shape := CircleShape2D.new()
var _puddle_shape := RectangleShape2D.new()

func configure(owner_node: Node2D, hero: Elizabeth, point: Vector2, impulse: Vector2, ticket: int) -> void:
	source = owner_node
	player = hero
	global_position = point
	velocity = impulse
	generation = ticket

func _ready() -> void:
	if kind == 1: $SwordTarget.active = false
	_shape.radius = 12.0 if kind == 0 else 10.0
	_puddle_shape.size = Vector2(puddle_width, 14)
	art.scale = Vector2.ONE * draw_scale
	art.play(&"apple" if kind == 0 else &"rot")
	level_bounds = Rect2(source.global_position - Vector2(0, 450), Vector2(1280, 1400))

func _physics_process(delta: float) -> void:
	if dead: return
	if not is_instance_valid(source) or not is_instance_valid(player) or player.dead or not source.call("hazards_allowed", generation):
		cancel()
		return
	elapsed += delta
	if puddle:
		if elapsed >= puddle_duration:
			if art.animation != &"dry": art.play(&"dry")
			art.modulate.a = 1.0 - clampf((elapsed - puddle_duration) / maxf(dry_duration, 0.01), 0, 1)
			if elapsed >= puddle_duration + dry_duration: cancel()
			return
		var touch := PhysicsShapeQueryParameters2D.new()
		touch.shape = _puddle_shape
		touch.transform = Transform2D(0, global_position - Vector2(0, 5))
		touch.collision_mask = 2
		for hit: Dictionary in get_world_2d().direct_space_state.intersect_shape(touch, 4):
			var hero := hit.collider as Elizabeth
			if hero != null and not hit_targets.has(hero.get_instance_id()):
				if hero.receive_hit(global_position, damage): hit_targets[hero.get_instance_id()] = true
		return
	if elapsed >= maximum_lifetime or not level_bounds.has_point(global_position):
		cancel()
		return
	velocity.y += fall_gravity * delta
	var motion := velocity * delta
	var steps: int = maxi(1, ceili(motion.length() / 5.0))
	for index: int in steps:
		global_position += motion / steps
		var query := PhysicsShapeQueryParameters2D.new()
		query.shape = _shape
		query.transform = Transform2D(0, global_position)
		query.collision_mask = 3
		var collisions := get_world_2d().direct_space_state.intersect_shape(query, 8)
		if collisions.is_empty(): continue
		for hit: Dictionary in collisions:
			var hero := hit.collider as Elizabeth
			if hero != null:
				hero.receive_hit(global_position, damage)
				cancel()
				return
		if kind == 1:
			var ray := PhysicsRayQueryParameters2D.create(global_position - Vector2(0, 24), global_position + Vector2(0, 24), 1)
			var floor_hit := get_world_2d().direct_space_state.intersect_ray(ray)
			if not floor_hit.is_empty() and floor_hit.normal.y < -0.5:
				source.call_deferred("settle_rot", floor_hit.position, generation)
		else: GameAudio.play_effect(&"acorn_impact", self)
		cancel()
		return
	art.rotation += delta * (1.8 if kind == 0 else 0.8)

func become_puddle(point: Vector2) -> void:
	puddle = true
	_puddle_shape.size = Vector2(puddle_width, 14)
	global_position = point
	velocity = Vector2.ZERO
	elapsed = 0.0
	art.rotation = 0.0
	# Trim transparent padding in a local resource. Scale the visible pool to
	# its damaging footprint, and retain the same canvas while it dries.
	var bounds := Rect2i()
	for clip: StringName in [&"puddle", &"dry"]:
		for index: int in art.sprite_frames.get_frame_count(clip):
			var texture := art.sprite_frames.get_frame_texture(clip, index)
			var used: Rect2i = texture.get_image().get_used_rect()
			bounds = used if bounds.size == Vector2i.ZERO else bounds.merge(used)
	var local_frames := art.sprite_frames.duplicate() as SpriteFrames
	if bounds.size.x > 0 and bounds.size.y > 0:
		for clip: StringName in [&"puddle", &"dry"]:
			for index: int in local_frames.get_frame_count(clip):
				var atlas := AtlasTexture.new()
				atlas.atlas = local_frames.get_frame_texture(clip, index)
				atlas.region = Rect2(bounds)
				local_frames.set_frame(clip, index, atlas, local_frames.get_frame_duration(clip, index))
		art.sprite_frames = local_frames
		art.scale = Vector2(puddle_width / bounds.size.x, 20.0 / bounds.size.y)
		art.position = Vector2(0, -10)
	art.play(&"puddle")

func receive_hit(_origin: Vector2 = Vector2.INF, _damage: int = 1) -> bool:
	if dead or kind != 0: return false
	cancel()
	return true

func cancel() -> void:
	if dead: return
	dead = true
	if has_node("SwordTarget"): $SwordTarget.collision_layer = 0
	hide()
	queue_free()
