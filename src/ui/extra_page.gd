class_name ExtraPage
extends Resource
## Pixel dimensions and ordered, pre-rendered blocks. Paths keep images lazy.
@export var pixel_size := Vector2i(3072, 2048)
@export_file("*.png", "*.jpeg") var tiles: Array[String] = []
@export var tile_heights: Array[int] = []
