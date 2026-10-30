extends Node2D

@export var recovery_bounds := Rect2(-256, -800, 4352, 2200)
@onready var elizabeth: Elizabeth = $Elizabeth
@onready var camera: Camera2D = $Elizabeth/Camera2D
@onready var spawn: Marker2D = $Spawn
@onready var hearts: HeartHUD = $Interface/Status/HeartHUD
@onready var healing_count: Label = $Interface/Status/Healing/Count

func _ready() -> void:
	elizabeth.hearts_changed.connect(hearts.set_hearts)
	elizabeth.healing_charges_changed.connect(_update_healing_charges)
	hearts.set_hearts(elizabeth.current_hearts, elizabeth.maximum_hearts)
	_update_healing_charges(elizabeth.current_healing_charges, elizabeth.maximum_healing_charges)

func _update_healing_charges(current: int, _maximum: int) -> void:
	healing_count.text = "× %d" % current

func _physics_process(_delta: float) -> void:
	if not recovery_bounds.has_point(elizabeth.global_position):
		elizabeth.respawn_at(spawn.global_position, elizabeth.current_hearts, elizabeth.current_healing_charges)
		camera.reset_smoothing()
