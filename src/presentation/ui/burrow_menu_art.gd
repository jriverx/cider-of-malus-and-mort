extends Control
const ART = preload("res://src/presentation/art_library.gd")
## A living cave illustration, kept independent from menu text and navigation.

const DECOR := preload("res://src/presentation/environment/burrow_decor.gd")
const ACTOR := preload("res://src/presentation/characters/burrow_actor_visual.gd")
var time: float = 0.0
var illustration: Node2D
var floor_texture: Texture2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	floor_texture = load("res://assets/vendor/dungeon_tileset_ii/floor_2.png")
	illustration = $Node2D1
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	if illustration:
		illustration.position = Vector2(size.x * 0.53, size.y * 0.5 - 360)
	queue_redraw()


func _process(delta: float) -> void:
	illustration.visible = ART.sample("ui/menu_background").is_empty()
	time += delta
	queue_redraw()


func _draw() -> void:
	if ART.draw_rect(self,"ui/menu_background",Rect2(Vector2.ZERO,size)): return
	draw_rect(Rect2(Vector2.ZERO, size), Color("171a23"))
	var anchor := Vector2(size.x * 0.53, size.y * 0.5 - 360)
	draw_set_transform(anchor)
	# Uneven cave silhouette; warm stone frames the little illuminated home.
	for i in range(10):
		var x := float(i * 60 - 20)
		var top := float([150, 112, 91, 70, 59, 85, 97, 125, 182, 245][i])
		draw_rect(Rect2(x, top, 62, 720 - top), Color("29262b"))
		draw_rect(Rect2(x + 12, top + 24, 50, 700 - top), Color("312d2e"))
	# Staggered platforms and their fronts give the entrance scene depth.
	for row in range(7):
		var y := float(330 + row * 48)
		var left := float([80, 32, 8, -16, -40, -64, -88][row])
		for col in range(12):
			var x := left + col * 48
			var cell := Rect2(x, y, 48, 48)
			draw_rect(cell, Color("51463c"))
			if floor_texture:
				draw_texture_rect(floor_texture, cell, false, Color("b59b7b"))
	# Root canopy with pixel steps and highlights, echoing the illustration's door.
	for i in range(9):
		var x := float(i * 68 - 6)
		var y := float([143, 110, 87, 62, 49, 80, 108, 151, 202][i])
		draw_rect(Rect2(x, y, 78, 28), Color("3c2b2e"))
		draw_rect(Rect2(x + 6, y + 5, 65, 6), Color("695042"))
		draw_rect(Rect2(x + 11, y + 5, 30, 3), Color("8c6f4e"))
	# Border foliage, with a few fireflies instead of instructions in the scenery.
	for i in range(16):
		var x := float((i * 79) % 575 - 45)
		var y := float(630 + (i * 31) % 77)
		draw_rect(Rect2(x, y, 37, 11), Color("263d36"))
		draw_rect(Rect2(x + 7, y - 7, 23, 17), Color("3d5340"))
		draw_rect(Rect2(x + 10, y - 7, 14, 3), Color("62724a"))
	for i in range(12):
		var at := Vector2(40 + (i * 113) % 440, 210 + (i * 87) % 390)
		at.y += roundf(sin(time * 0.6 + i) * 8)
		var alpha := maxf(0.0, sin(time * 0.7 + i * 1.3)) * 0.55
		draw_rect(Rect2(at, Vector2(3, 3)), Color(0.93, 0.7, 0.4, alpha))
	draw_set_transform(Vector2.ZERO)
	# A restrained tint underneath text preserves readability at any aspect ratio.
	draw_rect(Rect2(0, 0, size.x * 0.48, size.y), Color("171a23"))
	for i in range(12):
		draw_rect(Rect2(size.x * 0.48 + i * 8, 0, 8, size.y), Color(0.09, 0.10, 0.14, 1.0 - float(i) / 12.0))
