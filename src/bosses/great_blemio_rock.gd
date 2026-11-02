class_name GreatBlemioRock
extends BlemioArm

func _owners_alive() -> bool:
	if not super._owners_alive(): return false
	var source: Node2D = _source.get_ref()
	return source.has_method("can_attack") and source.can_attack()

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not dead: art.rotation += delta * 2.5
