@tool
class_name ExteriorBackdropZone
extends Node2D
## A landscape belongs to a room, never to the moving world geometry.
@export var bounds := Rect2(0, -512, 1280, 1536)
@export var priority: int = 0
@export var landscape: Texture2D
@export var sky: Texture2D
@export var tint := Color.WHITE
@export var crop := Rect2()

func contains(point: Vector2) -> bool:
	return is_visible_in_tree() and bounds.has_point(to_local(point))

func framed_texture() -> Texture2D:
	if landscape == null or not crop.has_area(): return landscape
	var atlas := AtlasTexture.new()
	atlas.atlas = landscape
	atlas.region = crop
	return atlas
