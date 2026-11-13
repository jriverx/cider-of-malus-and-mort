class_name ChurchTrigger
extends Area2D
signal entered(trigger_id: StringName, hero: Elizabeth)
@export var trigger_id: StringName

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if body is Elizabeth: _notify.call_deferred(body)

func _notify(body: Node2D) -> void:
	if is_instance_valid(body) and not body.dead: entered.emit(trigger_id, body)
