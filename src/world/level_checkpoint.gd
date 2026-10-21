class_name LevelCheckpoint
extends Area2D

signal reached(checkpoint_id: StringName)

@export var checkpoint_id: StringName = &"house"
@export_range(0, 300, 1) var activation_distance: float = 0.0
@onready var respawn: Marker2D = $Respawn
var activated: bool = false
var _player: Elizabeth

func _ready() -> void:
	body_entered.connect(func(body: Node2D):
		if body is Elizabeth: _player = body)
	body_exited.connect(func(body: Node2D):
		if body == _player: _player = null)

func _physics_process(_delta: float) -> void:
	if activated or not is_visible_in_tree() or not is_instance_valid(_player) or _player.dead or not _player.is_on_floor():
		return
	if activation_distance > 0.0 and _player.global_position.distance_to(global_position) > activation_distance:
		return
	activated = true
	reached.emit(checkpoint_id)
