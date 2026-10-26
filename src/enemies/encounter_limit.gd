class_name EncounterLimit
extends Node

## Relative to the initial feet position. Empty leaves library behavior intact.
@export var bounds := Rect2()
@export var reset_method: StringName = &""
@export var reset_arguments: Array = []
var home: Vector2
var _source: Node2D

func _ready() -> void:
	_source = get_parent() as Node2D
	home = _source.global_position
	process_physics_priority = -20

func allows_target(target: Node2D) -> bool:
	return allows_point(target.global_position)

func allows_point(point: Vector2) -> bool:
	return not bounds.has_area() or Rect2(home + bounds.position, bounds.size).has_point(point)

func _physics_process(_delta: float) -> void:
	if not bounds.has_area() or _source.get("dead") == true or _source.get("arena_exiting") == true: return
	if allows_target(_source): return
	_source.global_position = home
	if _source is CharacterBody2D: (_source as CharacterBody2D).velocity = Vector2.ZERO
	if reset_method != &"": _source.callv(reset_method, reset_arguments)
