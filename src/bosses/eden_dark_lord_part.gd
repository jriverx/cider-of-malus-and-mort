class_name EdenDarkLordPart
extends EdenBossPart

@export var weak_point: bool = false
var _pulse: float = 0.0

func get_hit_priority() -> int:
	return 100 if weak_point and active else 0

func receive_hit(origin: Vector2 = Vector2.INF, damage: int = 1) -> bool:
	var lord := get_hit_receiver() as EdenDarkLord
	if not active or lord == null: return false
	return lord.receive_weak_hit(origin, damage) if weak_point else lord.receive_hit(origin, damage)

func receive_poison(origin: Vector2) -> bool:
	var lord := get_hit_receiver() as EdenDarkLord
	return active and lord != null and lord.receive_poison(origin)

func _process(delta: float) -> void:
	if weak_point:
		_pulse += delta
		queue_redraw()

func _draw() -> void:
	if not weak_point or not active: return
	var core := PackedVector2Array([Vector2(-6,-25),Vector2(13,-10),Vector2(9,15),Vector2(-4,26),Vector2(-15,7),Vector2(-13,-13)])
	draw_colored_polygon(core, Color(0.16,0.15,0.13))
	var inside := PackedVector2Array()
	for point: Vector2 in core: inside.append(point * 0.78)
	draw_colored_polygon(inside, Color(1.0,0.88 + sin(_pulse * 4) * 0.06,0.58))
	var crack := PackedVector2Array([Vector2(-3,-24), Vector2(3,-10), Vector2(-4,0), Vector2(4,10), Vector2(0,24)])
	draw_polyline(crack, Color(0.95,0.89,0.66,0.13 + sin(_pulse * 4) * 0.04), 14, true)
	draw_polyline(crack, Color(1,0.95,0.80,0.95), 3, true)
