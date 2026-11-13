@tool
class_name ChurchLatch
extends StaticBody2D
signal opened
signal closed
@export var starts_open: bool = false
@export var closing_sound: StringName = &""
@export var opening_sound: StringName = &""
@export var hide_when_open: bool = true
@onready var timeline: AnimationPlayer = $AnimationPlayer
@onready var collision: CollisionShape2D = $Collision
var is_open: bool = false
var opening: bool = false
var closing: bool = false
var locked: bool = false

func _ready() -> void:
	timeline.animation_finished.connect(_on_finished)
	if starts_open: set_open(true)

func open() -> void:
	if locked or is_open or opening: return
	closing = false
	opening = true
	$Art.show()
	timeline.play(&"open")
	if not Engine.is_editor_hint() and opening_sound != &"":
		GameAudio.play_effect(opening_sound, self)

func close(immediate: bool = false) -> void:
	if immediate:
		set_open(false)
		closed.emit()
		return
	if closing or (not is_open and not opening): return
	opening = false
	closing = true
	is_open = false
	$Art.show()
	collision.set_deferred("disabled", false)
	if timeline.has_animation(&"close"):
		timeline.play(&"close")
	else:
		timeline.play_backwards(&"open")
	timeline.advance(0)

func _play_closing_sound() -> void:
	if not Engine.is_editor_hint() and closing and closing_sound != &"":
		GameAudio.play_effect(closing_sound, self)

func set_open(value: bool) -> void:
	timeline.stop()
	is_open = value
	opening = false
	closing = false
	timeline.play(&"open")
	timeline.seek(timeline.get_animation(&"open").length if value else 0, true)
	timeline.stop(true)
	collision.set_deferred("disabled", value)
	$Art.visible = not value or not hide_when_open

func _on_finished(clip: StringName) -> void:
	if clip in [&"open", &"close"] and closing:
		closing = false
		closed.emit()
		return
	if clip != &"open" or not opening: return
	is_open = true
	opening = false
	collision.set_deferred("disabled", true)
	if hide_when_open: $Art.hide()
	opened.emit()
