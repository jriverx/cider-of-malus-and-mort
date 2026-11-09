@tool
extends Node2D

## Decorative foliage only: no physics bodies, hit receivers or damage areas.
@export_enum("Tierna", "Violenta") var species: int = 0:
	set(value):
		species = clampi(value, 0, 1)
		_refresh_foliage()
@export_enum("Rosa viejo", "Granate", "Terracota") var tone: int = 0:
	set(value):
		tone = clampi(value, 0, 2)
		_refresh_foliage()
@export var foliage_frames: SpriteFrames:
	set(value):
		foliage_frames = value
		_refresh_foliage()

func _ready() -> void:
	_refresh_foliage()

func _refresh_foliage() -> void:
	var leaves := get_node_or_null("Pivot/Leaves") as Sprite2D
	if leaves == null or foliage_frames == null:
		return
	var variant := StringName(["gentle", "violent"][species] + "_" + ["rose", "wine", "terra"][tone])
	if foliage_frames.has_animation(variant) and foliage_frames.get_frame_count(variant) > 0:
		leaves.texture = foliage_frames.get_frame_texture(variant, 0)
