extends Control
## Small passive HUD indicator; never consumes gameplay input.
@export var ready_color := Color(0.70, 0.43, 0.90)
@export var waiting_color := Color(0.44, 0.34, 0.53)
@onready var hero: Node = get_parent().get_parent().get_node_or_null("Elizabeth")
var available: bool = true
var fraction: float = 1.0
var _pulse: float = 0.0

func _process(delta: float) -> void:
	visible = is_instance_valid(hero) and hero.can_poison and not hero.dead
	if not visible: return
	_pulse += delta
	available = hero.venom.remaining <= 0.0 and not hero.venom.active
	fraction = 1.0 - clampf(hero.venom.remaining / maxf(hero.venom.cooldown, 0.01), 0.0, 1.0)
	modulate.a = 1.0 if available else 0.45 + 0.45 * (0.5 + 0.5 * cos(_pulse * TAU * 1.25))
	queue_redraw()

func _draw() -> void:
	var center := size * 0.5
	draw_circle(center, 15, Color(0.045, 0.035, 0.055, 0.9))
	draw_arc(center, 14, -PI * 0.5, TAU - PI * 0.5, 48, Color(0.38, 0.34, 0.42), 1.5, true)
	if fraction > 0:
		draw_arc(center, 14, -PI * 0.5, -PI * 0.5 + TAU * fraction, 48, Color(0.88, 0.85, 0.93), 1.5, true)
	var drop := PackedVector2Array([Vector2(0,-10),Vector2(4,-4),Vector2(7,2),Vector2(6,7),Vector2(2,10),Vector2(-2,10),Vector2(-6,7),Vector2(-7,2),Vector2(-4,-4)])
	for i: int in drop.size(): drop[i] += center
	draw_colored_polygon(drop, ready_color if available else waiting_color)
	drop.append(drop[0])
	draw_polyline(drop, Color(0.85,0.75,0.94), 1, true)
	draw_line(center+Vector2(-3,1), center+Vector2(-3,5), Color(0.95,0.88,1.0), 1.5, true)
