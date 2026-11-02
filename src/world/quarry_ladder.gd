@tool
class_name QuarryLadder
extends LadderZone

@export var initially_locked: bool = false
@onready var timeline: AnimationPlayer = $AnimationPlayer
var unlocked: bool = true

func _ready() -> void:
	set_unlocked(not initially_locked)
	timeline.animation_finished.connect(_on_deployed)

func deploy() -> void:
	if unlocked: return
	unlocked = true
	timeline.play(&"deploy")

func _on_deployed(clip: StringName) -> void:
	if clip == &"deploy": collision_layer = 4

func set_unlocked(value: bool) -> void:
	unlocked = value
	collision_layer = 4 if value else 0
	timeline.play(&"deploy")
	timeline.pause()
	timeline.seek(timeline.get_animation(&"deploy").length if value else 0,true)
