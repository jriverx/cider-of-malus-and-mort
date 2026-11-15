class_name LoreReader
extends CanvasLayer

signal closed
signal reading_opened
@onready var panel: Control = $Overlay
var opened: bool = false
var _armed: bool = false
var _closing: bool = false
var _was_paused: bool = false

func _ready() -> void:
	ControlScheme.device_changed.connect(_refresh_close)
	_refresh_close()

func _refresh_close() -> void:
	$Overlay/Center/Panel/List/Close.text = "%s / %s · Cerrar" % [ControlScheme.glyph(&"interact"), ControlScheme.glyph(&"ui_back")]

func open(title: String, body: String) -> void:
	if opened: return
	_was_paused = get_tree().paused
	opened = true
	_armed = false
	$Overlay/Center/Panel/List/Title.text = title
	$Overlay/Center/Panel/List/Text.text = body
	panel.show()
	get_tree().root.set_meta("lore_reader_open", true)
	# Music opts out before the world's pause notification arrives.
	reading_opened.emit()
	get_tree().paused = true

func _process(_delta: float) -> void:
	if opened and not Input.is_action_pressed("interact"): _armed = true

func _input(event: InputEvent) -> void:
	if not opened: return
	ControlScheme.observe_input(event)
	if event.is_action_pressed("ui_cancel") or (event.is_action_pressed("interact") and _armed):
		get_viewport().set_input_as_handled()
		if not event.is_echo(): close()

func close() -> void:
	if not opened or _closing: return
	_closing = true
	while Input.is_action_pressed("interact") or Input.is_action_pressed("ui_cancel") or Input.is_action_pressed("jump") or Input.is_action_pressed("attack"):
		await get_tree().process_frame
	await get_tree().process_frame
	panel.hide()
	opened = false
	_closing = false
	get_tree().root.set_meta("lore_reader_open", false)
	get_tree().paused = _was_paused
	get_viewport().gui_release_focus()
	closed.emit()

func _exit_tree() -> void:
	if opened:
		get_tree().root.set_meta("lore_reader_open", false)
		get_tree().paused = _was_paused
