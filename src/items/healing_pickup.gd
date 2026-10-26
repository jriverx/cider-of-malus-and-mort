class_name HealingPickup
extends CharacterBody2D

signal collected(charges_added: int)
signal appeared(pickup: HealingPickup)

@export_range(1, 20, 1) var charges: int = 1
@export_range(1, 5000, 1) var gravity: float = 1450.0
@export_range(0, 500, 1) var initial_pop: float = 240.0
@export_range(0, 2, 0.05) var pickup_delay: float = 0.35
@export var cleanup_y: float = 1800.0
@onready var detector: Area2D = $Detector
var _pickup_wait: float = 0.0


func _ready() -> void:
	velocity.y = -initial_pop
	_pickup_wait = pickup_delay
	appeared.emit(self)

func spawn_in(container: Node, origin: Vector2) -> void:
	if not is_instance_valid(container) or container.is_queued_for_deletion():
		free()
		return
	position = (container as Node2D).to_local(origin) if container is Node2D else origin
	container.add_child(self)


func _physics_process(delta: float) -> void:
	velocity.y = minf(950.0, velocity.y + gravity * delta)
	move_and_slide()
	_pickup_wait = maxf(0, _pickup_wait - delta)
	if _pickup_wait <= 0:
		for candidate: Node2D in detector.get_overlapping_bodies():
			if candidate is Elizabeth and candidate.restore_healing_charges(charges):
				collected.emit(charges)
				for hud: Node in get_tree().get_nodes_in_group("healing_feedback"):
					hud.call("show_healing_pickup", charges)
				queue_free()
				return
	if global_position.y > cleanup_y:
		queue_free()
