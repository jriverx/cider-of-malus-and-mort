extends Node
## One input map supplies gameplay, glyphs and the controls reference.
signal device_changed
var using_gamepad: bool = false
var playstation: bool = false
var family: StringName = &"xbox"
var active_device: int = -1
const STICK_ACTIVITY_DEADZONE: float = 0.18
const TRIGGER_ACTIVITY_DEADZONE: float = 0.12
const BUTTONS: Dictionary = {&"jump": JOY_BUTTON_A, &"attack": JOY_BUTTON_X, &"dash": JOY_BUTTON_B, &"interact": JOY_BUTTON_Y, &"heal": JOY_BUTTON_LEFT_SHOULDER, &"poison": JOY_BUTTON_RIGHT_SHOULDER}
const KEYS: Dictionary = {&"move_left": "A", &"move_right": "D", &"move_up": "W", &"move_down": "S", &"jump": "Espacio", &"attack": "J", &"dash": "Shift", &"interact": "E", &"dialogue_advance": "E", &"heal": "F", &"poison": "Q", &"room_light": "L", &"ui_cancel": "Esc", &"ui_accept": "Enter"}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not InputMap.has_action(&"dialogue_advance"):
		InputMap.add_action(&"dialogue_advance")
		var advance := InputEventKey.new()
		advance.physical_keycode = KEY_E
		InputMap.action_add_event(&"dialogue_advance", advance)
	_button(&"dialogue_advance", JOY_BUTTON_A)
	for action: StringName in BUTTONS: _button(action, BUTTONS[action])
	_button(&"ui_cancel", JOY_BUTTON_START)
	_button(&"ui_cancel", JOY_BUTTON_B)
	_button(&"ui_accept", JOY_BUTTON_A)
	for spec: Array in [[&"move_left", JOY_AXIS_LEFT_X, -1.0, JOY_BUTTON_DPAD_LEFT], [&"move_right", JOY_AXIS_LEFT_X, 1.0, JOY_BUTTON_DPAD_RIGHT], [&"move_up", JOY_AXIS_LEFT_Y, -1.0, JOY_BUTTON_DPAD_UP], [&"move_down", JOY_AXIS_LEFT_Y, 1.0, JOY_BUTTON_DPAD_DOWN]]:
		var axis := InputEventJoypadMotion.new()
		axis.axis = spec[1]
		axis.axis_value = spec[2]
		if not InputMap.action_has_event(spec[0], axis): InputMap.action_add_event(spec[0], axis)
		InputMap.action_set_deadzone(spec[0], 0.25)
		_button(spec[0], spec[3])
	Input.joy_connection_changed.connect(_on_connection)
	GameSettings.settings_changed.connect(_refresh_family)

func _button(action: StringName, button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	# UI and gameplay bindings belong to the active controller, not port zero.
	event.device = -1
	event.button_index = button
	if not InputMap.action_has_event(action, event): InputMap.action_add_event(action, event)

func _input(event: InputEvent) -> void:
	observe_input(event)

func observe_input(event: InputEvent) -> void:
	# Modal children receive _input before autoloads and can consume it. They
	# report it here first; repeated observations of one event are harmless.
	if event.is_echo(): return
	if event is InputEventJoypadButton and event.pressed:
		_select_pad(event.device)
	elif event is InputEventJoypadMotion:
		var trigger: bool = event.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]
		if (trigger and event.axis_value > TRIGGER_ACTIVITY_DEADZONE) or (not trigger and event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y] and absf(event.axis_value) > STICK_ACTIVITY_DEADZONE):
			_select_pad(event.device)
	elif (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed():
		_select_keyboard()
	elif event is InputEventMouseMotion and event.relative.length_squared() > 4.0 and using_gamepad:
		_select_keyboard()

func _select_keyboard() -> void:
	if not using_gamepad: return
	using_gamepad = false
	active_device = -1
	device_changed.emit()

func _select_pad(device: int) -> void:
	var changed: bool = not using_gamepad or active_device != device
	active_device = device
	using_gamepad = true
	var previous: StringName = family
	_refresh_family(false)
	changed = changed or previous != family
	if changed: device_changed.emit()

static func identify_family(pad_name: String, info: Dictionary, guid: String = "") -> StringName:
	# SDL exposes USB identity as well as its normalized and raw OS names.
	var vendor: int = int(info.get("vendor_id", 0))
	if vendor == 0 and guid.length() == 32:
		vendor = (guid.substr(10, 2) + guid.substr(8, 2)).hex_to_int()
	if vendor == 0x054c: return &"playstation"
	if vendor == 0x057e: return &"switch"
	if vendor == 0x045e: return &"xbox"
	var description: String = (pad_name + " " + str(info.get("raw_name", ""))).to_lower()
	for term: String in ["playstation", "dualshock", "dualsense", "sony", "ps4", "ps5"]:
		if term in description: return &"playstation"
	for term: String in ["nintendo", "switch", "joy-con", "joycon"]:
		if term in description: return &"switch"
	# XInput and Steam virtual pads expose the layout they emulate. An icon
	# override covers adapters that hide the original hardware identity.
	return &"xbox"

func _refresh_family(emit_change: bool = true) -> void:
	var previous: StringName = family
	if GameSettings.controller_style > 0:
		family = [&"xbox", &"playstation", &"switch"][GameSettings.controller_style - 1]
	elif active_device >= 0:
		var metadata: Dictionary = _device_metadata(active_device)
		family = identify_family(metadata.name, metadata.info, metadata.guid)
	else: family = &"xbox"
	playstation = family == &"playstation"
	if emit_change and family != previous: device_changed.emit()

func _device_metadata(device: int) -> Dictionary:
	if not Input.get_connected_joypads().has(device): return {"name": "", "info": {}, "guid": ""}
	return {"name": Input.get_joy_name(device), "info": Input.get_joy_info(device), "guid": Input.get_joy_guid(device)}

func device_label() -> String:
	if not using_gamepad: return "Teclado · PC"
	return {&"xbox": "Mando · Xbox / compatible", &"playstation": "Mando · PlayStation", &"switch": "Mando · Nintendo Switch"}[family]

func _on_connection(device: int, connected: bool) -> void:
	if not connected and device == active_device:
		_select_keyboard()
	elif connected and using_gamepad and device == active_device:
		_refresh_family()

func glyph(action: StringName) -> String:
	return label_for(action, family if using_gamepad else &"keyboard")

func label_for(action: StringName, device_family: StringName) -> String:
	if device_family == &"keyboard": return "Esc" if action == &"ui_back" else str(KEYS.get(action, action))
	if action == &"dialogue_advance": action = &"ui_accept"
	var ps: bool = device_family == &"playstation"
	if action == &"room_light": return "L3" if ps else "LS"
	if action == &"ui_back": return "○" if ps else ("A" if device_family == &"switch" else "B")
	var directions: Dictionary = {&"move_left": "Stick ←", &"move_right": "Stick →", &"move_up": "Stick ↑", &"move_down": "Stick ↓"}
	if directions.has(action): return directions[action]
	if action == &"ui_cancel": return "Options" if ps else ("+" if device_family == &"switch" else "Menu")
	if device_family == &"switch":
		return str({&"jump": "B", &"ui_accept": "B", &"attack": "Y", &"dash": "A", &"interact": "X", &"heal": "L", &"poison": "R"}.get(action, action))
	if action == &"ui_accept": return "×" if ps else "A"
	var names: Dictionary = {&"jump": "×" if ps else "A", &"attack": "□" if ps else "X", &"dash": "○" if ps else "B", &"interact": "△" if ps else "Y", &"heal": "L1" if ps else "LB", &"poison": "R1" if ps else "RB"}
	return str(names.get(action, action))

func held_navigation() -> bool:
	for action: StringName in [&"ui_accept", &"ui_cancel", &"jump", &"attack", &"dash", &"interact", &"heal", &"poison", &"room_light"]:
		if Input.is_action_pressed(action): return true
	return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)

func interaction_action(hero: Node) -> StringName:
	return &"dialogue_advance" if is_instance_valid(hero) and hero.is_in_dialogue() else &"interact"

func interaction_released() -> bool:
	return not Input.is_action_pressed(&"interact") and not Input.is_action_pressed(&"dialogue_advance")

func lesson_text(id: StringName, preview: int = -1) -> String:
	var selected: StringName = family if using_gamepad else &"keyboard"
	if preview >= 0: selected = [&"keyboard", &"xbox", &"playstation", &"switch"][preview]
	var bindings: Dictionary = {}
	for action: StringName in KEYS: bindings[action] = label_for(action, selected)
	return ControlLesson.explanation(id, selected != &"keyboard", bindings)

func player() -> Node:
	var scene: Node = get_tree().current_scene
	return scene.get_node_or_null("Elizabeth") if scene != null else null

func format_text(text: String) -> String:
	if not using_gamepad: return text
	var result: String = text
	for pair: Array in [["S + J", "%s + %s" % [glyph(&"move_down"), glyph(&"attack")]], ["S y J", "%s y %s" % [glyph(&"move_down"), glyph(&"attack")]], ["A/D", "el stick izquierdo"], ["W/S", "el stick izquierdo"], ["Espacio", glyph(&"jump")], ["Shift", glyph(&"dash")]]:
		result = result.replace(pair[0], pair[1])
	var regex := RegEx.new()
	for pair: Array in [["Q", &"poison"], ["F", &"heal"], ["J", &"attack"], ["E", &"interact"]]:
		regex.compile("\\b" + pair[0] + "\\b")
		result = regex.sub(result, glyph(pair[1]), true)
	return result
