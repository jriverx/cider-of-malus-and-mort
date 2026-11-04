class_name QuestFood
extends Area2D

signal collected

var taken: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if taken or not is_visible_in_tree() or not body is Elizabeth or body.dead:
		return
	set_taken(true)
	GameAudio.play_effect(&"discovery")
	collected.emit()

func set_taken(value: bool) -> void:
	taken = value
	visible = not value
	set_deferred("monitoring", not value)
