class_name HealingPickup
extends CharacterBody2D

signal collected(charges_added: int)
signal appeared(pickup: HealingPickup)

@export_range(1, 20, 1) var charges: int = 1
@export_range(0, 20, 1) var hearts: int = 0
@export_range(1, 5000, 1) var gravity: float = 1450.0
@export_range(0, 500, 1) var initial_pop: float = 240.0
@export_range(0, 2, 0.05) var pickup_delay: float = 0.35
@export var cleanup_y: float = 1800.0
@export var attraction_distance: float = 160.0
@export var attraction_speed: float = 180.0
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
	velocity.x = 0
	var hero := get_tree().get_first_node_in_group("player") as Elizabeth
	if _pickup_wait <= 0 and is_instance_valid(hero) and hero.attracts_healing and _can_collect(hero):
		var aim := hero.global_position + Vector2(0, -32)
		if global_position.distance_to(aim) <= attraction_distance:
			var ray := PhysicsRayQueryParameters2D.create(global_position, aim, 1)
			if get_world_2d().direct_space_state.intersect_ray(ray).is_empty():
				velocity = (aim - global_position).normalized() * attraction_speed
	move_and_slide()
	_pickup_wait = maxf(0, _pickup_wait - delta)
	if _pickup_wait <= 0:
		for candidate: Node2D in detector.get_overlapping_bodies():
			if candidate is not Elizabeth or not _can_collect(candidate): continue
			if hearts > 0:
				candidate.restore_hearts(hearts)
				collected.emit(0)
			elif candidate.restore_healing_charges(charges):
				collected.emit(charges)
				for hud: Node in get_tree().get_nodes_in_group("healing_feedback"):
					hud.call("show_healing_pickup", charges)
			else:
				continue
			queue_free()
			return
	if global_position.y > cleanup_y:
		queue_free()

func _can_collect(hero: Elizabeth) -> bool:
	if hero.dead: return false
	if hearts > 0: return hero.current_hearts < hero.maximum_hearts
	return hero.current_healing_charges < hero.maximum_healing_charges
