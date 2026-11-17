class_name EdenRotStream
extends Node2D

@export var damage: int = 2
@export var radius: float = 18.0
@export var sweep_distance: float = 240.0
@export var frames: SpriteFrames
@onready var flow: Line2D = $Flow
var source: EdenFinalArena
var caster: EdenDarkLord
var generation: int = 0
var destination := Vector2.ZERO
var duration: float = 0.75
var elapsed: float = 0.0
var dead: bool = false
var hit_targets: Dictionary = {}
var _settled: bool = false
var _shape := CircleShape2D.new()
var _sweep_from := Vector2.ZERO
var _sweep_to := Vector2.ZERO

func _ready() -> void:
	_shape.radius = radius
	var reach: float = (destination.x - caster.global_position.x) * caster.facing
	var near: float = clampf(reach - sweep_distance * 0.5, caster.stream_reach.x, caster.stream_reach.y)
	var far: float = clampf(reach + sweep_distance * 0.5, caster.stream_reach.x, caster.stream_reach.y)
	_sweep_from = Vector2(clampf(caster.global_position.x + caster.facing * near, source.global_position.x + 60, source.global_position.x + 1220), destination.y)
	_sweep_to = Vector2(clampf(caster.global_position.x + caster.facing * far, source.global_position.x + 60, source.global_position.x + 1220), destination.y)
	destination = _sweep_from
	_update_drawing()

func _physics_process(delta: float) -> void:
	if dead: return
	if not is_instance_valid(source) or not is_instance_valid(caster) or caster.dead or caster.suspended or caster._stun_remaining > 0 or not source.hazards_allowed(generation):
		cancel()
		return
	elapsed += delta
	destination = _sweep_from.lerp(_sweep_to, clampf(elapsed / duration, 0.0, 1.0))
	if elapsed >= duration:
		_settle()
		cancel()
		return
	_update_drawing()
	# Test the same curve that is drawn. The ground is checked after the stream,
	# so simultaneous stream/puddle contacts prioritize the direct hit.
	for index: int in flow.points.size() - 1:
		var from: Vector2 = to_global(flow.points[index])
		var to: Vector2 = to_global(flow.points[index + 1])
		var steps: int = maxi(1, ceili(from.distance_to(to) / 6.0))
		for step: int in steps + 1:
			var point: Vector2 = from.lerp(to, float(step) / steps)
			var query := PhysicsShapeQueryParameters2D.new()
			query.shape = _shape
			query.transform = Transform2D(0, point)
			query.collision_mask = 2
			for result: Dictionary in get_world_2d().direct_space_state.intersect_shape(query, 4):
				var hero := result.collider as Elizabeth
				if hero == null or hero.dead or hit_targets.has(hero.get_instance_id()): continue
				var ray := PhysicsRayQueryParameters2D.create(point, hero.body.global_position, 1)
				if not get_world_2d().direct_space_state.intersect_ray(ray).is_empty(): continue
				if hero.receive_hit(point, damage): hit_targets[hero.get_instance_id()] = true

func _update_drawing() -> void:
	if not is_instance_valid(caster): return
	var start: Vector2 = to_local(caster.mouth.global_position)
	var end: Vector2 = to_local(destination)
	var control: Vector2 = start + Vector2(caster.facing * 100, 55)
	var points := PackedVector2Array()
	for index: int in 17:
		var t: float = float(index) / 16
		points.append(start.lerp(control, t).lerp(control.lerp(end, t), t))
	flow.points = points
	if frames != null:
		var count: int = frames.get_frame_count(&"flow")
		flow.texture = frames.get_frame_texture(&"flow", int(elapsed * 16) % count)

func _settle() -> void:
	if _settled or not is_instance_valid(source): return
	_settled = true
	# The pool covers the whole strip swept by this stream, rather than only
	# the last few drops at its final tip.
	source.call_deferred("settle_rot", (_sweep_from + _sweep_to) * 0.5, generation, hit_targets)

func cancel() -> void:
	if dead: return
	dead = true
	hide()
	queue_free()
