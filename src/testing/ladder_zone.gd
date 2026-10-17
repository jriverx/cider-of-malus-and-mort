@tool
class_name LadderZone
extends Area2D
## La forma y las guías son nodos editables; no genera escenarios.

func climbing_limits(body_height: float) -> Vector2:
	var collision: CollisionShape2D = $Collision
	var rectangle: Rect2 = collision.shape.get_rect()
	var top: float = collision.global_position.y + rectangle.position.y * global_scale.y
	var bottom: float = collision.global_position.y + rectangle.end.y * global_scale.y
	return Vector2(minf(top + body_height, bottom), bottom)
