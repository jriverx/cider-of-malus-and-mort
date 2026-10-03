@tool
extends Node2D
const ART = preload("res://src/presentation/art_library.gd")
@export var art_id := ""
var open_clock := 0.0
var was_opened := false
## Pure decoration: no collision, interaction or quest logic is attached to art.
## All positions are pixel-aligned at 3x. House 240x180; royal door 192x162.

@export_enum("torch", "carrots", "roots", "house", "door", "rock", "mushrooms", "table", "bed", "shelf", "rug", "flowers") var kind: String = "torch":
	set(value):
		kind = value
		queue_redraw()
@export var opened: bool = false
@export var variation: int = 0
var time: float = 0.0
var door_open_amount: float = 0.0
var _crate: Texture2D
var _flask: Texture2D

const INK := Color("251e29")
const SHADOW := Color("352b35")
const WOOD_DARK := Color("553737")
const WOOD := Color("875644")
const WOOD_LIGHT := Color("b78053")
const GOLD := Color("e9b66f")
const LEAF_DARK := Color("344d3e")
const LEAF := Color("627f4d")
const LEAF_LIGHT := Color("8e9d62")
const STONE := Color("736563")
const STONE_LIGHT := Color("aa9280")


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_crate = load("res://assets/vendor/dungeon_tileset_ii/crate.png")
	_flask = load("res://assets/vendor/dungeon_tileset_ii/flask_green.png")


func _process(delta: float) -> void:
	open_clock = open_clock+delta if opened == was_opened else 0.0
	was_opened = opened
	time += delta
	door_open_amount = move_toward(door_open_amount, 1.0 if opened else 0.0, delta * 5.0)
	if kind in ["torch", "flowers", "carrots", "house", "door", "mushrooms"]:
		queue_redraw()


func _p(x: float, y: float, w: float, h: float, color: Color) -> void:
	draw_rect(Rect2(x, y, w, h), color)


func _draw() -> void:
	var id := art_id if not art_id.is_empty() else "props/"+("royal_door" if kind == "door" else kind)
	if kind == "torch" and not ART.sample(id).is_empty():
		for radius in [30,48,66]: draw_circle(Vector2(0,-72),radius,Color(1,0.65,0.3,0.04))
	if ART.draw(self,id,"open" if opened else "closed",Vector2.DOWN,open_clock if opened else time): return
	draw_set_transform(Vector2.ZERO, 0, Vector2(3, 3))
	match kind:
		"house": _house()
		"door": _door()
		"torch": _torch()
		"carrots": _carrots()
		"flowers": _flowers()
		"roots": _roots()
		"rock": _rock()
		"mushrooms": _mushrooms()
		"table": _table()
		"bed": _bed()
		"shelf": _shelf()
		"rug": _rug()
	draw_set_transform(Vector2.ZERO)


func _house() -> void:
	# Root-grown cottage with a moss roof and a warm recessed front door.
	_p(-39, -3, 78, 5, Color(0.06, 0.04, 0.06, 0.35))
	_p(-35, -40, 70, 38, INK)
	_p(-33, -40, 66, 35, WOOD_DARK)
	for row in range(6):
		var y := -39 + row * 6
		_p(-32, y, 64, 5, WOOD)
		_p(-32, y, 64, 1, WOOD_LIGHT.darkened(0.14))
		for x in [-26, -3, 22]:
			_p(x + (3 if row % 2 == 0 else 0), y + 1, 1, 4, WOOD_DARK)
	_p(-37, -43, 74, 8, INK)
	_p(-40, -47, 80, 6, WOOD_DARK)
	_p(-36, -53, 72, 9, LEAF_DARK)
	_p(-29, -58, 57, 11, LEAF_DARK)
	_p(-20, -60, 40, 12, LEAF_DARK)
	for i in range(20):
		var x := -35 + (i * 17) % 66
		var y := -52 + (i * 7) % 9
		_p(x, y, 5, 2, LEAF if i % 3 != 0 else LEAF_LIGHT)
	_p(-28, -57, 7, 5, WOOD)
	_p(-27, -59, 6, 2, WOOD_LIGHT)
	# Thick roots serve as the cottage's posts.
	for side in [-1, 1]:
		_p(side * 31 - 2, -40, 4, 35, WOOD_DARK)
		_p(side * 31 - 1, -38, 1, 30, WOOD_LIGHT)
		_p(side * 33 - 3, -12, 5, 9, WOOD_DARK)
		_p(side * 34 - 5, -4, 10, 3, WOOD_DARK)
	# Door has a stepped arch and inward opening leaf.
	_p(-11, -28, 22, 27, INK)
	_p(-8, -32, 16, 6, INK)
	_p(-6, -34, 12, 3, WOOD_LIGHT)
	_p(-12, -25, 2, 25, WOOD_LIGHT)
	_p(10, -25, 2, 25, WOOD_LIGHT)
	_p(-8, -28, 16, 27, Color("221e29"))
	if door_open_amount > 0.1:
		_p(-4, -1, 13, 1, GOLD.darkened(1.0 - door_open_amount))
	var door_width := roundf(lerpf(16.0, 4.0, door_open_amount))
	_p(-8, -28, door_width, 27, WOOD_DARK)
	for x in range(0, int(door_width), 4):
		_p(-8 + x, -27, minf(3, door_width - x), 25, WOOD)
	_p(-8, -22, door_width, 2, WOOD_LIGHT)
	_p(-8, -7, door_width, 2, WOOD_LIGHT)
	_p(-11 + door_width, -15, 2, 3, GOLD)
	# Windows and herb boxes establish that this is a home, not a shop.
	for x in [-25, 16]:
		_p(x - 1, -29, 11, 14, INK)
		_p(x, -28, 9, 12, Color("c7844c"))
		_p(x + 1, -27, 7, 9, Color("e2af64").lightened(sin(time * 2) * 0.025))
		_p(x + 4, -29, 1, 13, WOOD_DARK)
		_p(x, -22, 9, 1, WOOD_DARK)
		_p(x - 2, -15, 13, 3, WOOD_DARK)
		_p(x, -17, 3, 2, LEAF)
		_p(x + 6, -18, 3, 3, LEAF_LIGHT)
	_p(-14, -2, 28, 3, STONE)
	_p(-15, 1, 30, 2, STONE_LIGHT.darkened(0.15))


func _door() -> void:
	# Royal masonry deliberately shares the dungeon's muted stone palette.
	_p(-32, -4, 64, 6, INK)
	_p(-29, -44, 58, 43, SHADOW)
	_p(-24, -49, 48, 8, STONE)
	_p(-18, -53, 36, 5, STONE)
	for side in [-1, 1]:
		for row in range(7):
			var x := -30 if side < 0 else 22
			_p(x, -44 + row * 6, 8, 5, STONE)
			_p(x, -44 + row * 6, 7, 1, STONE_LIGHT)
		_p(-32 if side < 0 else 21, -4, 11, 5, STONE_LIGHT)
	_p(-20, -42, 40, 42, INK)
	_p(-17, -46, 34, 7, INK)
	for x in range(-19, 20, 5):
		_p(x, -41, 4, 40, WOOD_DARK)
		_p(x, -40, 1, 37, WOOD)
	_p(-19, -33, 38, 2, GOLD.darkened(0.32))
	_p(-19, -10, 38, 2, GOLD.darkened(0.32))
	_p(-1, -43, 2, 43, INK)
	_p(-6, -25, 3, 6, GOLD)
	_p(3, -25, 3, 6, GOLD)
	_p(-4, -24, 8, 1, GOLD.darkened(0.35))
	_p(-2, -23, 4, 5, GOLD)
	_p(-1, -22, 2, 2, INK)
	# Crown on the lintel and narrow red banners.
	_p(-6, -54, 12, 4, GOLD)
	_p(-6, -57, 2, 4, GOLD)
	_p(-1, -58, 2, 5, GOLD)
	_p(4, -57, 2, 4, GOLD)
	for x in [-30, 25]:
		_p(x, -35, 5, 14, Color("77283d"))
		_p(x + 1, -35, 1, 14, Color("b83d50"))
		_p(x + 1, -21, 3, 2, Color("77283d"))
		_p(x, -36, 5, 1, GOLD)


func _torch() -> void:
	# Soft light is decorative only; the crisp flame remains its visual center.
	var flicker := float(int(time * 9 + variation) % 3)
	draw_circle(Vector2(0, -15), 27 + flicker, Color(0.95, 0.51, 0.18, 0.025))
	draw_circle(Vector2(0, -15), 16 + flicker, Color(1.0, 0.68, 0.24, 0.05))
	_p(-2, -10, 4, 11, INK)
	_p(-1, -10, 2, 9, WOOD_LIGHT)
	_p(-4, -12, 8, 3, STONE)
	_p(-3, -17, 6, 6, Color("b7563e"))
	_p(-2, -21 + flicker, 4, 8 - flicker, Color("f3954b"))
	_p(-1, -24 + flicker, 2, 7, GOLD)
	_p(-1, -18, 3, 6, Color("ffe3a1"))
	_p(4, -24 - flicker * 2, 1, 1, GOLD)


func _carrots() -> void:
	for i in range(6):
		var x := float(i % 3) * 11 - 13
		var y := float(i / 3) * 10 - 9
		_p(x - 3, y + 2, 8, 2, WOOD_DARK)
		_p(x, y - 2, 3, 5, Color("bd6c3c"))
		_p(x, y - 2, 2, 2, Color("edac5b"))
		var sway := 1.0 if sin(time * 2 + i) > 0.6 else 0.0
		_p(x - 2 + sway, y - 5, 3, 2, LEAF)
		_p(x + 2 + sway, y - 6, 3, 2, LEAF_LIGHT)
		_p(x + 1, y - 7, 1, 5, LEAF)


func _flowers() -> void:
	for i in range(4):
		var x := float(i * 7 - 11)
		var y := float((i * 3) % 5 - 2)
		var sway := 1.0 if sin(time * 1.8 + i) > 0.6 else 0.0
		_p(x, y - 5, 1, 6, LEAF)
		_p(x - 2, y - 1, 2, 1, LEAF_LIGHT)
		_p(x - 1 + sway, y - 7, 3, 4, Color("b1788e"))
		_p(x - 2 + sway, y - 6, 5, 2, Color("d2a4a0"))
		_p(x + sway, y - 6, 1, 1, GOLD)


func _roots() -> void:
	for i in range(4):
		var x := float(i * 10 - 16)
		_p(x, -29 + i * 3, 5, 20, WOOD_DARK)
		_p(x + 1, -29 + i * 3, 1, 17, WOOD)
		_p(x + 3, -14 + i * 3, 6, 4, WOOD_DARK)
		_p(x + 7, -12 + i * 3, 3, 8, WOOD_DARK)
		_p(x + 8, -12 + i * 3, 1, 5, WOOD)
		_p(x + 9, -6 + i * 3, 6, 2, WOOD_DARK)
	_p(-18, -31, 36, 7, WOOD_DARK)
	_p(-16, -31, 30, 2, WOOD)
	_p(-10, -29, 17, 1, WOOD_LIGHT.darkened(0.3))


func _rock() -> void:
	_p(-12, -1, 26, 3, Color(0.08, 0.05, 0.08, 0.25))
	_p(-12, -9, 23, 9, SHADOW)
	_p(-9, -14, 18, 12, STONE)
	_p(-6, -17, 12, 12, STONE)
	_p(-5, -17, 9, 2, STONE_LIGHT)
	_p(-9, -12, 3, 5, STONE_LIGHT.darkened(0.1))
	_p(5, -10, 3, 9, SHADOW.lightened(0.1))
	_p(-2, -12, 1, 4, SHADOW)
	_p(-2, -9, 4, 1, SHADOW)
	_p(5, -15, 3, 2, LEAF)
	_p(3, -16, 3, 1, LEAF_LIGHT)


func _mushrooms() -> void:
	for i in range(3):
		var x := float(i * 8 - 8)
		var y := float((i * 7) % 4)
		_p(x, y - 6, 2, 7, Color("d0b393"))
		_p(x - 4, y - 9, 10, 4, Color("724958"))
		_p(x - 2, y - 12, 6, 5, Color("b27378"))
		_p(x - 1, y - 12, 3, 1, Color("e4b29e"))
		_p(x + 2, y - 9, 2, 1, Color("e4b29e"))
		if int(time * 1.5 + i) % 4 == 0:
			_p(x - 1, y - 17, 1, 1, Color("bcac89"))


func _table() -> void:
	_p(-17, -12, 34, 14, INK)
	_p(-16, -20, 32, 15, WOOD_DARK)
	_p(-15, -20, 30, 12, WOOD)
	for y in [-19, -15, -11]:
		_p(-14, y, 28, 1, WOOD_LIGHT)
	_p(-15, -5, 4, 8, WOOD_DARK)
	_p(11, -5, 4, 8, WOOD_DARK)
	_p(-7, -16, 8, 5, Color("e2c4a0"))
	_p(-6, -15, 6, 3, Color("b58a61"))
	if _flask:
		draw_texture_rect(_flask, Rect2(4, -23, 8, 8), false)
	_p(-13, -23, 2, 7, GOLD)
	_p(-13, -26, 2, 3, Color("fff0b2"))


func _bed() -> void:
	_p(-14, -39, 28, 41, INK)
	_p(-13, -38, 26, 38, WOOD)
	_p(-11, -35, 22, 30, Color("b0797b"))
	_p(-10, -34, 20, 9, Color("e5c6a2"))
	_p(-9, -32, 18, 6, Color("f2ddbb"))
	_p(-11, -23, 22, 18, Color("5d7b67"))
	_p(-9, -22, 2, 16, Color("8fa585"))
	_p(-11, -8, 22, 3, Color("9ca68a"))
	_p(-14, -2, 28, 3, WOOD_DARK)
	_p(-14, -2, 3, 7, WOOD)
	_p(11, -2, 3, 7, WOOD)


func _shelf() -> void:
	_p(-20, -35, 40, 37, INK)
	_p(-18, -33, 36, 32, WOOD_DARK)
	for y in [-31, -16, -1]:
		_p(-19, y, 38, 2, WOOD_LIGHT)
	for i in range(7):
		var x := float(i * 4 - 16)
		_p(x, -28 + i % 3, 3, 11 - i % 3, [LEAF_DARK, Color("994b50"), GOLD.darkened(0.3)][i % 3])
		_p(x, -21, 3, 1, GOLD)
	if _crate:
		draw_texture_rect(_crate, Rect2(-15, -14, 12, 12), false)
	if _flask:
		draw_texture_rect(_flask, Rect2(5, -15, 12, 12), false)


func _rug() -> void:
	_p(-25, -14, 50, 28, Color("542a3c"))
	_p(-24, -13, 48, 26, Color("823c4b"))
	_p(-22, -11, 44, 22, GOLD.darkened(0.3))
	_p(-21, -10, 42, 20, Color("823c4b"))
	_p(-17, -6, 34, 12, Color("9f5356"))
	_p(-6, -3, 12, 6, GOLD.darkened(0.15))
	for i in range(12):
		_p(-23 + i * 4, -16, 1, 3, GOLD.darkened(0.35))
		_p(-23 + i * 4, 13, 1, 3, GOLD.darkened(0.35))
