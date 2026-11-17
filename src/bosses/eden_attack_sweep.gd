class_name EdenAttackSweep
extends Node2D

@export_range(1, 6) var damage: int = 1
@onready var collision: CollisionShape2D = $Collision
var active: bool = false
var source: Node2D
var _previous := Transform2D.IDENTITY
var _targets: Dictionary = {}

func _ready() -> void:
	_previous = collision.global_transform

func begin(owner_node: Node2D, targets: Variant = null) -> void:
	source = owner_node
	_targets = targets if targets is Dictionary else {}
	_previous = collision.global_transform

func reset_motion() -> void:
	_previous = collision.global_transform

func sweep() -> void:
	var destination := collision.global_transform
	if not active or not is_instance_valid(source) or source.get("dead") == true:
		_previous = destination
		return
	var distance: float = destination.origin.distance_to(_previous.origin)
	var steps: int = maxi(1, ceili(distance / 6.0))
	for index: int in steps + 1:
		var query := PhysicsShapeQueryParameters2D.new()
		query.shape = collision.shape
		query.transform = _previous.interpolate_with(destination, float(index) / steps)
		query.collision_mask = 2
		for hit: Dictionary in get_world_2d().direct_space_state.intersect_shape(query, 4):
			var hero := hit.collider as Elizabeth
			if hero == null or hero.dead or _targets.has(hero.get_instance_id()): continue
			var ray := PhysicsRayQueryParameters2D.create(query.transform.origin, hero.global_position + Vector2(0, -64), 1)
			if not get_world_2d().direct_space_state.intersect_ray(ray).is_empty(): continue
			if hero.receive_hit(query.transform.origin, damage): _targets[hero.get_instance_id()] = true
	_previous = destination

func cancel() -> void:
	active = false
	# Detach without erasing the other serpent's shared action registry.
	_targets = {}
	reset_motion()
