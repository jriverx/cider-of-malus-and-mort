@tool
class_name InputGlyph
extends Control
## The action map is authoritative; previews only change the displayed device.
const JOYSTICK_PATH: String = "res://assets/ui/controls/joystick.svg"
const DIRECTIONS: Dictionary = {&"move_left": Vector2.LEFT, &"move_right": Vector2.RIGHT, &"move_up": Vector2.UP, &"move_down": Vector2.DOWN}
@export var input_action: StringName = &"interact":
	set(value):
		input_action = value
		if is_inside_tree(): _refresh()
@export var caption: String = "":
	set(value):
		caption = value
		if is_inside_tree(): _refresh()
@export_range(24, 80, 1) var glyph_height: float = 42.0:
	set(value):
		glyph_height = value
		if is_inside_tree(): _refresh()
## -1 follows real input; 0 PC, 1 Xbox, 2 PlayStation, 3 Switch.
@export_range(-1, 3, 1) var device_override: int = -1:
	set(value):
		device_override = value
		if is_inside_tree(): _refresh()
var _label: String = "E"
var _family: StringName = &"keyboard"
var _stick: bool = false
var _joystick: Texture2D

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(JOYSTICK_PATH): _joystick = load(JOYSTICK_PATH) as Texture2D
	if not Engine.is_editor_hint(): ControlScheme.device_changed.connect(_refresh)
	_refresh()

func _refresh() -> void:
	_family = [&"keyboard", &"xbox", &"playstation", &"switch"][device_override] if device_override >= 0 else &"keyboard"
	if device_override < 0 and not Engine.is_editor_hint() and ControlScheme.using_gamepad: _family = ControlScheme.family
	_label = caption if not caption.is_empty() else (ControlScheme.label_for(input_action, _family) if not Engine.is_editor_hint() else str(input_action).to_upper())
	_stick = _family != &"keyboard" and (DIRECTIONS.has(input_action) or input_action == &"room_light") and caption.is_empty()
	var width: float = glyph_height * 1.55 if _stick else maxf(glyph_height, _label.length() * glyph_height * 0.30 + 20)
	custom_minimum_size = Vector2(width, glyph_height)
	queue_redraw()

func _draw() -> void:
	var rect := Rect2(Vector2(2, 1), size - Vector2(4, 5))
	var silver := Color(0.86, 0.85, 0.80)
	var face: bool = _family != &"keyboard" and input_action in [&"jump", &"attack", &"dash", &"interact", &"dialogue_advance", &"ui_accept", &"ui_back"]
	if _stick and _joystick != null:
		draw_texture_rect(_joystick, Rect2(Vector2.ZERO, Vector2.ONE * glyph_height), false)
		if input_action == &"room_light":
			# A press, rather than a direction: retain the console's L3 / LS label.
			var press_font: Font = ThemeDB.fallback_font
			draw_string(press_font, Vector2(glyph_height * 0.84, glyph_height * 0.66), _label, HORIZONTAL_ALIGNMENT_LEFT, -1, int(glyph_height * 0.36), silver)
			return
		var center := Vector2(glyph_height * 1.25, glyph_height * 0.50)
		var direction: Vector2 = DIRECTIONS[input_action]
		var tip: Vector2 = center + direction * glyph_height * 0.15
		var tail: Vector2 = center - direction * glyph_height * 0.15
		var wing: Vector2 = direction.orthogonal() * glyph_height * 0.10
		draw_line(tail, tip, silver, 2, true)
		draw_polyline(PackedVector2Array([tip - direction * glyph_height * 0.12 + wing, tip, tip - direction * glyph_height * 0.12 - wing]), silver, 2, true)
		return
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.075, 0.085, 0.083, 0.98)
	style.border_color = silver
	style.set_border_width_all(1)
	style.set_corner_radius_all(int(rect.size.y / 2) if face else 4)
	style.shadow_color = Color(0, 0, 0, 0.7)
	style.shadow_size = 2
	style.shadow_offset = Vector2(0, 2)
	style.draw(get_canvas_item(), rect)
	if not face:
		var inset := StyleBoxFlat.new()
		inset.bg_color = Color(0.14, 0.15, 0.14)
		inset.border_color = Color(0.32, 0.34, 0.32)
		inset.set_border_width_all(1)
		inset.set_corner_radius_all(2)
		inset.draw(get_canvas_item(), rect.grow(-4))
		# A garnet inlay ties the keycap to the menu's metalwork.
		draw_line(Vector2(8, rect.end.y - 3), Vector2(size.x - 8, rect.end.y - 3), Color(0.48, 0.10, 0.15), 2, true)
	var font: Font = ThemeDB.fallback_font
	var font_size: int = int(glyph_height * (0.55 if _label.length() <= 2 else 0.40))
	var width: float = font.get_string_size(_label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, Vector2((size.x - width) * 0.5, (rect.size.y - font.get_height(font_size)) * 0.5 + font.get_ascent(font_size)), _label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0.96, 0.94, 0.88))
