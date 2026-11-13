extends Control
## Painted medallions; gameplay only selects the room's current state.
@export_node_path("Node2D") var spell_path := NodePath("../../Elizabeth/RoomLightSpell")
@export var lit_texture: Texture2D
@export var unlit_texture: Texture2D
@export var unavailable_texture: Texture2D
@onready var spell: ElizabethRoomLight = get_node(spell_path) as ElizabethRoomLight
@onready var icon: TextureRect = $Icon

func _process(_delta: float) -> void:
	visible = spell.enabled and not spell.hero.dead
	queue_redraw()
	if not visible: return
	if not spell.available(): icon.texture = unavailable_texture
	else: icon.texture = lit_texture if spell.room.lit else unlit_texture

func _draw() -> void:
	if not is_instance_valid(spell) or not visible or not spell.room is ChurchRoom: return
	var room := spell.room as ChurchRoom
	if room.lit or room.darkness_remaining <= 0: return
	var fraction := clampf(room.darkness_remaining / room.darkness_duration, 0.0, 1.0)
	var center := icon.position + icon.size * 0.5
	var radius := maxf(icon.size.x, icon.size.y) * 0.5 + 3
	draw_arc(center, radius, -PI * 0.5, -PI * 0.5 + TAU * fraction, 48, Color(0.84, 0.88, 0.97), 2.0, true)
