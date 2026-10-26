@tool
class_name LadderZone
extends Area2D
## Zona de escalada con límites definidos por su colisión editable.

@export_node_path("StaticBody2D") var top_platform_path: NodePath = ^"TopPlatform"
@export var requires_jump_exit: bool = false

@onready var _top_platform: StaticBody2D = get_node_or_null(top_platform_path) as StaticBody2D
var _passing: Array[PhysicsBody2D] = []


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint() or _top_platform == null:
		return
	for body: Node2D in get_overlapping_bodies():
		if body is Elizabeth and body.active_ladder == self and not _passing.has(body):
			begin_climb(body)
	for body: PhysicsBody2D in _passing.duplicate():
		if not is_instance_valid(body):
			_passing.erase(body)
		elif body.get("active_ladder") != self:
			end_climb(body)


func begin_climb(body: PhysicsBody2D) -> void:
	if is_instance_valid(_top_platform) and not _passing.has(body):
		body.add_collision_exception_with(_top_platform)
		_passing.append(body)


func end_climb(body: PhysicsBody2D) -> void:
	if not _passing.has(body):
		return
	if is_instance_valid(body) and is_instance_valid(_top_platform):
		body.remove_collision_exception_with(_top_platform)
	_passing.erase(body)


func _exit_tree() -> void:
	if not is_instance_valid(_top_platform):
		return
	for body: PhysicsBody2D in _passing:
		if is_instance_valid(body):
			body.remove_collision_exception_with(_top_platform)


func climbing_limits(body_height: float) -> Vector2:
	var collision: CollisionShape2D = $Collision
	var rectangle: Rect2 = collision.shape.get_rect()
	var top: float = collision.global_position.y + rectangle.position.y * global_scale.y
	var bottom: float = collision.global_position.y + rectangle.end.y * global_scale.y
	return Vector2(minf(top + body_height, bottom), bottom)
