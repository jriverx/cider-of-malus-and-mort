class_name EnemyContactDamage
extends Area2D

@export var active: bool = true
@export_node_path("Node2D") var source_path: NodePath = NodePath("..")

@onready var source: Node2D = get_node_or_null(source_path) as Node2D


func _ready() -> void:
	# All screams run before contact, including simultaneous enemies.
	process_physics_priority = 10


func _physics_process(_delta: float) -> void:
	if not Engine.is_editor_hint():
		apply_hits()


func apply_hits() -> void:
	if not active or not is_instance_valid(source) or source.get("dead") == true or EncounterLimit.is_recovering_host(source):
		return
	if source.has_method("can_deal_contact_damage") and not source.call("can_deal_contact_damage"):
		return
	var touched: Dictionary = {}
	for child: Node in get_children():
		var collision: CollisionShape2D = child as CollisionShape2D
		if collision == null or collision.disabled or collision.shape == null:
			continue
		var query := PhysicsShapeQueryParameters2D.new()
		query.shape = collision.shape
		query.transform = collision.global_transform
		query.collision_mask = collision_mask
		for result: Dictionary in get_world_2d().direct_space_state.intersect_shape(query, 16):
			var player: Node2D = result.collider
			if player is Elizabeth and not EncounterLimit.is_protected(player) and not touched.has(player.get_instance_id()):
				touched[player.get_instance_id()] = true
				player.receive_hit(source.global_position)
