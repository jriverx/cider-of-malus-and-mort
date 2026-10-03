@tool
extends Node2D
const ART = preload("res://src/presentation/art_library.gd")
## Geometry is in ground XY; artwork is projected by subtracting elevation.
@export var region := Rect2(0, 0, 480, 480):
	set(value):
		region = value
		queue_redraw()
@export var elevation := 0.0:
	set(value):
		elevation = value
		z_index = int(elevation/32.0)*4
		queue_redraw()
@export var ramp_end := -1.0
@export var indoors := false
var floors: Array[Texture2D] = []
var wall_texture: Texture2D

func _ready() -> void:
	for i in range(1, 9):
		floors.append(load("res://assets/vendor/dungeon_tileset_ii/floor_%d.png" % i))
	wall_texture = load("res://assets/vendor/dungeon_tileset_ii/wall_mid.png")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = int(elevation / 32.0) * 4
	queue_redraw()

func contains(point: Vector2) -> bool:
	return region.has_point(to_local(point))

func world_region() -> Rect2:
	return Rect2(global_position + region.position, region.size)

func height_at(point: Vector2) -> float:
	return _local_height_at(to_local(point))

func _local_height_at(point: Vector2) -> float:
	if ramp_end >= 0:
		return lerpf(elevation, ramp_end, clampf((point.y - region.position.y) / region.size.y, 0, 1))
	return elevation

func _draw() -> void:
	if floors.is_empty():
		return
	# An exposed terrace has an actual face, lit at its upper rim.
	if elevation > 0 and ramp_end < 0:
		for x in range(int(region.position.x),int(region.end.x),48):
			var lower := 0.0
			var world = get_parent().get_parent()
			if world.has_method("get_surface_height"):
				lower = maxf(0,world.get_surface_height(to_global(Vector2(x+24,region.end.y+1))))
			var cliff := maxf(0,elevation-lower)
			if cliff > 0:
				var face := Rect2(x,region.end.y-elevation,48,cliff)
				if ART.tile_rect(self,"terrain/cliff_front",face): continue
				draw_rect(face, Color("33272c"))
				draw_rect(Rect2(face.position+Vector2(2,4),Vector2(43,maxf(1,cliff-8))),Color("46332f"))
	for y in range(int(region.position.y), int(region.end.y), 48):
		for x in range(int(region.position.x), int(region.end.x), 48):
			var h := _local_height_at(Vector2(x, y + 24))
			var index := absi(x * 7 + y * 11) / 48 % floors.size()
			var tint := Color("e6c9a4") if indoors else Color("d0b891")
			if elevation >= 90:
				tint = Color("c6c8a0")
			draw_texture_rect(floors[index], Rect2(x, y - h, minf(48, region.end.x - x), minf(48, region.end.y - y)), false, tint)
	if ramp_end >= 0:
		for y in range(int(region.position.y), int(region.end.y), 24):
			var h := _local_height_at(Vector2(region.position.x, y))
			draw_rect(Rect2(region.position.x + 7, y - h, region.size.x - 14, 5), Color("c2a274"))
		return
	var top := region.position - Vector2(0, elevation)
	draw_line(top, top + Vector2(region.size.x, 0), Color("5f5840"), 3)
	draw_line(top + Vector2(0, region.size.y), top + region.size, Color("b39d71"), 3)
	# Frame the north wall of each chamber where no adjacent floor exists.
	if get_parent().get_parent().has_method("surface_at"):
		var world = get_parent().get_parent()
		for x in range(int(region.position.x),int(region.end.x),48):
			var sample := Vector2(x+24,region.position.y-2)
			var neighbor = world.surface_at(to_global(sample))
			if world.has_method("is_chasm") and world.is_chasm(to_global(sample)):
				continue
			if neighbor == null:
				if ART.tile_rect(self,"terrain/wall",Rect2(x,top.y-48,48,48)): continue
				draw_texture_rect(wall_texture,Rect2(x,top.y-48,48,48),false,Color("b69d86"))
