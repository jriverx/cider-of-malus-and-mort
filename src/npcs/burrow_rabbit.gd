class_name BurrowRabbit
extends Node2D

signal conversation_completed

@export_range(1, 300, 1) var interaction_distance: float = 96.0
@export_range(0.1, 5, 0.05) var greeting_duration: float = 1.2
@export_multiline var messages: Array[String] = [
	"Bienvenida, Elizabeth. Puedo abrirte el paso a la madriguera.",
	"Busca la llave en el refugio de la galería izquierda. La necesitarás para llegar a los aposentos del rey."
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

func interact(player: Elizabeth) -> void:
	if messages.is_empty():
		return
	if not talking:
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
			if not completed:
				completed = true
				conversation_completed.emit()
			return
	text.text = messages[_message_index]
	dialogue.show()

func _physics_process(_delta: float) -> void:
	if talking and (not is_visible_in_tree() or not is_instance_valid(_player) or _player.dead or _player.global_position.distance_to(global_position) > interaction_distance):
		cancel_dialogue()

func cancel_dialogue() -> void:
	talking = false
	_message_index = -1
	_player = null
	dialogue.hide()
	_show_idle()

func _on_animation_finished() -> void:
	if art.animation == &"greet":
		_show_idle()

func _show_idle() -> void:
	art.stop()
	art.animation = &"idle"
	art.frame = 0
