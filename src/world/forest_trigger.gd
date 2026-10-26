class_name ForestTrigger
extends Area2D

signal activated(trigger: ForestTrigger)

@export_enum("Pensamiento", "Instrucción") var kind: int = 0
@export var message_id: StringName
@export_multiline var text: String
var consumed: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if consumed or not body is Elizabeth or not body.controls_enabled or body.dead:
		return
	consumed = true
	activated.emit(self)
