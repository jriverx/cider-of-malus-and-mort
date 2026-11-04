extends Control
## Read-only binding table and illustrated library, shared by both options menus.
@onready var choices: VBoxContainer = $List/Tutorials/Scroll/Choices
@onready var detail: VBoxContainer = $List/Tutorials/DetailScroll/Detail
@onready var keys: HBoxContainer = $List/Tutorials/DetailScroll/Detail/Keys
var _selected: StringName = &"walk"
var _tutorials: bool = false
var _ids: Array[StringName] = []
var _preview: int = -1

func _ready() -> void:
	ControlScheme.device_changed.connect(_refresh)
	$List/Controls.gui_input.connect(_on_scroll_input)
	$List/Tutorials/DetailScroll.gui_input.connect(_on_scroll_input)
	$List/Devices/Preview.item_selected.connect(func(index: int): _preview = index - 1; _refresh())
	$List/Devices/Family.item_selected.connect(GameSettings.set_controller_style)

func open(tutorials: bool = false) -> void:
	_tutorials = tutorials
	_ids = ControlLesson.reference_ids(ControlScheme.player(), SaveManager.snapshot(), tutorials)
	$List/Heading/Title.text = "Tutoriales" if tutorials else "Controles"
	$List/Description.text = "Consulta las explicaciones. Las habilidades descubiertas se añaden a esta biblioteca." if tutorials else "Teclas y botones de cada acción. Con mando, usa el joystick izquierdo o la cruceta."
	$List/Controls.visible = not tutorials
	$List/Tutorials.visible = tutorials
	if tutorials:
		_clear(choices)
		for id: StringName in _ids:
			var button := Button.new()
			button.text = ControlLesson.get_lesson(id).title
			button.custom_minimum_size = Vector2(220, 44)
			button.add_theme_font_size_override("font_size", 16)
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			button.set_meta("lesson", id)
			button.pressed.connect(_select.bind(id))
			button.focus_entered.connect(_select.bind(id))
			choices.add_child(button)
		if not _selected in _ids: _selected = &"walk"
	show()
	_select(_selected)

func focus_entry() -> Control:
	return choices.get_child(0) if _tutorials and choices.get_child_count() > 0 else $List/Controls

func _on_scroll_input(event: InputEvent) -> void:
	# Consume the direction before Godot moves focus out of an unfocusable
	# binding table. The held action below provides smooth repeat/axis motion.
	if event.is_action("ui_up") or event.is_action("ui_down"):
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	var scroll: ScrollContainer = $List/Tutorials/DetailScroll if _tutorials else $List/Controls
	var amount: float = Input.get_axis(&"ui_up", &"ui_down") if scroll.has_focus() else 0.0
	if ControlScheme.using_gamepad and ControlScheme.active_device >= 0:
		var stick: float = Input.get_joy_axis(ControlScheme.active_device, JOY_AXIS_RIGHT_Y)
		if absf(stick) > 0.25: amount = signf(stick) * (absf(stick) - 0.25) / 0.75
	if absf(amount) > 0.01:
		scroll.scroll_vertical += roundi(amount * 520.0 * delta)

func _clear(container: Node) -> void:
	for child: Node in container.get_children():
		container.remove_child(child)
		child.queue_free()

func _select(id: StringName) -> void:
	_selected = id
	for child: Button in choices.get_children():
		if child.get_meta("lesson") == id: child.add_theme_stylebox_override("normal", child.get_theme_stylebox("pressed"))
		else: child.remove_theme_stylebox_override("normal")
	_refresh()

func _refresh() -> void:
	if not is_node_ready(): return
	$List/Heading/Device.text = ControlScheme.device_label() if _preview < 0 else ["Teclado · PC", "Mando · Xbox", "Mando · PlayStation", "Mando · Nintendo Switch"][_preview]
	$List/Devices/Family.select(GameSettings.controller_style)
	if _tutorials:
		var data: Dictionary = ControlLesson.get_lesson(_selected)
		detail.get_node("Title").text = data.title
		detail.get_node("Text").text = ControlScheme.lesson_text(_selected, _preview)
		var path: String = "res://assets/characters/elizabeth/" + str(data.art)
		detail.get_node("Art").texture = load(path) as Texture2D if ResourceLoader.exists(path) else null
		detail.get_node("Availability").text = "Esta acción se habilita al conseguir la espada durante la aventura." if not ControlLesson.unlocked(_selected, ControlScheme.player(), SaveManager.snapshot()) else ""
		_draw_keys(keys, _selected)
	else: _draw_table()

func _draw_keys(container: HBoxContainer, id: StringName, height: float = 36.0) -> void:
	_clear(container)
	var actions: Array = ControlLesson.get_lesson(id).actions
	for index: int in actions.size():
		var glyph := InputGlyph.new()
		glyph.input_action = actions[index]
		glyph.device_override = _preview
		glyph.glyph_height = height
		container.add_child(glyph)
		if index < actions.size() - 1:
			var separator := Label.new()
			separator.text = ControlLesson.separator(id, index)
			separator.add_theme_font_size_override("font_size", 15)
			container.add_child(separator)

func _draw_table() -> void:
	_clear($List/Controls/Rows)
	var names: Dictionary = {&"walk":"Caminar", &"jump":"Saltar", &"crouch":"Agacharse / gatear", &"attack":"Atacar", &"heal":"Curarse", &"interact":"Interactuar", &"dialogue":"Avanzar diálogo", &"ladder":"Escalar y salir", &"swim":"Nadar / salir del agua", &"double_jump":"Doble salto"}
	for id: StringName in _ids:
		var panel := PanelContainer.new()
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 18)
		panel.add_child(row)
		var label := Label.new()
		label.text = names.get(id, ControlLesson.get_lesson(id).title)
		label.custom_minimum_size.x = 208
		label.add_theme_font_size_override("font_size", 17)
		row.add_child(label)
		var mapping := HBoxContainer.new()
		mapping.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mapping.alignment = BoxContainer.ALIGNMENT_END
		mapping.add_theme_constant_override("separation", 6)
		row.add_child(mapping)
		$List/Controls/Rows.add_child(panel)
		_draw_keys(mapping, id, 34)
		# A neutral row has no modal/card border or shadow.
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.055, 0.065, 0.056, 0.9)
		style.set_content_margin_all(10)
		style.set_corner_radius_all(3)
		panel.add_theme_stylebox_override("panel", style)

func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed or event.echo: return
	if event.keycode not in [KEY_PAGEUP, KEY_PAGEDOWN]: return
	var scroll: ScrollContainer = $List/Tutorials/DetailScroll if _tutorials else $List/Controls
	scroll.scroll_vertical += -240 if event.keycode == KEY_PAGEUP else 240
	get_viewport().set_input_as_handled()
