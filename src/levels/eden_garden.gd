extends Node2D

@export var recovery_bounds := Rect2(-128, -1024, 4096, 2048)
@export_file("*.tscn") var arena_scene_path: String = "res://scenes/bosses/eden_final_arena.tscn"
var arena: EdenFinalArena
var _previous: Dictionary = {}
var _progress: Dictionary = {}
var _opening: bool = false
@onready var elizabeth: Elizabeth = $Elizabeth
@onready var camera: Camera2D = $Camera2D
@onready var hud: ForestHUD = $Interface
@onready var start: Marker2D = $Start


func _ready() -> void:
	var entry := SaveManager.take_pending_entry(SaveManager.EDEN_LEVEL)
	if entry.is_empty() and SaveManager.has_save() and SaveManager.level_path() == SaveManager.EDEN_LEVEL:
		entry = SaveManager.snapshot()
	if not entry.is_empty():
		SaveManager.restore_abilities(elizabeth, entry)
		elizabeth.respawn_at(start.global_position, entry.hearts, entry.charges)
		_progress = entry.get("progress", {}).duplicate(true)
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
	if not entry.is_empty() and entry.get("checkpoint", "eden_start") != "eden_start": _open_arena.call_deferred()


func _physics_process(_delta: float) -> void:
	if is_instance_valid(arena):
		camera.position = arena.global_position + Vector2(640, 360)
		camera.offset = arena.camera_shake
		return
	if not elizabeth.dead and not recovery_bounds.has_point(elizabeth.global_position):
		elizabeth.respawn_at(start.global_position, elizabeth.current_hearts, elizabeth.current_healing_charges)
		camera.position.x = elizabeth.global_position.x
		camera.reset_smoothing()
	# Only horizontal movement follows the player; jumps retain a fixed view.
	camera.position.x = elizabeth.global_position.x


func _on_player_died() -> void:
	await elizabeth.art.animation_finished
	var charges: int = elizabeth.current_healing_charges
	if SaveManager.has_save() and SaveManager.level_path() == SaveManager.EDEN_LEVEL:
		charges = SaveManager.snapshot().charges
	SceneFlow.show_defeat(scene_file_path, charges)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or get_tree().paused or elizabeth.dead: return
	var code: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	if code in [KEY_5, KEY_KP_5] and not is_instance_valid(arena):
		get_viewport().set_input_as_handled()
		_open_arena()
	elif code == KEY_R and is_instance_valid(arena) and arena.state != &"ending":
		get_viewport().set_input_as_handled()
		_return_from_arena()

func _open_arena() -> void:
	if _opening or is_instance_valid(arena) or elizabeth.dead: return
	_opening = true
	_previous = {"position": elizabeth.global_position, "hearts": elizabeth.current_hearts, "charges": elizabeth.current_healing_charges}
	ResourceLoader.load_threaded_request(arena_scene_path)
	while ResourceLoader.load_threaded_get_status(arena_scene_path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	var packed := ResourceLoader.load_threaded_get(arena_scene_path) as PackedScene
	_opening = false
	if packed == null or elizabeth.dead: return
	for path: String in ["Background", "Terrain", "Enemies", "Pickups", "Projectiles", "EnemySpawns"]:
		get_node(path).process_mode = Node.PROCESS_MODE_DISABLED
		get_node(path).hide()
	arena = packed.instantiate() as EdenFinalArena
	arena.position = Vector2(4096, 0)
	add_child(arena)
	arena.checkpoint_requested.connect(_checkpoint)
	arena.ending_requested.connect(func(): hud.hide())
	arena.get_node("Ending").finished.connect(_ending_finished)
	elizabeth.respawn_at(arena.get_node("Arrival").global_position, _previous.hearts, _previous.charges)
	elizabeth.controls_enabled = true
	camera.limit_left = 4096
	camera.limit_right = 5376
	camera.position_smoothing_enabled = false
	camera.position = arena.global_position + Vector2(640, 360)
	camera.reset_smoothing()
	arena.begin(elizabeth, _progress)

func _checkpoint(id: StringName, flags: Dictionary) -> void:
	_progress = flags.duplicate(true)
	SaveManager.reach_checkpoint(id, elizabeth, _progress, [], SaveManager.EDEN_LEVEL)
	SaveManager.update_progress(_progress, SaveManager.EDEN_LEVEL)

func _return_from_arena() -> void:
	arena.cancel()
	arena.queue_free()
	arena = null
	for path: String in ["Background", "Terrain", "Enemies", "Pickups", "Projectiles", "EnemySpawns"]:
		get_node(path).process_mode = Node.PROCESS_MODE_INHERIT
		get_node(path).show()
	elizabeth.respawn_at(_previous.position, _previous.hearts, _previous.charges)
	elizabeth.controls_enabled = true
	camera.limit_left = 0
	camera.offset = Vector2.ZERO
	camera.limit_right = 3840
	camera.position_smoothing_enabled = true
	camera.position = Vector2(elizabeth.position.x, 360)
	camera.reset_smoothing()
	hud.show()

func _ending_finished() -> void:
	_progress["ending_seen"] = true
	_progress["completed"] = true
	_checkpoint(&"eden_completed", _progress)
	SaveManager.mark_level_completed(&"eden")
	arena.cancel()
	SceneFlow.change_scene("res://scenes/ui/main_menu.tscn")

func _exit_tree() -> void:
	# Finish this scene's pending load before its dependencies are torn down.
	# Closing F6 or leaving during the load must not abort a partially read boss.
	if _opening:
		var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(arena_scene_path)
		if status in [ResourceLoader.THREAD_LOAD_IN_PROGRESS, ResourceLoader.THREAD_LOAD_LOADED]:
			ResourceLoader.load_threaded_get(arena_scene_path)
		_opening = false
	if is_instance_valid(arena): arena.cancel()
