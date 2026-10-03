@tool
extends Node2D
## Local XY region, movable in the 2D editor. Never depends on art dimensions.
@export_enum("obstacle", "gap", "tunnel") var kind := "obstacle"
@export var region := Rect2(-18, -22, 36, 22):
	set(value):
		region = value
		queue_redraw()
@export var elevation := 0.0

func world_rect() -> Rect2:
	return Rect2(global_position + region.position, region.size)

func _draw() -> void:
	if not Engine.is_editor_hint(): return
	var color := Color(1, 0.4, 0.3, 0.35) if kind == "obstacle" else Color(0.3, 0.7, 1, 0.3)
	draw_rect(Rect2(region.position - Vector2(0, elevation), region.size), color)
