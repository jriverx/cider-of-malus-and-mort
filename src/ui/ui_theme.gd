extends RefCounted
## Shared native UI styling and small layout helpers for all screens.

static func box(color: Color, radius: int = 12, padding: int = 20) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.content_margin_left = padding
	style.content_margin_right = padding
	style.content_margin_top = padding
	style.content_margin_bottom = padding
	return style


static func make_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 16
	theme.set_color("font_color", "Label", Color("efe6ce"))
	theme.set_stylebox("panel", "PanelContainer", box(Color(0.055, 0.105, 0.11, 0.97)))
	for entry in [["normal", "ebbc80"], ["hover", "f7d6a1"], ["pressed", "bf925b"]]:
		theme.set_stylebox(entry[0], "Button", box(Color(entry[1]), 7, 12))
	for state in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		theme.set_color(state, "Button", Color("183638"))
	var focus := box(Color.TRANSPARENT, 7, 0)
	focus.set_border_width_all(2)
	focus.border_color = Color("fff6d8")
	theme.set_stylebox("focus", "Button", focus)
	theme.set_stylebox("background", "ProgressBar", box(Color("29484a"), 4, 0))
	theme.set_stylebox("fill", "ProgressBar", box(Color("c9d691"), 4, 0))
	return theme


static func label(text: String, font_size: int = 16, tint := Color("efe6ce")) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", tint)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


static func button(text: String, action: Callable) -> Button:
	var node := Button.new()
	node.text = text
	node.custom_minimum_size.y = 46
	node.pressed.connect(action)
	return node


static func stack(parent: Node, gap: int = 12) -> VBoxContainer:
	var node := VBoxContainer.new()
	node.add_theme_constant_override("separation", gap)
	parent.add_child(node)
	return node


static func card(parent: Control, rect: Rect2) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)
	return stack(panel)


static func fill(node: Control) -> void:
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


static func anchor_rect(node: Control, preset: Control.LayoutPreset, rect: Rect2) -> void:
	node.set_anchors_preset(preset)
	node.offset_left = rect.position.x
	node.offset_top = rect.position.y
	node.offset_right = rect.end.x
	node.offset_bottom = rect.end.y
