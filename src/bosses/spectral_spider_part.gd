class_name SpectralSpiderPart
extends Area2D

@export_node_path("Node2D") var receiver_path: NodePath = NodePath("../../..")

func get_hit_receiver() -> Node2D:
	return get_node_or_null(receiver_path) as Node2D

func receive_hit(origin: Vector2 = Vector2.INF, damage: int = 1) -> bool:
	var receiver := get_hit_receiver()
	return is_instance_valid(receiver) and receiver.call("receive_hit", origin, damage)

func receive_poison(origin: Vector2) -> bool:
	var receiver := get_hit_receiver()
	return is_instance_valid(receiver) and receiver.call("receive_poison", origin)
