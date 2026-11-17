class_name EdenEpilogue
extends CanvasLayer

signal finished
@export var images: Array[Texture2D] = []
@export_multiline var passages: Array[String] = []
@export var minimum_exposure: float = 0.6
var page: int = 0
var _elapsed: float = 0
var _released: bool = false
var _open: bool = false

func _ready() -> void:
	hide()
	$Root/Footer/Continue.pressed.connect(_advance)

func open() -> void:
	if _open: return
	_open = true
	page = 0
	show()
	_show_page()

func _process(delta: float) -> void:
	if not _open: return
	_elapsed += delta
	if not Input.is_action_pressed(&"ui_accept") and not Input.is_action_pressed(&"interact"):
		_released = true

func _unhandled_input(event: InputEvent) -> void:
	if not _open or get_tree().paused: return
	if event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"interact"):
		get_viewport().set_input_as_handled()
		if not event.is_echo(): _advance()

func _advance() -> void:
	if not _open or not _released or _elapsed < minimum_exposure or get_tree().paused: return
	_released = false
	page += 1
	if page >= passages.size():
		_open = false
		hide()
		finished.emit()
		return
	_show_page()

func _show_page() -> void:
	_elapsed = 0
	_released = false
	$Root/Picture.texture = images[mini(page, images.size() - 1)] if not images.is_empty() else null
	$Root/Text.text = passages[page]
	$Root/Footer/Pages.text = "%d / %d" % [page + 1, passages.size()]
