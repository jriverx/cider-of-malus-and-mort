extends Control
## Painted medallions; gameplay only selects the room's current state.
@export_node_path("Node2D") var spell_path := NodePath("../../Elizabeth/RoomLightSpell")
@export var lit_texture: Texture2D
@export var unlit_texture: Texture2D
@export var unavailable_texture: Texture2D
@export var pulse_when_available: bool = false
@export var show_unavailable_state: bool = true
@export_range(0.5, 3.0, 0.1) var pulse_period: float = 1.4
@onready var spell: ElizabethRoomLight = get_node(spell_path) as ElizabethRoomLight
@onready var icon: TextureRect = $Icon
var _pulse_elapsed: float = 0.0

func _process(delta: float) -> void:
	visible = spell.enabled and not spell.hero.dead
	queue_redraw()
	if not visible: return
	var available := spell.available()
	if not available: icon.texture = unavailable_texture if show_unavailable_state else unlit_texture
	else: icon.texture = lit_texture if spell.room.lit else unlit_texture
	if pulse_when_available and available:
		_pulse_elapsed += delta
		var glow := (1.0 + cos(TAU * _pulse_elapsed / pulse_period)) * 0.5
		icon.self_modulate = Color(1.0 + glow * 0.3, 1.0 + glow * 0.2, 1.0, lerpf(0.5, 1.0, glow))
	else:
		_pulse_elapsed = 0.0
		icon.self_modulate = Color.WHITE

func _draw() -> void:
	if not is_instance_valid(spell) or not visible or not spell.room is ChurchRoom: return
	var room := spell.room as ChurchRoom
	if room.lit or room.darkness_remaining <= 0: return
	var fraction := clampf(room.darkness_remaining / room.darkness_duration, 0.0, 1.0)
	var center := icon.position + icon.size * 0.5
	var radius := maxf(icon.size.x, icon.size.y) * 0.5 + 3
	draw_arc(center, radius, -PI * 0.5, -PI * 0.5 + TAU * fraction, 48, Color(0.84, 0.88, 0.97), 2.0, true)
