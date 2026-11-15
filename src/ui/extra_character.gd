class_name ExtraCharacter
extends Resource

@export var character_id: StringName
@export var title: String
@export_file("*.png") var thumbnail_path: String
@export_file("*.png") var texture_path: String
@export var region := Rect2i()
@export var canvas_size := Vector2i(512, 512)
