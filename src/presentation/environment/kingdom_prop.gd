@tool
extends Node2D
const ART = preload("res://src/presentation/art_library.gd")
@export var art_id := ""
var open_clock := 0.0
var was_opened := false
## Replaceable props. The associated dictionary and zone own interaction logic.
@export var kind := "apple"
@export var opened := false
var profile := "burrow"
var t := 0.0
var actor: Node2D

func _ready() -> void:
	actor = get_node_or_null("Actor")
	if actor == null:
		for child in get_children():
			if child is Node2D: actor = child; break

func _process(delta: float) -> void:
	open_clock = open_clock+delta if opened == was_opened else 0.0
	was_opened = opened
	t += delta
	queue_redraw()

func block(rect: Rect2, color: String) -> void:
	draw_rect(rect,Color(color))

func _draw() -> void:
	var id := art_id if not art_id.is_empty() else "props/"+({"captive_mouse":"cage", "shortcut_return":"shortcut"}.get(kind,kind) as String)
	if ART.draw(self,id,"open" if opened else "closed",Vector2.DOWN,open_clock if opened else t): return
	match kind:
		"apple":
			draw_set_transform(Vector2(0,-3*sin(t*2)))
			block(Rect2(-12,-18,24,18),"682f39")
			block(Rect2(-9,-21,18,18),"d75e64")
			block(Rect2(-6,-18,6,6),"f5b18b")
			block(Rect2(0,-27,3,9),"8e7150")
			block(Rect2(3,-27,9,3),"96b375")
		"fragment":
			block(Rect2(-15,-27,30,24),"725646")
			block(Rect2(-12,-30,24,24),"e2c99b")
			for y in [-24,-18,-12]: block(Rect2(-6,y,12,3),"ad825d")
			draw_arc(Vector2(0,-12),25+sin(t*2)*3,0,TAU,24,Color(0.95,0.8,0.5,0.3),2)
		"chest":
			block(Rect2(-27,-24,54,24),"463038")
			block(Rect2(-24,-21,48,18),"926844")
			block(Rect2(-27,-42 if opened else -33,54,12),"cb9e65")
			block(Rect2(-3,-24,6,9),"f8d484")
			if not opened:
				draw_arc(Vector2(0,-25),36+sin(t*2)*4,0,TAU,24,Color(0.95,0.8,0.5,0.25),2)
		"portal":
			block(Rect2(-72,-135,144,135),"3b3035")
			block(Rect2(-60,-123,120,111),"81654e")
			block(Rect2(-39,-108,78,108),"181c25")
			for x in [-54,45]: block(Rect2(x,-114,9,114),"c1a173")
			block(Rect2(-42,-114,84,12),"c9b68b")
			block(Rect2(-30,-9,60,9),"e4c28c")
		"hole":
			paint_ellipse(Vector2.ZERO,Vector2(85,48),Color("352a35"))
			paint_ellipse(Vector2(0,-7),Vector2(72,38),Color("111820"))
			for i in 8:
				var p := Vector2.from_angle(i*TAU/8)*Vector2(81,45)
				block(Rect2(p,Vector2(15,9)),"a9986a")
		"refuge":
			block(Rect2(-30,-6,60,12),"4e4240")
			block(Rect2(-24,-12,48,9),"bb9a73")
			block(Rect2(-21,-9,42,9),"856d59")
			block(Rect2(27,-63,6,63),"6a5143")
			block(Rect2(21,-69,18,24),"d4a351")
			block(Rect2(24,-66,12,18),"ffda89")
			for r in [36,57,75]: draw_circle(Vector2(30,-56),r,Color(1,0.7,0.35,0.035))
		"shortcut","shortcut_return","tunnel":
			block(Rect2(-42,-54,84,54),"46373d")
			block(Rect2(-33,-42,66,42),"121a23")
			if not opened and kind != "tunnel":
				for x in [-24,-6,12]: block(Rect2(x,-42,9,42),"ad8a60")
		"tree":
			block(Rect2(-24,-105,48,105),"56423e")
			block(Rect2(-12,-105,15,105),"82654a")
			for p in [Vector2(-54,-120),Vector2(0,-159),Vector2(48,-120)]:
				block(Rect2(p-Vector2(45,42),Vector2(96,72)),"344e45")
				block(Rect2(p-Vector2(39,48),Vector2(72,57)),"617957")
				block(Rect2(p-Vector2(24,42),Vector2(42,9)),"9a9a67")
		"well":
			block(Rect2(-51,-45,102,45),"665c56")
			block(Rect2(-45,-48,90,12),"c5b395")
			block(Rect2(-30,-42,60,18),"252b32")
			for x in [-42,36]: block(Rect2(x,-111,6,66),"906d4d")
			block(Rect2(-51,-114,102,9),"af8e5f")
		"throne":
			block(Rect2(-75,-153,150,153),"6e6663")
			block(Rect2(-60,-138,120,120),"b89e76")
			block(Rect2(-48,-126,96,90),"7b3446")
			block(Rect2(-63,-36,126,24),"ceb584")
		"captive_mouse":
			for x in range(-42,43,14): block(Rect2(x,-84,3,90),"ad9682")
			block(Rect2(-45,-87,90,6),"c9b89a")
	draw_set_transform(Vector2.ZERO)

func paint_ellipse(p: Vector2,s: Vector2,c: Color) -> void:
	draw_set_transform(p,0,s)
	draw_circle(Vector2.ZERO,1,c)
	draw_set_transform(Vector2.ZERO)
