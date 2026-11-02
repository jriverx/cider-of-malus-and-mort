class_name EncounterLimit
extends Node

## Relative to the initial feet position. Empty leaves library behavior intact.
@export var bounds := Rect2()
@export var target_margin := Vector2.ZERO
## Stable identifier used by a level checkpoint, independent of the drawing.
@export var persistence_id: StringName = &""
@export var reset_method: StringName = &""
@export var reset_arguments: Array = []
var home: Vector2
var _source: Node2D

func _ready() -> void:
	_source = get_parent() as Node2D
	home = _source.global_position
	process_physics_priority = -20

func allows_target(target: Node2D) -> bool:
	if is_protected(target): return false
	if not bounds.has_area(): return true
	return Rect2(home+bounds.position,bounds.size).grow_individual(target_margin.x,target_margin.y,target_margin.x,target_margin.y).has_point(target.global_position)

func allows_point(point: Vector2) -> bool:
	return not bounds.has_area() or Rect2(home + bounds.position, bounds.size).has_point(point)

func _physics_process(_delta: float) -> void:
	if not bounds.has_area() or _source.get("dead") == true or _source.get("arena_exiting") == true: return
	if allows_point(_source.global_position) and not is_protected(_source): return
	_source.global_position = home
	if _source is CharacterBody2D: (_source as CharacterBody2D).velocity = Vector2.ZERO
	if reset_method != &"": _source.callv(reset_method, reset_arguments)

static func is_protected(target: Node2D) -> bool:
	return is_instance_valid(target) and is_point_protected(target,target.global_position)

static func is_point_protected(context: Node, point: Vector2) -> bool:
	if not is_instance_valid(context) or not context.is_inside_tree(): return false
	for zone: Node in context.get_tree().get_nodes_in_group("peace_zones"):
		if zone.has_method("contains_point") and zone.call("contains_point",point): return true
	return false

static func is_path_protected(context: Node, from: Vector2, to: Vector2) -> bool:
	if not is_instance_valid(context) or not context.is_inside_tree(): return false
	for zone: Node in context.get_tree().get_nodes_in_group("peace_zones"):
		if zone.has_method("intersects_path") and zone.call("intersects_path",from,to): return true
	return false
