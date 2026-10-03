@tool
extends Node2D
## Ground shadow. The player controller projects it onto the supporting surface.
func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 15.0, Color(0.025, 0.07, 0.08, 0.48))
