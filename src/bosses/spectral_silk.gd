class_name SpectralSilk
extends BlemioArm

var hit_registry: Dictionary = {}

func _owners_alive() -> bool:
	if not super._owners_alive(): return false
	var source: Node2D = _source.get_ref()
	return source.has_method("can_attack") and source.can_attack()

func _physics_process(delta: float) -> void:
	if dead: return
	if not _owners_alive():
		cancel()
		return
	_elapsed += delta
	if _elapsed >= lifetime or not level_bounds.has_point(global_position):
		cancel()
		return
	rotation = velocity.angle() + PI
	var collision := move_and_collide(velocity * delta)
	if collision == null: return
	var other: Object = collision.get_collider()
	if other is Elizabeth and not hit_registry.has(other.get_instance_id()):
		if other.receive_hit(global_position, hit_damage): hit_registry[other.get_instance_id()] = true
	_finish(true)
