class_name ExtraPage
extends Resource
## Pixel dimensions and ordered, pre-rendered blocks. Paths keep images lazy.
@export var pixel_size := Vector2i(3072, 2048)
@export var title: String
@export_file("*.png", "*.jpeg", "*.jpg") var tiles: Array[String] = []
@export var tile_heights: Array[int] = []
## Empty rectangles preserve the original vertical-strip documents.
@export var tile_rects: Array[Rect2i] = []
@export_file("*.png", "*.jpeg", "*.jpg") var overview_path: String
