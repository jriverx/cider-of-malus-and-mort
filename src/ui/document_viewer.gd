class_name DocumentViewer
extends Control
## A bounded image canvas, independent of focus navigation and scroll containers.
signal back_requested
@export_range(3, 12, 1) var maximum_loaded_tiles: int = 8
@export_range(0.5, 4.0, 0.1) var trigger_zoom_speed: float = 2.0
@export_range(200, 1600, 10) var pan_speed: float = 650.0
@onready var title_label: Label = $Margin/List/Header/Title
@onready var hints: MenuHints = $Margin/List/Hints
@onready var back_button: Button = hints.get_action_button(&"back")
@onready var previous: Button = hints.get_action_button(&"previous")
@onready var next: Button = hints.get_action_button(&"next")
@onready var page_label: Label = $Margin/List/Header/Page
@onready var minus: Button = hints.get_action_button(&"zoom_out")
@onready var plus: Button = hints.get_action_button(&"zoom_in")
@onready var zoom_label: Label = $Margin/List/Header/Zoom
@onready var fit: Button = hints.get_action_button(&"fit")
@onready var actual: Button = hints.get_action_button(&"actual")
@onready var canvas: Control = $Margin/List/Canvas
@onready var stage: Control = $Margin/List/Canvas/Stage
@onready var overview: TextureRect = $Margin/List/Canvas/Stage/Overview
@onready var vertical_scroll: VScrollBar = $Margin/List/Canvas/VerticalScroll
@onready var status: Label = $Margin/List/Status
var document: ExtraDocument
var page_index: int = 0
var zoom: float = 1.0
var _images: Array[Dictionary] = []
var _page: ExtraPage
var _crop := Rect2()
var _pan := Vector2.ZERO
var _fitted: bool = true
var _tiles: Array[TextureRect] = []
var _rects: Array[Rect2i] = []
var _loaded: Dictionary = {}
var _pending: Dictionary = {}
var _failed: Dictionary = {}
var _wanted: Array[String] = []
var _axes: Dictionary = {}
var _directions: Dictionary = {}
var _device: int = -1
var _dragging: bool = false
var _last_mouse := Vector2.ZERO

func _ready() -> void:
	hints.action_requested.connect(_footer_action)
	canvas.resized.connect(_resize_canvas)
	vertical_scroll.value_changed.connect(_scroll_vertical)
	ControlScheme.device_changed.connect(_device_changed)
	Input.joy_connection_changed.connect(_pad_connection_changed)
	get_window().focus_exited.connect(_clear_input)

func _footer_action(action: StringName) -> void:
	match action:
		&"previous": set_page(page_index - 1)
		&"next": set_page(page_index + 1)
		&"zoom_out": set_zoom(zoom / 1.25)
		&"zoom_in": set_zoom(zoom * 1.25)
		&"fit": fit_image()
		&"actual": set_zoom(1.0)
		&"back": back_requested.emit()

func _device_changed() -> void:
	_clear_input()

func open_document(value: ExtraDocument) -> void:
	document = value
	_images.clear()
	_clear_input()
	# A page stays continuous even when its source is stored in many tiles.
	# Only visible tiles are loaded; panning must reach the original page edges.
	for source_index: int in value.pages.size():
		var page: ExtraPage = value.pages[source_index]
		_images.append({"source": source_index, "crop": Rect2(Vector2.ZERO, Vector2(page.pixel_size))})
	show()
	if _images.is_empty():
		status.text = "Esta colección no contiene imágenes"
		_sync_controls()
	else: set_page(0)
	fit.grab_focus.call_deferred()

func close_document() -> void:
	hide()
	document = null
	_page = null
	_clear_image()
	_clear_input()
	_images.clear()
	status.text = ""

func _clear_input() -> void:
	_axes.clear()
	_directions.clear()
	_device = -1
	_dragging = false

func _pad_connection_changed(device: int, connected: bool) -> void:
	if not connected and device == _device: _clear_input()

func _clear_image() -> void:
	for tile: TextureRect in _tiles:
		tile.texture = null
		tile.queue_free()
	_tiles.clear()
	_rects.clear()
	_loaded.clear()
	_wanted.clear()
	_failed.clear()
	overview.texture = null
	vertical_scroll.hide()

func set_page(index: int) -> void:
	if document == null or index < 0 or index >= _images.size(): return
	page_index = index
	_clear_image()
	_page = document.pages[_images[index].source]
	_crop = _images[index].crop
	title_label.text = document.title
	if not _page.title.is_empty() and _page.title != document.title:
		title_label.text += " · " + _page.title.replace("Página ", "Lámina ")
	if not _page.overview_path.is_empty(): overview.texture = load(_page.overview_path) as Texture2D
	overview.position = -_crop.position
	overview.size = Vector2(_page.pixel_size)
	stage.size = _crop.size
	var top: int = 0
	for i: int in _page.tiles.size():
		var tile := TextureRect.new()
		tile.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tile.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.add_child(tile)
		_tiles.append(tile)
		var height: int = _page.tile_heights[i] if i < _page.tile_heights.size() else mini(2048, _page.pixel_size.y - top)
		var rect := _page.tile_rects[i] if i < _page.tile_rects.size() else Rect2i(0, top, _page.pixel_size.x, height)
		_rects.append(rect)
		tile.position = Vector2(rect.position) - _crop.position
		tile.size = Vector2(rect.size)
		top += height
	fit_image()

func _fit_scale() -> float:
	var available: Vector2 = (canvas.size - Vector2(32, 32)).max(Vector2.ONE)
	# Tall storyboards open at a readable width, starting at the top, rather
	# than shrinking an entire multi-metre sheet into the height of the window.
	if _crop.size.y > _crop.size.x * 2.0: return available.x / maxf(1.0, _crop.size.x)
	return minf(available.x / maxf(1.0, _crop.size.x), available.y / maxf(1.0, _crop.size.y))

func _maximum_zoom() -> float:
	# Small sprites can already exceed 300% when fitted. They must still zoom
	# beyond the fitted view, just like the gallery preview.
	return maxf(3.0, _fit_scale() * 4.0)

func fit_image() -> void:
	if _page == null: return
	_fitted = true
	zoom = _fit_scale()
	_pan = (canvas.size - _crop.size * zoom) * 0.5
	if _crop.size.y * zoom > canvas.size.y: _pan.y = 0.0
	_present()
	_sync_controls()

func set_zoom(value: float, anchor: Vector2 = Vector2.INF) -> void:
	if _page == null: return
	if anchor == Vector2.INF: anchor = canvas.size * 0.5
	var point: Vector2 = (anchor - _pan) / zoom
	zoom = clampf(value, _fit_scale() * 0.5, _maximum_zoom())
	_pan = anchor - point * zoom
	_fitted = false
	_present()
	_sync_controls()

func _present() -> void:
	var drawn: Vector2 = _crop.size * zoom
	for axis: int in 2:
		_pan[axis] = (canvas.size[axis] - drawn[axis]) * 0.5 if drawn[axis] <= canvas.size[axis] else clampf(_pan[axis], canvas.size[axis] - drawn[axis], 0.0)
	stage.scale = Vector2(zoom, zoom)
	stage.position = _pan
	vertical_scroll.visible = drawn.y > canvas.size.y + 0.5
	vertical_scroll.max_value = maxf(canvas.size.y, drawn.y)
	vertical_scroll.page = canvas.size.y
	vertical_scroll.set_value_no_signal(-_pan.y)

func _scroll_vertical(value: float) -> void:
	_pan.y = -value
	_fitted = false
	_present()

func _resize_canvas() -> void:
	if _page == null: return
	if _fitted: fit_image()
	else: _present()

func _sync_controls() -> void:
	var count: int = _images.size()
	page_label.text = "Imagen %d / %d" % [page_index + 1 if count > 0 else 0, count]
	zoom_label.text = "%d %%" % roundi(zoom * 100)
	hints.set_action_disabled(&"previous", page_index <= 0 or count == 0)
	hints.set_action_disabled(&"next", page_index >= count - 1)
	hints.set_action_disabled(&"zoom_out", count == 0 or zoom <= _fit_scale() * 0.501)
	hints.set_action_disabled(&"zoom_in", count == 0 or zoom >= _maximum_zoom() - 0.001)
	hints.set_action_disabled(&"fit", count == 0)
	hints.set_action_disabled(&"actual", count == 0)

func _process(delta: float) -> void:
	_poll_tiles()
	if not is_visible_in_tree() or _page == null: return
	if ControlScheme.using_gamepad and _device == ControlScheme.active_device and Input.get_connected_joypads().has(_device):
		for axis: int in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
			_axes[axis] = Input.get_joy_axis(_device, axis)
	var zoom_direction: float = _trigger(JOY_AXIS_TRIGGER_RIGHT) - _trigger(JOY_AXIS_TRIGGER_LEFT)
	if absf(zoom_direction) > 0.001: set_zoom(zoom * exp(zoom_direction * trigger_zoom_speed * delta))
	var movement := Vector2(_axis(JOY_AXIS_LEFT_X), _axis(JOY_AXIS_LEFT_Y))
	movement += Vector2(float(_directions.get(KEY_RIGHT, false)) - float(_directions.get(KEY_LEFT, false)), float(_directions.get(KEY_DOWN, false)) - float(_directions.get(KEY_UP, false)))
	if movement.length_squared() > 0.001:
		_pan -= movement.limit_length() * pan_speed * delta
		_fitted = false
		_present()
	_update_tiles()

func _axis(axis: int) -> float:
	var value: float = _axes.get(axis, 0.0)
	return signf(value) * maxf(0.0, (absf(value) - 0.18) / 0.82)

func _trigger(axis: int) -> float:
	return clampf((_axes.get(axis, 0.0) - 0.12) / 0.88, 0.0, 1.0)

func _update_tiles() -> void:
	var visible_rect := Rect2(-_pan / zoom + _crop.position, canvas.size / zoom).intersection(_crop)
	var candidates: Array[int] = []
	for i: int in _rects.size():
		if Rect2(_rects[i]).intersects(visible_rect.grow(160.0)): candidates.append(i)
	candidates.sort_custom(func(a: int, b: int): return Vector2(_rects[a].get_center()).distance_squared_to(visible_rect.get_center()) < Vector2(_rects[b].get_center()).distance_squared_to(visible_rect.get_center()))
	if candidates.size() > maximum_loaded_tiles: candidates.resize(maximum_loaded_tiles)
	_wanted.clear()
	for i: int in candidates: _wanted.append(_page.tiles[i])
	for path: String in _loaded.keys():
		if path not in _wanted: _loaded.erase(path)
	var loading: bool = false
	for i: int in _tiles.size():
		var path: String = _page.tiles[i]
		_tiles[i].texture = _loaded.get(path) as Texture2D
		if path not in _wanted or _failed.has(path) or _loaded.has(path): continue
		loading = true
		if not _pending.has(path) and _pending.size() < maximum_loaded_tiles:
			if ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path, "Texture2D") == OK: _pending[path] = true
			else: _failed[path] = true
	status.text = "No se pudo cargar esta imagen" if not _failed.is_empty() else ("Cargando imagen…" if loading else "")

func _poll_tiles() -> void:
	for path: String in _pending.keys():
		var state: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(path)
		if state == ResourceLoader.THREAD_LOAD_LOADED:
			var texture: Texture2D = ResourceLoader.load_threaded_get(path) as Texture2D
			_pending.erase(path)
			if path in _wanted and texture != null: _loaded[path] = texture
		elif state in [ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE]:
			_pending.erase(path)
			_failed[path] = true

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or document == null: return
	ControlScheme.observe_input(event)
	if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		if not ControlScheme.using_gamepad or event.device != ControlScheme.active_device: return
		if _device != event.device: _axes.clear()
		_device = event.device
		_axes[event.axis] = event.axis_value
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton:
		if not ControlScheme.using_gamepad or event.device != ControlScheme.active_device: return
		var directions: Dictionary = {JOY_BUTTON_DPAD_LEFT: KEY_LEFT, JOY_BUTTON_DPAD_RIGHT: KEY_RIGHT, JOY_BUTTON_DPAD_UP: KEY_UP, JOY_BUTTON_DPAD_DOWN: KEY_DOWN}
		if directions.has(event.button_index):
			_directions[directions[event.button_index]] = event.pressed
			get_viewport().set_input_as_handled()
		elif event.pressed:
			match event.button_index:
				JOY_BUTTON_LEFT_SHOULDER: set_page(page_index - 1)
				JOY_BUTTON_RIGHT_SHOULDER: set_page(page_index + 1)
				JOY_BUTTON_A:
					var focused: Control = get_viewport().gui_get_focus_owner()
					if focused is Button and not focused.disabled and hints.is_ancestor_of(focused): focused.pressed.emit()
					else: fit_image()
				JOY_BUTTON_X: set_zoom(1.0)
				JOY_BUTTON_B: back_requested.emit()
				_: return
			get_viewport().set_input_as_handled()
	elif event is InputEventKey:
		if event.keycode in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
			_directions[event.keycode] = event.pressed
			get_viewport().set_input_as_handled()
		elif event.pressed and not event.echo:
			match event.keycode:
				KEY_PAGEUP: set_page(page_index - 1)
				KEY_PAGEDOWN: set_page(page_index + 1)
				KEY_HOME: fit_image()
				KEY_1: set_zoom(1.0)
				KEY_ESCAPE: back_requested.emit()
				_: return
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		if vertical_scroll.visible and vertical_scroll.get_global_rect().has_point(event.position): return
		var point: Vector2 = canvas.get_global_transform_with_canvas().affine_inverse() * event.position
		if event.pressed and Rect2(Vector2.ZERO, canvas.size).has_point(point):
			if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				set_zoom(zoom * (1.2 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.2), point)
				get_viewport().set_input_as_handled()
			elif event.button_index == MOUSE_BUTTON_LEFT:
				_dragging = true
				_last_mouse = point
		elif not event.pressed and event.button_index == MOUSE_BUTTON_LEFT: _dragging = false
	elif event is InputEventMouseMotion and _dragging:
		var point: Vector2 = canvas.get_global_transform_with_canvas().affine_inverse() * event.position
		_pan += point - _last_mouse
		_fitted = false
		_last_mouse = point
		_present()
		get_viewport().set_input_as_handled()

func _exit_tree() -> void:
	for path: String in _pending: ResourceLoader.load_threaded_get(path)
	_pending.clear()
	_loaded.clear()
