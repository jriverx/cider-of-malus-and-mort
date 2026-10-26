class_name DocumentViewer
extends Control

signal back_requested
@export_range(3, 8, 1) var maximum_loaded_tiles: int = 4
@onready var title_label: Label = $Margin/List/Header/Title
@onready var back_button: Button = $Margin/List/Header/Back
@onready var previous: Button = $Margin/List/Tools/Previous
@onready var next: Button = $Margin/List/Tools/Next
@onready var page_label: Label = $Margin/List/Tools/Page
@onready var minus: Button = $Margin/List/Tools/Minus
@onready var plus: Button = $Margin/List/Tools/Plus
@onready var zoom_label: Label = $Margin/List/Tools/Zoom
@onready var fit: Button = $Margin/List/Tools/Fit
@onready var scroll: ScrollContainer = $Margin/List/Board/Scroll
@onready var surface: Control = $Margin/List/Board/Scroll/Surface
@onready var paper: ColorRect = $Margin/List/Board/Scroll/Surface/Paper
@onready var status: Label = $Margin/List/Status
var document: ExtraDocument
var page_index: int = 0
var zoom: float = 1.0
var _scale: float = 1.0
var _paper_left: float = 0.0
var _tiles: Array[TextureRect] = []
var _tops: Array[int] = []
var _loaded: Dictionary = {}
var _pending: Dictionary = {}
var _failed: Dictionary = {}
var _wanted: Array[String] = []
var _layout_needed: bool = false
var _revision: int = 0

func _ready() -> void:
	previous.pressed.connect(func(): set_page(page_index-1))
	next.pressed.connect(func(): set_page(page_index+1))
	minus.pressed.connect(func(): set_zoom(zoom-0.1))
	plus.pressed.connect(func(): set_zoom(zoom+0.1))
	fit.pressed.connect(fit_width)
	back_button.pressed.connect(func(): back_requested.emit())
	scroll.resized.connect(func(): _layout_needed = true)

func open_document(value: ExtraDocument) -> void:
	document = value
	zoom = 1.0
	title_label.text = value.title
	show()
	if value.pages.is_empty():
		status.text = "Este documento no tiene páginas disponibles"
		_sync_controls()
	else: set_page(0)
	_focus_opened.call_deferred()

func _focus_opened() -> void:
	await get_tree().process_frame
	if visible: back_button.grab_focus()

func close_document() -> void:
	hide()
	document = null
	_revision += 1
	_clear_page()
	status.text = ""

func _clear_page() -> void:
	for tile: TextureRect in _tiles:
		tile.texture = null
		tile.queue_free()
	_tiles.clear()
	_tops.clear()
	_loaded.clear()
	_wanted.clear()
	_failed.clear()
	paper.hide()

func set_page(index: int) -> void:
	if document == null or index < 0 or index >= document.pages.size(): return
	_revision += 1
	page_index = index
	_clear_page()
	var page: ExtraPage = document.pages[index]
	var top: int = 0
	for i: int in page.tiles.size():
		var tile := TextureRect.new()
		tile.name = "Block%d" % i
		tile.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tile.stretch_mode = TextureRect.STRETCH_SCALE
		tile.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		surface.add_child(tile)
		_tiles.append(tile)
		_tops.append(top)
		top += page.tile_heights[i] if i < page.tile_heights.size() else 2048
	_reflow()
	scroll.scroll_vertical = 0
	scroll.scroll_horizontal = 0
	_sync_controls()

func set_zoom(value: float) -> void:
	if document == null or document.pages.is_empty(): return
	var center := Vector2((scroll.scroll_horizontal + scroll.size.x/2-_paper_left)/_scale, (scroll.scroll_vertical+scroll.size.y/2)/_scale)
	zoom = clampf(snappedf(value,0.1),0.5,3.0)
	_revision += 1
	_reflow()
	_sync_controls()
	_restore_center(center, _revision)

func _restore_center(center: Vector2, revision: int) -> void:
	await get_tree().process_frame
	if revision != _revision or document == null: return
	scroll.scroll_vertical = roundi(center.y*_scale - scroll.size.y/2)
	scroll.scroll_horizontal = roundi(center.x*_scale+_paper_left-scroll.size.x/2)

func fit_width() -> void:
	zoom = 1.0
	_revision += 1
	_reflow()
	scroll.scroll_vertical = 0
	scroll.scroll_horizontal = 0
	_sync_controls()

func _reflow() -> void:
	_layout_needed = false
	if document == null or document.pages.is_empty(): return
	var page: ExtraPage = document.pages[page_index]
	var width: float = maxf(1,scroll.size.x-scroll.get_v_scroll_bar().size.x-8)
	_scale = width / maxf(1,page.pixel_size.x) * zoom
	var rendered := Vector2(page.pixel_size)*_scale
	var surface_width: float = maxf(width,rendered.x)
	_paper_left = (surface_width-rendered.x)/2
	surface.custom_minimum_size = Vector2(surface_width,rendered.y)
	surface.size = surface.custom_minimum_size
	scroll.get_v_scroll_bar().max_value = rendered.y
	scroll.get_h_scroll_bar().max_value = surface_width
	# Refresh the range after the container has resized the page, including
	# when switching from a short PDF page to a much longer storyboard.
	scroll.queue_sort.call_deferred()
	paper.position = Vector2(_paper_left,0)
	paper.size = rendered
	paper.show()
	for i: int in _tiles.size():
		var height: int = page.tile_heights[i] if i < page.tile_heights.size() else 2048
		_tiles[i].position = Vector2(_paper_left,_tops[i]*_scale)
		_tiles[i].size = Vector2(rendered.x,height*_scale)

func _sync_controls() -> void:
	var count: int = document.pages.size() if document != null else 0
	page_label.text = "%d / %d" % [page_index+1 if count>0 else 0,count]
	zoom_label.text = "%d %%" % roundi(zoom*100)
	previous.disabled = page_index <= 0 or count==0
	next.disabled = page_index >= count-1
	minus.disabled = zoom <= 0.501 or count==0
	plus.disabled = zoom >= 2.999 or count==0
	fit.disabled = count==0
	var available: Array[Button] = []
	for button: Button in [previous,next,minus,plus,fit,back_button]:
		if not button.disabled: available.append(button)
	for i: int in available.size():
		var before: NodePath = available[i].get_path_to(available[(i-1+available.size())%available.size()])
		var after: NodePath = available[i].get_path_to(available[(i+1)%available.size()])
		available[i].focus_next = after
		available[i].focus_previous = before
		available[i].focus_neighbor_left = before
		available[i].focus_neighbor_right = after
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused == null or (focused is BaseButton and focused.disabled): back_button.grab_focus()

func _process(_delta: float) -> void:
	_poll_tiles()
	if not visible or document == null or document.pages.is_empty(): return
	if _layout_needed: _reflow()
	# This virtual canvas has no minimum-size children. Keep both scroll ranges
	# in sync even when a container layout still holds the previous page size.
	scroll.get_v_scroll_bar().max_value = maxf(surface.custom_minimum_size.y, scroll.size.y)
	scroll.get_h_scroll_bar().max_value = maxf(surface.custom_minimum_size.x, scroll.size.x-scroll.get_v_scroll_bar().size.x)
	_update_visible_tiles()

func _update_visible_tiles() -> void:
	var page: ExtraPage = document.pages[page_index]
	var top: float = scroll.scroll_vertical
	var bottom: float = top+scroll.size.y
	var indices: Array[int] = []
	for i: int in _tiles.size():
		if _tiles[i].position.y <= bottom and _tiles[i].get_rect().end.y >= top: indices.append(i)
	if not indices.is_empty():
		var first: int = indices[0]
		var last: int = indices[-1]
		if first>0 and indices.size()<maximum_loaded_tiles: indices.append(first-1)
		if last+1<_tiles.size() and indices.size()<maximum_loaded_tiles: indices.append(last+1)
	_wanted.clear()
	for i: int in indices: _wanted.append(page.tiles[i])
	for path: String in _loaded.keys():
		if path not in _wanted: _loaded.erase(path)
	var loading: bool = false
	var missing: bool = false
	for i: int in _tiles.size():
		var path: String = page.tiles[i]
		_tiles[i].texture = _loaded.get(path) as Texture2D
		if path not in _wanted: continue
		if _failed.has(path): missing = true; continue
		if _loaded.has(path): continue
		loading = true
		if not _pending.has(path) and _pending.size()<maximum_loaded_tiles:
			if ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path,"Texture2D")==OK: _pending[path]=true
			else: _failed[path]=true
	status.text = "No se pudo cargar esta página" if missing else ("Cargando página…" if loading else "")

func _poll_tiles() -> void:
	for path: String in _pending.keys():
		var state: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(path)
		if state == ResourceLoader.THREAD_LOAD_LOADED:
			var texture: Texture2D = ResourceLoader.load_threaded_get(path) as Texture2D
			_pending.erase(path)
			if path in _wanted and texture != null: _loaded[path]=texture
		elif state in [ResourceLoader.THREAD_LOAD_FAILED,ResourceLoader.THREAD_LOAD_INVALID_RESOURCE]:
			_pending.erase(path)
			_failed[path]=true

func _input(event: InputEvent) -> void:
	if not visible or document == null: return
	if event is InputEventMouseButton and event.pressed and event.ctrl_pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		get_viewport().set_input_as_handled()
		set_zoom(zoom+(0.1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -0.1))

func _unhandled_input(event: InputEvent) -> void:
	if not visible or document == null or not event is InputEventKey or not event.pressed: return
	var key: Key = event.keycode if event.keycode != KEY_NONE else event.physical_keycode
	if key in [KEY_PAGEUP,KEY_PAGEDOWN]:
		get_viewport().set_input_as_handled()
		set_page(page_index+(-1 if key==KEY_PAGEUP else 1))

func _exit_tree() -> void:
	for path: String in _pending: ResourceLoader.load_threaded_get(path)
	_pending.clear()
	_loaded.clear()
