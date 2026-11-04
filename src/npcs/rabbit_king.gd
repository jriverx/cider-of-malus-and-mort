@tool
class_name LiberatedRabbitKing
extends Node2D

signal appeared
signal dialogue_finished

@export_multiline var gratitude: String = "Gracias, Elizabeth. Me has liberado de la Oscuridad.\nLa madriguera vuelve a tener esperanza."
@export_range(1, 300, 1) var interaction_distance: float = 96.0
@export_range(0.1, 20, 0.1) var dialogue_duration: float = 4.0
@export_range(0.1, 5, 0.05) var appearance_duration: float = 1.0
@export_range(0.1, 5, 0.05) var talk_duration: float = 1.2
@export var external_interaction: bool = false
@export var skip_appearance: bool = false
@export_multiline var messages: Array[String] = []
@export var artwork_scale: float = 0.45:
	set(value):
		artwork_scale = maxf(0.05, value)
		if is_node_ready(): art.scale = Vector2.ONE * artwork_scale
@onready var art: AnimatedSprite2D = $Art
@onready var dialogue: Label = $Dialogue/Panel/Text
@onready var dialogue_panel: Control = $Dialogue/Panel

var player: Elizabeth
var ready_to_talk: bool = false
var _remaining: float = 0.0
var talking: bool = false
var _message_index: int = -1

func _ready() -> void:
	art.scale = Vector2.ONE * artwork_scale
	if Engine.is_editor_hint(): return
	if player == null and get_tree().current_scene != null:
		player = get_tree().current_scene.find_child("Elizabeth", true, false) as Elizabeth
	art.animation_finished.connect(_on_animation_finished)
	if skip_appearance:
		ready_to_talk = true
		_resume_idle()
	else:
		_play_timed(&"appear", appearance_duration)

func _process(delta: float) -> void:
	if Engine.is_editor_hint(): return
	if not ready_to_talk:
		return
	var nearby: bool = is_instance_valid(player) and not player.dead and not player.is_stunned() and not player._is_hurt() and player.controls_enabled and global_position.distance_to(player.global_position) <= interaction_distance
	if not nearby:
		_close_dialogue()
		return
	if not external_interaction and Input.is_action_just_pressed(ControlScheme.interaction_action(player)):
		interact(player)
	if not messages.is_empty(): return
	_remaining = maxf(0.0, _remaining - delta)
	if _remaining <= 0: _close_dialogue()

func interact(hero: Elizabeth) -> void:
	if not ready_to_talk or hero.dead: return
	player = hero
	if messages.is_empty():
		if _remaining > 0: _close_dialogue()
		else:
			if not hero.begin_dialogue(self): return
			_remaining = dialogue_duration
			dialogue.text = gratitude
			dialogue_panel.show()
			_play_timed(&"talk", talk_duration)
		return
	if not talking:
		if not hero.begin_dialogue(self): return
		talking = true
		_message_index = 0
		_play_timed(&"talk", talk_duration)
	else:
		_message_index += 1
		if _message_index >= messages.size():
			_close_dialogue()
			dialogue_finished.emit()
			return
	dialogue.text = messages[_message_index]
	dialogue_panel.show()

func _close_dialogue() -> void:
	if is_instance_valid(player): player.end_dialogue(self)
	var was_open: bool = _remaining > 0.0 or dialogue_panel.visible
	_remaining = 0.0
	talking = false
	_message_index = -1
	dialogue_panel.hide()
	if was_open or art.animation != &"idle": _resume_idle()

func _exit_tree() -> void:
	if not Engine.is_editor_hint() and is_instance_valid(player): player.end_dialogue(self)


func _play_timed(clip: StringName, duration: float) -> void:
	var units: float = 0.0
	for frame: int in art.sprite_frames.get_frame_count(clip):
		units += art.sprite_frames.get_frame_duration(clip, frame)
	art.stop()
	art.speed_scale = units / art.sprite_frames.get_animation_speed(clip) / duration
	art.play(clip)


func _resume_idle() -> void:
	art.stop()
	art.speed_scale = 1.0
	art.play(&"idle")


func _on_animation_finished() -> void:
	if art.animation == &"appear" and not ready_to_talk:
		ready_to_talk = true
		_resume_idle()
		appeared.emit()
	elif art.animation == &"talk":
		if (_remaining > 0.0 or talking) and dialogue_panel.visible:
			art.stop()
			art.animation = &"idle"
			art.frame = 0
			art.speed_scale = 1.0
		else:
			_resume_idle()
