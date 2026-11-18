class_name EdenAudience
extends CanvasLayer
signal finished
@export_multiline var messages: Array[String] = []
@export_range(0.1, 1.0, 0.05) var minimum_exposure: float = 0.3
var talking: bool = false
var _hero: Elizabeth
var _index: int = 0
var _elapsed: float = 0
var _released: bool = false

func _ready() -> void:
	hide()

func begin(hero: Elizabeth) -> void:
	if talking or messages.is_empty() or not hero.begin_dialogue(self): return
	_hero = hero
	_hero.set_dialogue_pose(&"look_up")
	_index = 0
	talking = true
	show()
	_show_message()

func _process(delta: float) -> void:
	if not talking: return
	_elapsed += delta
	if not Input.is_action_pressed(&"interact") and not Input.is_action_pressed(&"ui_accept") and not Input.is_action_pressed(&"dialogue_advance"):
		_released = true

func _unhandled_input(event: InputEvent) -> void:
	if not talking or get_tree().paused: return
	if event.is_action_pressed(&"interact") or event.is_action_pressed(&"dialogue_advance") or event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		if not event.is_echo(): advance()

func advance() -> void:
	if not talking or not _released or _elapsed < minimum_exposure or get_tree().paused: return
	_index += 1
	if _index < messages.size():
		_show_message()
		return
	cancel()
	finished.emit()

func _show_message() -> void:
	_elapsed = 0
	_released = false
	$Panel/Text.text = ControlScheme.format_text(messages[_index])

func cancel() -> void:
	talking = false
	hide()
	if is_instance_valid(_hero): _hero.end_dialogue(self)

func _exit_tree() -> void:
	cancel()
