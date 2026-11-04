class_name BurrowGate
extends StaticBody2D

signal opened
signal closed

@export_range(0.05, 5, 0.05) var opening_duration: float = 0.45
@export_range(0.05, 5, 0.05) var closing_duration: float = 0.45
@export_range(1, 300, 1) var interaction_distance: float = 96.0
@export_enum("royal", "wood") var sound_profile: String = "royal"

@onready var animation: AnimationPlayer = $AnimationPlayer
@onready var collision: CollisionShape2D = $Collision

var is_open: bool = false
var opening: bool = false
var closing: bool = false
var locked: bool = false

func _ready() -> void:
	animation.animation_finished.connect(_on_animation_finished)

func open() -> void:
	if is_open or opening or locked:
		return
	closing = false
	opening = true
	GameAudio.play_effect(&"wood_gate" if sound_profile == "wood" else &"royal_gate")
	var clip: Animation = animation.get_animation(&"open")
	animation.play(&"open", -1, clip.length / opening_duration)

func close(immediate: bool = false) -> void:
	if immediate:
		set_open_state(false)
		return
	if closing or (not is_open and not opening):
		return
	opening = false
	closing = true
	GameAudio.play_effect(&"gate_close")
	is_open = false
	collision.set_deferred("disabled", false)
	if animation.has_animation(&"close"):
		var clip: Animation = animation.get_animation(&"close")
		animation.play(&"close", -1, clip.length / closing_duration)
	else:
		var clip: Animation = animation.get_animation(&"open")
		animation.play(&"open", -1, -clip.length / closing_duration, true)
	animation.advance(0)

func set_open_state(value: bool) -> void:
	animation.stop()
	animation.play(&"open")
	animation.seek(animation.get_animation(&"open").length if value else 0.0, true)
	animation.pause()
	is_open = value
	opening = false
	closing = false
	collision.set_deferred("disabled", value)

func _on_animation_finished(name: StringName) -> void:
	if name not in [&"open", &"close"]:
		return
	if closing:
		closing = false
		closed.emit()
		return
	if is_open:
		return
	collision.set_deferred("disabled", true)
	opening = false
	is_open = true
	opened.emit()
