@tool
class_name PeaceZone
extends Node2D

@export var bounds := Rect2(-192,-192,384,240)

func contains_point(point: Vector2) -> bool:
	return Rect2(global_position+bounds.position,bounds.size).has_point(point)

func intersects_path(from: Vector2, to: Vector2) -> bool:
	var rectangle := Rect2(global_position+bounds.position,bounds.size)
	if rectangle.has_point(from) or rectangle.has_point(to): return true
	var corners := PackedVector2Array([rectangle.position,Vector2(rectangle.end.x,rectangle.position.y),rectangle.end,Vector2(rectangle.position.x,rectangle.end.y)])
	for index: int in 4:
		if Geometry2D.segment_intersects_segment(from,to,corners[index],corners[(index+1)%4]) != null: return true
	return false
