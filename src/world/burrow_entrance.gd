class_name BurrowEntrance
extends Node2D

signal entered

@export_range(1, 300, 1) var interaction_distance: float = 96.0
@export var arrival_marker: NodePath = ^"Arrival"
@export_node_path("Marker2D") var cover_clearance_marker: NodePath = ^"CoverBottom"

@onready var cap: CollisionShape2D = $Cap/Collision
@onready var ground_cover: Node2D = $GroundCover
@onready var cover_bottom: Marker2D = get_node(cover_clearance_marker)
var _entering: Elizabeth

func enter(player: Elizabeth) -> bool:
	if _entering != null:
		return false
	_entering = player
	player.global_position = get_node(arrival_marker).global_position
	player.velocity = Vector2.ZERO
	player.actual_motion = Vector2.ZERO
	ground_cover.hide()
	cap.set_deferred("disabled", true)
	entered.emit()
	return true

func _physics_process(_delta: float) -> void:
	if _entering == null:
		return
	if not is_instance_valid(_entering):
		close()
		return
	var top: float = _entering.body.global_position.y + _entering.body.shape.get_rect().position.y
	if top > cover_bottom.global_position.y + 4 or absf(_entering.global_position.x - global_position.x) > 80 or _entering.dead:
		close()
	elif top > cap.global_position.y + cap.shape.get_rect().end.y + 4:
		cap.set_deferred("disabled", false)

func close() -> void:
	_entering = null
	ground_cover.show()
	cap.set_deferred("disabled", false)
