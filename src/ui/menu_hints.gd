class_name MenuHints
extends HFlowContainer
## Stable, device-aware action hints. Interactive viewers share the same strip.
signal action_requested(action: StringName)
@export var interactive: bool = false
@export var manage_focus: bool = true
@export var actions: Array[StringName] = [&"navigate", &"confirm", &"back"]:
	set(value):
		if actions == value: return
		actions = value
		if is_node_ready(): _rebuild()
var _entries: Dictionary = {}
var _disabled: Dictionary = {}
const INFORMATION: Array[StringName] = [&"navigate", &"adjust", &"pan", &"pan_right", &"scroll"]

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("h_separation", 10)
	add_theme_constant_override("v_separation", 6)
	ControlScheme.device_changed.connect(_rebuild)
	_rebuild()

func set_bindings(value: Array) -> void:
	var typed_actions: Array[StringName] = []
	typed_actions.assign(value)
	actions = typed_actions

func _expanded_actions() -> Array[StringName]:
	var result: Array[StringName] = []
	for id: StringName in actions:
		if id == &"zoom": result.append_array([&"zoom_in", &"zoom_out"])
		elif id == &"images": result.append_array([&"previous", &"next"])
		elif id == &"sections": result.append_array([&"section_previous", &"section_next"])
		else: result.append(id)
	return result

func _specs() -> Dictionary:
	var pad: bool = ControlScheme.using_gamepad
	var ps: bool = ControlScheme.family == &"playstation"
	var ns: bool = ControlScheme.family == &"switch"
	return {
		&"navigate": ["Cruceta / Stick I" if pad else "Flechas / Tab", "Seleccionar", &""],
		&"confirm": ["", "Aceptar", &"ui_accept"],
		&"inspect": ["", "Ver", &"ui_accept"],
		&"back": ["", "Volver", &"ui_back"],
		&"adjust": ["←→", "Ajustar", &""],
		&"section_previous": [("L1" if ps else ("L" if ns else "LB")) if pad else "Ctrl+Mayús+Tab", "Sección anterior", &""],
		&"section_next": [("R1" if ps else ("R" if ns else "RB")) if pad else "Ctrl+Tab", "Sección siguiente", &""],
		&"previous": [("L1" if ps else ("L" if ns else "LB")) if pad else "RePág", "Anterior", &""],
		&"next": [("R1" if ps else ("R" if ns else "RB")) if pad else "AvPág", "Siguiente", &""],
		&"zoom_in": [("R2" if ps else ("ZR" if ns else "RT")) if pad else "Rueda ↑", "Ampliar", &""],
		&"zoom_out": [("L2" if ps else ("ZL" if ns else "LT")) if pad else "Rueda ↓", "Reducir", &""],
		&"pan": ["Stick I" if pad else "Arrastrar / Flechas", "Mover", &""],
		&"pan_right": ["Stick D" if pad else "Arrastrar", "Mover", &""],
		&"reset": [("Stick D ↓" if ns else ("R3" if ps else "RS")) if pad else "Inicio", "Encajar", &""],
		&"fit": ["" if pad else "Inicio", "Encajar", &"ui_accept" if pad else &""],
		&"actual": ["" if pad else "1", "Tamaño real", &"attack"],
		&"scroll": ["Stick D" if pad else "Rueda", "Desplazar", &""],
	}

func _ensure_entry(id: StringName) -> void:
	if _entries.has(id): return
	var clickable: bool = interactive and id not in INFORMATION
	var holder: Control = Button.new() if clickable else HBoxContainer.new()
	holder.name = str(id).to_pascal_case()
	holder.mouse_filter = Control.MOUSE_FILTER_STOP if clickable else Control.MOUSE_FILTER_IGNORE
	holder.visible = false
	add_child(holder)
	var content: HBoxContainer
	if clickable:
		var button := holder as Button
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		var highlight := StyleBoxFlat.new()
		highlight.bg_color = Color(0.18, 0.04, 0.06, 0.65)
		highlight.border_color = Color(0.8, 0.77, 0.68)
		highlight.border_width_bottom = 1
		for state: String in ["hover", "focus", "pressed"]: button.add_theme_stylebox_override(state, highlight)
		button.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
		button.pressed.connect(_activate.bind(id))
		content = HBoxContainer.new()
		button.add_child(content)
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		content.offset_left = 5
		content.offset_right = -5
		content.offset_top = 4
		content.offset_bottom = -4
		content.minimum_size_changed.connect(_size_button.bind(button, content))
	else: content = holder as HBoxContainer
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 6)
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	var glyph := InputGlyph.new()
	glyph.glyph_height = 24.0
	glyph.input_action = &""
	glyph.caption = " "
	content.add_child(glyph)
	var label := Label.new()
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color(0.86, 0.85, 0.8))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(label)
	_entries[id] = {"holder": holder, "content": content, "glyph": glyph, "label": label}

func _size_button(button: Button, content: HBoxContainer) -> void:
	button.custom_minimum_size = content.get_combined_minimum_size() + Vector2(10, 8)

func _activate(id: StringName) -> void:
	action_requested.emit(id)

func get_action_button(id: StringName) -> Button:
	_ensure_entry(id)
	return _entries[id].holder as Button

func action_buttons() -> Array[Button]:
	var result: Array[Button] = []
	for child: Node in get_children():
		if child is Button and child.visible and not child.disabled: result.append(child)
	return result

func set_action_disabled(id: StringName, disabled: bool) -> void:
	_disabled[id] = disabled
	if not _entries.has(id): return
	var entry: Dictionary = _entries[id]
	if entry.holder is Button: entry.holder.disabled = disabled
	entry.content.modulate.a = 0.36 if disabled else 1.0
	_update_focus()

func _rebuild() -> void:
	var wanted: Array[StringName] = _expanded_actions()
	var specs: Dictionary = _specs()
	for id: StringName in _entries: _entries[id].holder.visible = id in wanted
	for i: int in wanted.size():
		var id: StringName = wanted[i]
		if not specs.has(id): continue
		_ensure_entry(id)
		var entry: Dictionary = _entries[id]
		entry.holder.show()
		move_child(entry.holder, i)
		entry.glyph.caption = specs[id][0]
		entry.glyph.input_action = specs[id][2]
		entry.label.text = specs[id][1]
		set_action_disabled(id, _disabled.get(id, false))
	_update_focus()

func _update_focus() -> void:
	if not manage_focus: return
	var buttons: Array[Button] = action_buttons()
	for i: int in buttons.size():
		buttons[i].focus_previous = buttons[i].get_path_to(buttons[posmod(i - 1, buttons.size())])
		buttons[i].focus_next = buttons[i].get_path_to(buttons[(i + 1) % buttons.size()])
