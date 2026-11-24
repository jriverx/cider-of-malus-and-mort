extends Node2D

@export var recovery_bounds := Rect2(0, -640, 9472, 2176)
@export var arena_entry_x: float = 8256.0
@export_multiline var arrival_thought: String = "Así que este es el Jardín del Edén... Tengo que encontrar al Señor Oscuro y recuperar la Manzana Sagrada."
@export_multiline var final_door_thought: String = "He llegado hasta aquí... El Señor Oscuro debe estar al otro lado."
@export_multiline var relic_thought: String = "El relicario está vibrando."
@export_multiline var rope_thought: String = "Esa cuerda sostiene la puerta... Tal vez pueda romperla de alguna forma."
@export var rope_hint_bounds := Rect2(4680, -64, 560, 368)
@onready var elizabeth: Elizabeth = $Elizabeth
@onready var camera: Camera2D = $Camera2D
@onready var hud: ForestHUD = $Interface
@onready var arena: EdenFinalArena = $FinalArena
var _progress: Dictionary = {}
var _started: bool = false
var _in_arena: bool = false
var _recovering: bool = false

func _ready() -> void:
	var entry := SaveManager.take_pending_entry(SaveManager.EDEN_LEVEL)
	if entry.is_empty() and SaveManager.has_save() and SaveManager.level_path() == SaveManager.EDEN_LEVEL: entry = SaveManager.snapshot()
	var point: StringName = &"eden_start"
	if not entry.is_empty():
		_progress = entry.get("progress", {}).duplicate(true)
		point = StringName(entry.get("checkpoint", "eden_start"))
		SaveManager.restore_abilities(elizabeth, entry)
		elizabeth.respawn_at(_spawn_for(point), entry.hearts, entry.charges)
	else: elizabeth.respawn_at($Checkpoints/Start.global_position, elizabeth.maximum_hearts, 2)
	for mechanism: EdenMechanism in $Mechanisms.get_children():
		mechanism.restore(_flag(mechanism.progress_key), _flag(&"relic_awakened"))
		mechanism.activated.connect(_on_mechanism)
	$Gates/First.set_open_state(_flag(&"plate_pressed"))
	$Gates/Second.set_open_state(_flag(&"support_cut"))
	$Gates/Final.set_open_state(_flag(&"statue_left") and _flag(&"statue_right"))
	$Gates/Arena.set_open_state(true)
	$Gates/First.opened.connect(func(): _checkpoint(&"eden_plate"))
	$Gates/Second.opened.connect(func(): _checkpoint(&"eden_rope"))
	$Gates/Final.opened.connect(func(): _checkpoint(&"eden_final_gate"))
	$RelicZone.light_changed.connect(_on_relic)
	arena.checkpoint_requested.connect(_arena_checkpoint)
	arena.combat_started.connect($ExplorationMusic.stop)
	arena.ending_requested.connect(func(): hud.hide())
	arena.get_node("Ending").finished.connect(_ending_finished)
	elizabeth.hearts_changed.connect(hud.get_node("HeartHUD").set_hearts)
	elizabeth.healing_charges_changed.connect(hud.set_healing)
	elizabeth.died.connect(_on_player_died)
	hud.continue_requested.connect(_close_notice)
	hud.thought_started.connect(_thought_shown)
	hud.clear_messages()
	hud.set_objective("")
	hud.show_equipment(true)
	hud.get_node("HeartHUD").set_hearts(elizabeth.current_hearts, elizabeth.maximum_hearts)
	hud.set_healing(elizabeth.current_healing_charges, elizabeth.maximum_healing_charges)
	elizabeth.controls_enabled = false
	$Enemies.process_mode = Node.PROCESS_MODE_DISABLED
	hud.suppressed = true
	_in_arena = point in [&"eden_guardians_entry", &"eden_guardians_defeated", &"eden_dark_lord_defeated", &"eden_completed"]
	_update_camera()
	camera.reset_smoothing()
	if not SaveManager.notice_shown:
		SaveManager.notice_shown = true
		hud.show_notice()
	else:
		hud.notice.hide()
		_start_play.call_deferred()

func _flag(key: StringName) -> bool: return _progress.get(key, false) == true

func _spawn_for(point: StringName) -> Vector2:
	match point:
		&"eden_plate": return $Checkpoints/Plate.global_position
		&"eden_rope": return $Checkpoints/Rope.global_position
		&"eden_final_gate": return $Checkpoints/FinalDoor.global_position
		&"eden_guardians_entry", &"eden_guardians_defeated", &"eden_dark_lord_defeated", &"eden_completed": return arena.get_node("Arrival").global_position
	return $Checkpoints/Start.global_position

func _close_notice() -> void:
	hud.notice.hide()
	while ControlScheme.held_navigation(): await get_tree().process_frame
	await get_tree().process_frame
	_start_play()

func _start_play() -> void:
	if _started: return
	_started = true
	elizabeth.controls_enabled = true
	hud.suppressed = false
	if _in_arena: _enter_arena()
	else:
		$ExplorationMusic.play()
		$Enemies.process_mode = Node.PROCESS_MODE_INHERIT
		_checkpoint(&"eden_start")
		if not _flag(&"arrival_seen"): hud.queue_thought("NF-001", arrival_thought)
		hud.set_objective("Encuentra al Señor Oscuro")

func _physics_process(_delta: float) -> void:
	if not _started: return
	_update_camera()
	if elizabeth.dead: return
	if not recovery_bounds.has_point(elizabeth.global_position):
		_recover()
		return
	if _in_arena:
		hud.suppressed = arena.state == &"audience" or arena.state == &"ending"
		return
	if not _flag(&"rope_noticed") and not _flag(&"support_cut") and rope_hint_bounds.has_point(elizabeth.global_position):
		hud.queue_thought("rope", rope_thought)
	if elizabeth.global_position.x >= 7600 and not _flag(&"final_door_seen"):
		hud.queue_thought("NF-002", final_door_thought)
	if not _flag(&"relic_noticed") and not _flag(&"statue_right") and elizabeth.global_position.distance_to($Mechanisms/VeiledStatue.global_position) <= $RelicZone.activation_distance:
		hud.queue_thought("relic", relic_thought)
	if elizabeth.global_position.x >= arena_entry_x and elizabeth.is_on_floor() and elizabeth.action == &"": _enter_arena()

func _update_camera() -> void:
	if _in_arena:
		camera.position = arena.global_position + Vector2(640, 360)
		camera.offset = arena.camera_shake
		camera.limit_left = int(arena.global_position.x)
		camera.limit_right = int(arena.global_position.x) + 1280
		camera.limit_top = 0
		camera.limit_bottom = 720
		camera.position_smoothing_enabled = false
	else:
		camera.position = elizabeth.global_position - Vector2(0, 264)
		camera.offset = Vector2.ZERO

func _enter_arena() -> void:
	if arena.active: return
	if not _flag(&"dark_lord_defeated") and not $ExplorationMusic.playing:
		$ExplorationMusic.play()
	_in_arena = true
	hud.clear_messages()
	hud.set_objective("")
	$Enemies.process_mode = Node.PROCESS_MODE_DISABLED
	$Gates/Arena.close()
	$Gates/Arena.locked = true
	_update_camera()
	camera.reset_smoothing()
	arena.begin(elizabeth, _progress)
	if _flag(&"dark_lord_defeated"):
		$Gates/Arena.locked = false
		$Gates/Arena.open()

func _on_mechanism(key: StringName) -> void:
	_progress[key] = true
	_persist()
	match key:
		&"plate_pressed": $Gates/First.open()
		&"support_cut": $Gates/Second.open()
		&"statue_left", &"statue_right":
			if _flag(&"statue_left") and _flag(&"statue_right"): $Gates/Final.open()

func _on_relic(_lit: bool) -> void:
	_progress["relic_awakened"] = true
	_persist()

func _thought_shown(id: String) -> void:
	match id:
		"NF-001": _progress["arrival_seen"] = true
		"NF-002": _progress["final_door_seen"] = true
		"relic": _progress["relic_noticed"] = true
		"rope": _progress["rope_noticed"] = true
	_persist()

func _persist() -> void: SaveManager.update_progress(_progress, SaveManager.EDEN_LEVEL)

func _checkpoint(id: StringName) -> void:
	var no_defeats: Array[StringName] = []
	SaveManager.reach_checkpoint(id, elizabeth, _progress, no_defeats, SaveManager.EDEN_LEVEL)
	_persist()

func _arena_checkpoint(id: StringName, flags: Dictionary) -> void:
	_progress.merge(flags, true)
	_checkpoint(id)
	if id == &"eden_dark_lord_defeated":
		$Gates/Arena.locked = false
		$Gates/Arena.open()

func _recover() -> void:
	if _recovering: return
	_recovering = true
	var safe: Vector2 = $Checkpoints/Start.global_position
	for marker: Marker2D in $RecoveryPoints.get_children():
		if marker.global_position.x <= elizabeth.global_position.x: safe = marker.global_position
	if _in_arena: safe = arena.get_node("Arrival").global_position
	elizabeth.receive_hit(Vector2.INF)
	if not elizabeth.dead:
		elizabeth.respawn_at(safe, elizabeth.current_hearts, elizabeth.current_healing_charges)
		elizabeth.controls_enabled = true
		camera.reset_smoothing()
	_recovering = false

func _on_player_died() -> void:
	$ExplorationMusic.stop()
	if _in_arena: arena.cancel()
	await elizabeth.art.animation_finished
	var charges: int = elizabeth.current_healing_charges
	if SaveManager.has_save() and SaveManager.level_path() == SaveManager.EDEN_LEVEL: charges = SaveManager.snapshot().charges
	SceneFlow.show_defeat(scene_file_path, charges)

func _ending_finished() -> void:
	_progress["ending_seen"] = true
	_progress["completed"] = true
	_checkpoint(&"eden_completed")
	SaveManager.mark_level_completed(&"eden")
	arena.cancel()
	SceneFlow.change_scene("res://scenes/ui/main_menu.tscn")

func _exit_tree() -> void:
	if is_instance_valid(arena): arena.cancel()
