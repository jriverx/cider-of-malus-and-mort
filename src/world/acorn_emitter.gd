class_name AcornEmitter
extends Node2D

signal started_falling

@export var acorn_scene: PackedScene
@export_range(0.2, 10, 0.1) var interval: float = 1.6
@export_range(64, 2000, 1) var activation_distance: float = 700.0
@export var fall_gravity: float = 1100.0
@export var initial_delay: float = 0.65
@export var drop_order: Array[int] = [0, 2, 1, 3]
var _elapsed: float = 0.0
var _index: int = 0
var _active: bool = false
var _player: Elizabeth

func _ready() -> void:
	_player = get_tree().get_first_node_in_group("player") as Elizabeth

func _physics_process(delta: float) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Elizabeth
	if not is_instance_valid(_player) or _player.dead or not _player.controls_enabled or absf(_player.global_position.x - global_position.x) > activation_distance:
		_active = false
		_elapsed = 0.0
		return
	_elapsed += delta
	var delay: float = initial_delay if not _active else interval
	if _elapsed < delay: return
	var first_drop: bool = not _active
	_active = true
	_elapsed = 0.0
	var points: Array[Node] = $DropPoints.get_children()
	if points.is_empty() or drop_order.is_empty() or acorn_scene == null: return
	var acorn: FallingAcorn = acorn_scene.instantiate() as FallingAcorn
	acorn.fall_gravity = fall_gravity
	$Acorns.add_child(acorn)
	acorn.global_position = (points[posmod(drop_order[_index % drop_order.size()], points.size())] as Node2D).global_position
	_index += 1
	if first_drop: started_falling.emit()
