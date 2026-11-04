class_name FallingAcorn
extends Area2D

@export_range(1, 5000, 1) var fall_gravity: float = 1100.0
@export var cleanup_y: float = 950.0
var fall_speed: float = 0.0
var _spent: bool = false

func _ready() -> void:
	body_entered.connect(_impact)

func _physics_process(delta: float) -> void:
	if _spent: return
	var before: Vector2 = global_position
	fall_speed += fall_gravity * delta
	global_position.y += fall_speed * delta
	var query := PhysicsRayQueryParameters2D.create(before, global_position, 3)
	var hit: Dictionary = get_world_2d().direct_space_state.intersect_ray(query)
	if not hit.is_empty(): _impact(hit.collider)
	elif global_position.y > cleanup_y: queue_free()

func _impact(body: Node2D) -> void:
	if _spent: return
	_spent = true
	if body is Elizabeth:
		body.receive_hit(global_position)
	elif body.is_in_group(&"grass_ground"):
		GameAudio.play_effect(&"acorn_impact", self)
	hide()
	queue_free()
