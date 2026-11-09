extends Control
## Gold sun / blue crescent / grey sealed circle. No permanent tutorial text.
@export_node_path("Node2D") var spell_path := NodePath("../../Elizabeth/RoomLightSpell")
@onready var spell: ElizabethRoomLight = get_node(spell_path) as ElizabethRoomLight
@onready var key: InputGlyph = $Key

func _process(_delta: float) -> void:
	visible = spell.enabled and not spell.hero.dead
	key.modulate.a = 1.0 if spell.available() else 0.32
	queue_redraw()

func _draw() -> void:
	if not is_instance_valid(spell): return
	var usable: bool = spell.available()
	var on: bool = usable and spell.room.lit
	var silver := Color(0.9, 0.88, 0.79, 1 if usable else 0.3)
	var center := Vector2(19, 19)
	draw_circle(center, 18, Color(0.035, 0.04, 0.065, 0.9))
	draw_arc(center, 18, 0, TAU, 40, silver, 1.5, true)
	if on:
		draw_circle(center, 6, Color(1, 0.83, 0.36))
		for i: int in 8:
			var d := Vector2.from_angle(i * TAU / 8)
			draw_line(center + d * 9, center + d * 13, silver, 1.5, true)
	elif usable:
		draw_arc(center - Vector2(3, 0), 9, -PI * 0.65, PI * 0.65, 26, Color(0.64, 0.74, 1), 3, true)
		draw_circle(center + Vector2(8, -5), 1.5, silver)
	else:
		draw_arc(center, 8, 0, TAU, 24, silver, 1.2, true)
		draw_line(center + Vector2(-10, 10), center + Vector2(10, -10), silver, 1.5, true)
