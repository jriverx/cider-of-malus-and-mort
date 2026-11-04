class_name QuestTool
extends Area2D

signal collected(item_id: StringName)
@export var item_id: StringName = &"tool_crank"
var taken: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if taken or not is_visible_in_tree() or not body is Elizabeth or body.dead: return
	set_taken(true)
	GameAudio.play_effect(&"discovery")
	collected.emit(item_id)

func set_taken(value: bool) -> void:
	taken = value
	visible = not value
	set_deferred("monitoring", not value)
