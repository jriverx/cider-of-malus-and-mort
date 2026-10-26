class_name RabbitKingPart
extends Area2D

@export_node_path("Node2D") var receiver_path: NodePath
@export var vulnerable: bool = false:
	set(value):
		vulnerable = value
		collision_layer = 8 if value else 0

func get_hit_receiver() -> Node2D:
	return get_node_or_null(receiver_path) as Node2D

func receive_hit(hit_origin: Vector2 = Vector2.INF, damage: int = 1) -> bool:
	var receiver: Node2D = get_hit_receiver()
	if not vulnerable or not is_instance_valid(receiver):
		return false
	receiver.set("hit_position", global_position)
	return receiver.call("receive_hit", hit_origin, damage)
