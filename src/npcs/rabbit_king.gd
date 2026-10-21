@tool
class_name LiberatedRabbitKing
extends Node2D

signal appeared

@export_multiline var gratitude: String = "Gracias, Elizabeth. Has roto la corrupción que me aprisionaba.\nLa madriguera vuelve a tener esperanza."
@export_range(1, 300, 1) var interaction_distance: float = 96.0
@export_range(0.1, 20, 0.1) var dialogue_duration: float = 4.0
@export_range(0.1, 5, 0.05) var appearance_duration: float = 1.0
@export_range(0.1, 5, 0.05) var talk_duration: float = 1.2
@export var artwork_scale: float = 0.45:
	set(value):
		artwork_scale = maxf(0.05, value)
		if is_node_ready(): art.scale = Vector2.ONE * artwork_scale
@onready var art: AnimatedSprite2D = $Art
@onready var dialogue: Label = $Dialogue/Text

var player: Elizabeth
var ready_to_talk: bool = false
var _remaining: float = 0.0

func _ready() -> void:
	art.scale = Vector2.ONE * artwork_scale
	if Engine.is_editor_hint(): return
	if player == null and get_tree().current_scene != null:
		player = get_tree().current_scene.find_child("Elizabeth", true, false) as Elizabeth
	art.animation_finished.connect(_on_animation_finished)
	_play_timed(&"appear", appearance_duration)

func _process(delta: float) -> void:
	if Engine.is_editor_hint(): return
	if not ready_to_talk:
		return
	var nearby: bool = is_instance_valid(player) and not player.dead and global_position.distance_to(player.global_position) <= interaction_distance
	if not nearby:
		_close_dialogue()
		return
	if Input.is_action_just_pressed("interact"):
		if _remaining > 0:
			_close_dialogue()
		else:
			_remaining = dialogue_duration
			dialogue.text = gratitude
			dialogue.show()
			_play_timed(&"talk", talk_duration)
	_remaining = maxf(0.0, _remaining - delta)
	if _remaining <= 0: _close_dialogue()

func _close_dialogue() -> void:
	var was_open: bool = _remaining > 0.0 or dialogue.visible
	_remaining = 0.0
	dialogue.hide()
	if was_open or art.animation != &"idle": _resume_idle()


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
		if _remaining > 0.0 and dialogue.visible:
			art.stop()
			art.animation = &"idle"
			art.frame = 0
			art.speed_scale = 1.0
		else:
			_resume_idle()
