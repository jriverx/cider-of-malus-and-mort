class_name EdenBossPart
extends Area2D

@export_node_path("Node2D") var receiver_path: NodePath
@export var active: bool = false:
	set(value):
		active = value
		collision_layer = 8 if value else 0

func get_hit_receiver() -> Node2D:
	return get_node_or_null(receiver_path) as Node2D

func receive_hit(origin: Vector2 = Vector2.INF, damage: int = 1) -> bool:
	var receiver := get_hit_receiver()
	return active and is_instance_valid(receiver) and receiver.call("receive_hit", origin, damage)

func receive_poison(origin: Vector2) -> bool:
	var receiver := get_hit_receiver()
	return active and is_instance_valid(receiver) and receiver.has_method("receive_poison") and receiver.call("receive_poison", origin)
