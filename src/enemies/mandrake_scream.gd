class_name MandrakeScream
extends RefCounted


static func apply_hits(source: Node2D, zone: Area2D, shape: CollisionShape2D, mouth: Node2D, hit_players: Dictionary, stun_duration: float, stun_frames: SpriteFrames = null) -> void:
	if shape.disabled or shape.shape == null:
		return
	var space: PhysicsDirectSpaceState2D = source.get_world_2d().direct_space_state
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape.shape
	query.transform = shape.global_transform
	query.collision_mask = zone.collision_mask
	for result: Dictionary in space.intersect_shape(query, 16):
		var target: Node2D = result.collider
		if not target is Elizabeth or target.dead or hit_players.has(target.get_instance_id()):
			continue
		var ray := PhysicsRayQueryParameters2D.create(mouth.global_position, target.body.global_position, 1)
		if not space.intersect_ray(ray).is_empty():
			continue
		if target.receive_hit(source.global_position):
			hit_players[target.get_instance_id()] = true
			if not target.dead:
				target.apply_stun(stun_duration, stun_frames)
