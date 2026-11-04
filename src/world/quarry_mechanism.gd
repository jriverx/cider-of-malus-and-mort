@tool
class_name QuarryMechanism
extends Node2D

signal activated(mechanism_id: StringName)
@export var mechanism_id: StringName
@export var interaction_enabled: bool = true
@export_range(16,256,1) var interaction_distance: float = 96.0
@onready var timeline: AnimationPlayer = $AnimationPlayer
var active: bool = false

func interact(_player: Elizabeth) -> bool:
	if active or not interaction_enabled or _player.dead or not _player.controls_enabled or _player.is_in_dialogue(): return false
	active = true
	GameAudio.play_effect(&"royal_gate", self)
	timeline.play(&"activate")
	activated.emit(mechanism_id)
	return true

func set_active(value: bool) -> void:
	active = value
	if value:
		timeline.play(&"activate")
		timeline.pause()
		timeline.seek(timeline.get_animation(&"activate").length,true)
