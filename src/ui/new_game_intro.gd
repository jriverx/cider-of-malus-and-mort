extends Control

signal completed

const HOLD_SECONDS := 1.2

@onready var video: VideoStreamPlayer = $Screen/Video
@onready var hold_progress: ProgressBar = $Panel/Skip/Progress
var _held := 0.0
var _jump_released := false
var _finishing := false

func _ready() -> void:
	video.finished.connect(_finish)
	video.play()

func _process(delta: float) -> void:
	if _finishing: return
	if not Input.is_action_pressed(&"jump"):
		_jump_released = true
		_held = 0.0
	elif _jump_released:
		_held += delta
	hold_progress.value = _held / HOLD_SECONDS
	if _held >= HOLD_SECONDS: _finish()

func _input(event: InputEvent) -> void:
	if event.is_action(&"jump") or event.is_action(&"ui_accept"):
		ControlScheme.observe_input(event)
		get_viewport().set_input_as_handled()

func _finish() -> void:
	if _finishing: return
	_finishing = true
	# Wait for release before giving the level selector focus.
	video.stop()
	while Input.is_action_pressed(&"jump") or Input.is_action_pressed(&"ui_accept"):
		await get_tree().process_frame
	await get_tree().process_frame
	hide()
	completed.emit()
	queue_free()
