extends Node2D

@export var recovery_bounds := Rect2(-128, -1024, 4096, 2048)
@onready var elizabeth: Elizabeth = $Elizabeth
@onready var camera: Camera2D = $Camera2D
@onready var hud: ForestHUD = $Interface
@onready var start: Marker2D = $Start


func _ready() -> void:
	var entry := SaveManager.take_pending_entry(SaveManager.EDEN_LEVEL)
	if not entry.is_empty():
		SaveManager.restore_abilities(elizabeth, entry)
		elizabeth.respawn_at(start.global_position, entry.hearts, entry.charges)
	elizabeth.hearts_changed.connect(hud.get_node("HeartHUD").set_hearts)
	elizabeth.healing_charges_changed.connect(hud.set_healing)
	elizabeth.died.connect(_on_player_died)
	hud.notice.hide()
	hud.clear_messages()
	hud.set_objective("")
	hud.suppressed = true
	hud.show_equipment(true)
	hud.get_node("HeartHUD").set_hearts(elizabeth.current_hearts, elizabeth.maximum_hearts)
	hud.set_healing(elizabeth.current_healing_charges, elizabeth.maximum_healing_charges)
	camera.position.x = elizabeth.global_position.x
	camera.reset_smoothing()


func _physics_process(_delta: float) -> void:
	if not elizabeth.dead and not recovery_bounds.has_point(elizabeth.global_position):
		elizabeth.respawn_at(start.global_position, elizabeth.current_hearts, elizabeth.current_healing_charges)
		camera.position.x = elizabeth.global_position.x
		camera.reset_smoothing()
	# Only horizontal movement follows the player; jumps retain a fixed view.
	camera.position.x = elizabeth.global_position.x


func _on_player_died() -> void:
	await elizabeth.art.animation_finished
	SceneFlow.show_defeat(scene_file_path, elizabeth.current_healing_charges)
