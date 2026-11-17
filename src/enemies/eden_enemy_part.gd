extends Area2D

@export_node_path("EdenEnemy") var receiver_path: NodePath
@onready var receiver: EdenEnemy = get_node(receiver_path) as EdenEnemy

func get_hit_receiver() -> Node2D:
	return receiver

func receive_hit(origin: Vector2 = Vector2.INF, damage: int = 1) -> bool:
	return receiver.receive_hit(origin, damage)

func receive_poison(origin: Vector2) -> bool:
	return receiver.receive_poison(origin)
