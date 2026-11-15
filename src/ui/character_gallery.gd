class_name CharacterGallery
extends Control

signal inspect_requested(index: int)
@export var card_scene: PackedScene
@export var characters: Array[ExtraCharacter] = []
@onready var grid: GridContainer = $Row/List/Grid
@onready var title_label: Label = $Row/Preview/Heading/Title
@onready var status: Label = $Row/Preview/Status
@onready var canvas: Control = $Row/Preview/Canvas
@onready var art: TextureRect = $Row/Preview/Canvas/Art
@onready var zoom_label: Label = $Row/Preview/Heading/Zoom
var minus: Button
var plus: Button
var fit: Button
var _controls: MenuHints
var _selected: int = 0
var _zoom: float = 1.0
var _pending: Dictionary = {}
var _wanted: String = ""
var _source_size := Vector2.ONE
var _pan := Vector2.ZERO
var _back_button: Button
var _axes: Dictionary = {}
var _device: int = -1
var _dragging: bool = false
var _last_mouse := Vector2.ZERO

func _ready() -> void:
	canvas.resized.connect(_resize_canvas)
	ControlScheme.device_changed.connect(_clear_input)
	visibility_changed.connect(_clear_input)
	Input.joy_connection_changed.connect(func(device: int, connected: bool):
		if not connected and device == _device: _clear_input())
	get_window().focus_exited.connect(_clear_input)

func setup(entries: Array[ExtraCharacter], controls: MenuHints) -> void:
	characters = entries
	_controls = controls
	var back_button: Button = controls.get_action_button(&"back")
	_back_button = back_button
	minus = controls.get_action_button(&"zoom_out")
	plus = controls.get_action_button(&"zoom_in")
	fit = controls.get_action_button(&"reset")
	for index: int in characters.size():
		var card: Button = card_scene.instantiate()
		grid.add_child(card)
		var entry: ExtraCharacter = characters[index]
		card.toggle_mode = true
		card.get_node("Margin/List/Name").text = entry.title
		card.get_node("Margin/List/Art").texture = load(entry.thumbnail_path) as Texture2D
		card.focus_entered.connect(select.bind(index))
		card.mouse_entered.connect(_hover.bind(index))
		card.pressed.connect(_inspect.bind(index))
	var cards: Array[Node] = grid.get_children()
	for i: int in cards.size():
		var card: Control = cards[i]
		card.focus_neighbor_left = card.get_path_to(cards[i - 1] if i % 3 > 0 else card)
		card.focus_neighbor_right = card.get_path_to(cards[i + 1] if i % 3 < 2 and i + 1 < cards.size() else minus)
		card.focus_neighbor_top = card.get_path_to(cards[i - 3] if i >= 3 else card)
		card.focus_neighbor_bottom = card.get_path_to(cards[i + 3] if i + 3 < cards.size() else back_button)
		card.focus_next = card.get_path_to(cards[i + 1] if i + 1 < cards.size() else minus)
		card.focus_previous = card.get_path_to(cards[i - 1] if i > 0 else back_button)
	var tools: Array[Button] = [minus, plus, fit]
	for i: int in tools.size():
		tools[i].focus_next = tools[i].get_path_to(tools[i + 1] if i + 1 < tools.size() else back_button)
		tools[i].focus_previous = tools[i].get_path_to(tools[i - 1] if i > 0 else cards[-1])
		tools[i].focus_neighbor_left = tools[i].focus_previous
		tools[i].focus_neighbor_right = tools[i].focus_next

func _hover(index: int) -> void:
	if is_visible_in_tree() and not ControlScheme.using_gamepad:
		(grid.get_child(index) as Control).grab_focus()

func _inspect(index: int) -> void:
	select(index)
	inspect_requested.emit(index)

func focus_first() -> void:
	if grid.get_child_count() == 0: return
	_back_button.focus_next = _back_button.get_path_to(grid.get_child(0))
	_back_button.focus_previous = _back_button.get_path_to(fit)
	_back_button.focus_neighbor_top = _back_button.get_path_to(grid.get_child(_selected))
	_back_button.focus_neighbor_left = _back_button.get_path_to(fit)
	fit.focus_neighbor_bottom = fit.get_path_to(_back_button)
	(grid.get_child(_selected) as Control).grab_focus()
	select(_selected)

func select(index: int) -> void:
	if not is_visible_in_tree() or index < 0 or index >= characters.size(): return
	for i: int in grid.get_child_count():
		(grid.get_child(i) as Button).set_pressed_no_signal(i == index)
	var entry: ExtraCharacter = characters[index]
	if _wanted == entry.texture_path: return
	_selected = index
	_wanted = entry.texture_path
	art.texture = null
	_zoom = 1.0
	title_label.text = entry.title
	status.text = "Cargando personaje…"
	if not _pending.has(_wanted):
		if ResourceLoader.load_threaded_request(_wanted, "Texture2D") == OK: _pending[_wanted] = true
		else: status.text = "No se pudo cargar el personaje"

func release_preview() -> void:
	_wanted = ""
	art.texture = null
	status.text = ""
	_clear_input()

func _clear_input() -> void:
	_axes.clear()
	_device = -1
	_dragging = false

func _process(delta: float) -> void:
	for path: String in _pending.keys():
		var state: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(path)
		if state == ResourceLoader.THREAD_LOAD_LOADED:
			var texture: Texture2D = ResourceLoader.load_threaded_get(path) as Texture2D
			_pending.erase(path)
			if path == _wanted and is_visible_in_tree() and texture != null:
				var framed := AtlasTexture.new()
				framed.atlas = texture
				framed.region = Rect2(characters[_selected].region)
				art.texture = framed
				_source_size = framed.get_size()
				status.text = ""
				reset_view()
		elif state in [ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE]:
			_pending.erase(path)
			if path == _wanted: status.text = "No se pudo cargar el personaje"
	if not is_visible_in_tree() or art.texture == null: return
	if ControlScheme.using_gamepad and _device == ControlScheme.active_device and Input.get_connected_joypads().has(_device):
		for axis: int in [JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y, JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]: _axes[axis] = Input.get_joy_axis(_device, axis)
	var zoom_direction: float = _trigger(JOY_AXIS_TRIGGER_RIGHT) - _trigger(JOY_AXIS_TRIGGER_LEFT)
	if absf(zoom_direction) > 0.001: set_zoom(_zoom * exp(zoom_direction * 1.8 * delta))
	var movement := Vector2(_axis(JOY_AXIS_RIGHT_X), _axis(JOY_AXIS_RIGHT_Y))
	if movement.length_squared() > 0.001:
		_pan -= movement.limit_length() * 520.0 * delta
		_present()

func _axis(axis: int) -> float:
	var value: float = _axes.get(axis, 0.0)
	return signf(value) * maxf(0.0, (absf(value) - 0.18) / 0.82)

func _trigger(axis: int) -> float:
	return clampf((_axes.get(axis, 0.0) - 0.12) / 0.88, 0.0, 1.0)

func _fit_scale() -> float:
	var available := (canvas.size - Vector2(24, 24)).max(Vector2.ONE)
	return minf(available.x / _source_size.x, available.y / _source_size.y)

func reset_view() -> void:
	_zoom = 1.0
	_pan = (canvas.size - _source_size * _fit_scale()) * 0.5
	_present()

func set_zoom(value: float, anchor: Vector2 = Vector2.INF) -> void:
	if art.texture == null: return
	if anchor == Vector2.INF: anchor = canvas.size * 0.5
	var old_scale: float = _fit_scale() * _zoom
	var point: Vector2 = (anchor - _pan) / old_scale
	_zoom = clampf(value, 0.5, 4.0)
	_pan = anchor - point * _fit_scale() * _zoom
	_present()

func _present() -> void:
	var drawn: Vector2 = _source_size * _fit_scale() * _zoom
	for axis: int in 2:
		_pan[axis] = (canvas.size[axis] - drawn[axis]) * 0.5 if drawn[axis] <= canvas.size[axis] else clampf(_pan[axis], canvas.size[axis] - drawn[axis], 0.0)
	art.size = drawn
	art.position = _pan
	zoom_label.text = "%d %%" % roundi(_zoom * 100)
	_controls.set_action_disabled(&"zoom_out", _zoom <= 0.501)
	_controls.set_action_disabled(&"zoom_in", _zoom >= 3.999)

func _resize_canvas() -> void:
	if art.texture == null: return
	if is_equal_approx(_zoom, 1.0): reset_view()
	else: _present()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree(): return
	ControlScheme.observe_input(event)
	if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y, JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		if not ControlScheme.using_gamepad or event.device != ControlScheme.active_device: return
		if _device != event.device: _axes.clear()
		_device = event.device
		_axes[event.axis] = event.axis_value
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_RIGHT_STICK:
		reset_view()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_HOME:
		reset_view()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var point: Vector2 = canvas.get_global_transform_with_canvas().affine_inverse() * event.position
		if event.pressed and Rect2(Vector2.ZERO, canvas.size).has_point(point):
			if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				set_zoom(_zoom * (1.2 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.2), point)
				get_viewport().set_input_as_handled()
			elif event.button_index == MOUSE_BUTTON_LEFT:
				_dragging = true
				_last_mouse = point
		elif not event.pressed and event.button_index == MOUSE_BUTTON_LEFT: _dragging = false
	elif event is InputEventMouseMotion and _dragging:
		var point: Vector2 = canvas.get_global_transform_with_canvas().affine_inverse() * event.position
		_pan += point - _last_mouse
		_last_mouse = point
		_present()
		get_viewport().set_input_as_handled()

func _exit_tree() -> void:
	for path: String in _pending: ResourceLoader.load_threaded_get(path)
	_pending.clear()
