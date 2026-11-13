extends OchreArachnid
## Only the balcony encounter uses this pursuit; normal spiders keep their AI.
@export var dropping: bool = true
@export var drop_speed: float = 70.0
@export var drop_direction: int = 1

func _target() -> Elizabeth:
	var actor := get_tree().get_first_node_in_group("player") as Elizabeth
	if is_instance_valid(actor) and not actor.dead and not EncounterLimit.is_protected(actor):
		_player = actor
		return actor
	return null

func _safe_path(direction: int, distance: float) -> bool:
	if not dropping: return super._safe_path(direction, distance)
	var target := global_position + Vector2(direction * distance, 0)
	return not movement_bounds.has_area() or movement_bounds.has_point(target)

func _physics_process(delta: float) -> void:
	if dropping and (state == &"hurt" or poison.is_paralyzed()):
		super._physics_process(delta)
		return
	if dropping and not dead and not _suspended:
		_target()
		_set_facing(drop_direction)
		velocity.x = facing * drop_speed
		_move(delta)
		if is_on_floor():
			var space := get_world_2d().direct_space_state
			var floor_hit := space.intersect_ray(PhysicsRayQueryParameters2D.create(global_position + Vector2(0,-8), global_position + Vector2(0,32), 1))
			if not floor_hit.is_empty() and not floor_hit.collider.is_in_group("trial_balconies"): dropping = false
		if is_on_floor(): _show_locomotion(absf(velocity.x) * delta)
		elif state != &"fall": _enter(&"fall")
		return
	super._physics_process(delta)
