class_name BurrowRabbit
extends Node2D

signal conversation_completed
signal message_shown(index: int)

@export_range(1, 300, 1) var interaction_distance: float = 96.0
@export_range(0.1, 5, 0.05) var greeting_duration: float = 1.2
@export var repeatable_conversations: bool = false
@export_multiline var messages: Array[String] = [
	"¿Buscas a alguien? No solemos recibir visitas por aquí."
]

@onready var art: AnimatedSprite2D = $Visual/Art
@onready var dialogue: PanelContainer = $Dialogue/Panel
@onready var text: Label = $Dialogue/Panel/Text

var talking: bool = false
var completed: bool = false
var _message_index: int = -1
var _player: Elizabeth

func _ready() -> void:
	art.animation_finished.connect(_on_animation_finished)
	ControlScheme.device_changed.connect(_refresh_text)

func _refresh_text() -> void:
	if talking and _message_index >= 0 and _message_index < messages.size(): text.text = ControlScheme.format_text(messages[_message_index])

func interact(player: Elizabeth) -> void:
	if messages.is_empty():
		return
	if not talking:
		if not player.begin_dialogue(self): return
		_player = player
		talking = true
		_message_index = 0
		var frames: SpriteFrames = art.sprite_frames
		var exposure: float = 0.0
		for i: int in frames.get_frame_count(&"greet"):
			exposure += frames.get_frame_duration(&"greet", i)
		art.play(&"greet", exposure / frames.get_animation_speed(&"greet") / greeting_duration)
	else:
		_message_index += 1
		if _message_index >= messages.size():
			cancel_dialogue()
			if not completed or repeatable_conversations:
				completed = true
				conversation_completed.emit()
			return
	_refresh_text()
	dialogue.show()
	message_shown.emit(_message_index)

func _physics_process(_delta: float) -> void:
	if talking and (not is_visible_in_tree() or not is_instance_valid(_player) or _player.dead or _player.is_stunned() or _player._is_hurt() or not _player.controls_enabled or not _player.is_in_dialogue() or _player.global_position.distance_to(global_position) > interaction_distance):
		cancel_dialogue()

func cancel_dialogue() -> void:
	if is_instance_valid(_player): _player.end_dialogue(self)
	talking = false
	_message_index = -1
	_player = null
	dialogue.hide()
	_show_idle()

func _exit_tree() -> void:
	if is_instance_valid(_player): _player.end_dialogue(self)

func _on_animation_finished() -> void:
	if art.animation == &"greet":
		_show_idle()

func _show_idle() -> void:
	art.stop()
	art.animation = &"idle"
	art.frame = 0
