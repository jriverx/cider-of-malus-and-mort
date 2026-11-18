class_name EdenRelicZone
extends RoomLightZone
## The existing L spell can reach this seal only while beside its statue.
@export_node_path("Area2D") var statue_path: NodePath
@export_range(64, 256, 8) var activation_distance: float = 160.0
@onready var statue: EdenMechanism = get_node(statue_path) as EdenMechanism

func can_cast_from(actor: Node2D) -> bool:
	return statue != null and not statue.completed and not statue.empowered and actor.global_position.distance_to(statue.global_position) <= activation_distance

func toggle() -> bool:
	var actor := get_tree().get_first_node_in_group("player") as Elizabeth
	if not is_instance_valid(actor) or not can_cast_from(actor): return false
	if not statue.empower(): return false
	lit = true
	light_changed.emit(true)
	return true

func _draw() -> void:
	pass
