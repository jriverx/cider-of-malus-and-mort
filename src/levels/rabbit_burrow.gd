extends Node2D

@export var recovery_bounds := Rect2(-256, -800, 32512, 2200)
@export_range(1, 300, 1) var tree_interaction_distance: float = 96.0
@export_group("Instrucciones del bosque")
@export_range(1.0, 5.0, 0.1) var minimum_dash_hint_time: float = 2.0
@export var tutorial_hints: Dictionary[StringName, String] = {
	&"walk": "Presiona D para caminar · A para regresar",
	&"crouch": "Mantén S para agacharte y usa A/D para avanzar",
	&"jump": "Presiona Espacio para saltar",
	&"swim": "Usa A/D para nadar y Espacio para salir del agua",
	&"dash": "Presiona Shift para hacer un dash"
}
@onready var elizabeth: Elizabeth = $Elizabeth
@onready var camera: Camera2D = $Elizabeth/Camera2D
@onready var hud: ForestHUD = $Interface
@onready var hearts: HeartHUD = $Interface/HeartHUD
@onready var tree: Marker2D = $Ending/Interaction
@onready var hint: Node2D = $Ending/InteractionHint
@onready var quest: BurrowQuest = $Quest
@onready var royal: RoyalBurrow = $Royal
var progress: Dictionary = {}
var _restoring: bool = false
var _interaction_armed: bool = false
var _walked: float = 0.0
var _crawled: float = 0.0
var _swam: bool = false
var _jumped: bool = false
var _jump_from_x: float = 0.0
var _was_grounded: bool = false
var _available_hints: Array[StringName] = [&"walk"]
var _acorn_hint_tree: AcornEmitter
var _shown_acorn_hints: Dictionary = {}
var _acorn_hint_elapsed: float = 0.0
var _acorn_dash_performed: bool = false

func interaction_context() -> Dictionary:
	if _restoring or not elizabeth.controls_enabled or hud.notice.visible: return {}
	if quest.sector == &"forest":
		return {"hero": elizabeth, "candidates": [tree], "target": tree if _can_examine() else null}
	if quest.busy or royal.busy or royal.reader.opened: return {}
	var candidates: Array = []
	var target: Node2D
	match quest.sector:
		&"galleries":
			candidates = [$Galleries/HouseDoor]
			target = quest._target()
		&"house":
			candidates = [quest.npc, $QuestHouse/ExitDoor]
			target = quest._target()
		&"mouse_house":
			candidates = [royal.mouse if royal.mouse.visible else royal.note, $MouseHouse/ExitDoor]
			target = royal._target()
		&"royal":
			candidates = [$RoyalGallery/HouseDoor]
			if not royal.door.is_open and not royal.door.opening and not royal.arena.active: candidates.append(royal.door)
			candidates.append_array($RoyalGallery/Papers.get_children())
			if is_instance_valid(royal.king) and royal.king.ready_to_talk: candidates.append(royal.king)
			target = royal._target()
	return {"hero": elizabeth, "candidates": candidates, "target": target}

func _ready() -> void:
	elizabeth.controls_enabled = false
	elizabeth.hearts_changed.connect(hearts.set_hearts)
	elizabeth.died.connect(_on_player_died)
	elizabeth.water_entered.connect(_on_water_entered)
	hud.continue_requested.connect(_on_notice_continue)
	hud.thought_started.connect(_on_thought_started)
	for trigger: ForestTrigger in $Messages.get_children():
		trigger.activated.connect(_on_trigger)
	for checkpoint: LevelCheckpoint in $Checkpoints.get_children():
		checkpoint.reached.connect(_on_checkpoint_reached)
	for emitter: AcornEmitter in $Hazards.get_children():
		emitter.started_falling.connect(_on_acorns_started.bind(emitter))
	quest.setup(self)
	royal.setup(self)
	_restore_save()
	hearts.set_hearts(elizabeth.current_hearts, elizabeth.maximum_hearts)
	if SaveManager.notice_shown:
		hud.notice.hide()
		_start_play.call_deferred()
	else:
		hud.show_notice()

func _on_notice_continue() -> void:
	hud.notice.hide()
	SaveManager.notice_shown = true
	while Input.is_action_pressed("ui_accept") or Input.is_action_pressed("jump") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		await get_tree().process_frame
	await get_tree().process_frame
	get_viewport().gui_release_focus()
	_start_play()

func _start_play() -> void:
	if _restoring: return
	elizabeth.controls_enabled = true
	if not SaveManager.has_save() or SaveManager.level_path() != SaveManager.DEFAULT_LEVEL: _on_checkpoint_reached(&"forest_start")

func _checkpoint(id: StringName) -> LevelCheckpoint:
	for checkpoint: LevelCheckpoint in $Checkpoints.get_children():
		if checkpoint.checkpoint_id == id: return checkpoint
	return null

func _restore_save() -> void:
	var saved: Dictionary = SaveManager.snapshot()
	if saved.is_empty() or saved.get("level") != SaveManager.DEFAULT_LEVEL: return
	progress = saved.progress.duplicate(true)
	# Restore capacity before any sector clamps the saved current health.
	if progress.get("double_jump", false): elizabeth.maximum_hearts = 4
	quest.restore(saved)
	royal.restore(saved)
	var point: LevelCheckpoint = _checkpoint(StringName(saved.checkpoint))
	if point == null: return
	elizabeth.respawn_at(point.respawn.global_position, saved.hearts, saved.charges)
	var rank: int = SaveManager.CHECKPOINTS.find(StringName(saved.checkpoint))
	for checkpoint: LevelCheckpoint in $Checkpoints.get_children():
		checkpoint.activated = SaveManager.CHECKPOINTS.find(checkpoint.checkpoint_id) <= rank
	for trigger: ForestTrigger in $Messages.get_children():
		if trigger.kind == 0:
			trigger.consumed = progress.get("queued_" + str(trigger.message_id), false)
			if trigger.consumed and not progress.get("seen_" + str(trigger.message_id), false):
				hud.queue_thought(str(trigger.message_id), trigger.text)
		else:
			trigger.consumed = progress.get(trigger.message_id, false)
	camera.reset_smoothing()
	camera.force_update_scroll()

func _on_checkpoint_reached(id: StringName) -> void:
	if _restoring or not elizabeth.controls_enabled: return
	SaveManager.reach_checkpoint(id, elizabeth, progress)

func _on_trigger(trigger: ForestTrigger) -> void:
	if trigger.kind == 0:
		var key: String = "queued_" + str(trigger.message_id)
		if progress.get(key, false): return
		progress[key] = true
		hud.queue_thought(str(trigger.message_id), trigger.text)
	else:
		_request_hint(trigger.message_id)

func _on_thought_started(id: String) -> void:
	if id != "tree": progress["seen_" + id] = true

func _request_hint(id: StringName) -> void:
	if not progress.get(id, false) and not id in _available_hints: _available_hints.append(id)

func _complete(id: StringName) -> void:
	progress[id] = true
	_available_hints.erase(id)

func _on_water_entered() -> void:
	_swam = false
	_request_hint(&"swim")
	# A swimming escape also teaches the same jump input.
	_jump_from_x = elizabeth.global_position.x

func _on_acorns_started(emitter: AcornEmitter) -> void:
	if _shown_acorn_hints.has(emitter): return
	_shown_acorn_hints[emitter] = true
	_acorn_hint_tree = emitter
	_acorn_hint_elapsed = 0.0
	_acorn_dash_performed = false

func _update_acorn_hint(delta: float, moving: float) -> bool:
	if not is_instance_valid(_acorn_hint_tree): return false
	if absf(elizabeth.global_position.x - _acorn_hint_tree.global_position.x) > _acorn_hint_tree.activation_distance:
		_acorn_hint_tree = null
		return false
	_acorn_hint_elapsed += delta
	if elizabeth.action == &"dash" and moving > 0.1: _acorn_dash_performed = true
	if _acorn_dash_performed and _acorn_hint_elapsed >= minimum_dash_hint_time:
		_complete(&"dash")
		_acorn_hint_tree = null
		return false
	return true

func _physics_process(delta: float) -> void:
	if _restoring or not elizabeth.controls_enabled:
		hint.hide()
		return
	if not recovery_bounds.has_point(elizabeth.global_position):
		_restoring = true
		_reload_level.call_deferred()
		return
	if ControlScheme.interaction_released(): _interaction_armed = true
	if quest.sector != &"forest": return
	var moving: float = absf(elizabeth.actual_motion.x) * delta
	if elizabeth.is_on_floor():
		_walked += moving
		if _walked >= 70: _complete(&"walk")
		if elizabeth.crouched:
			_crawled += moving
			if _crawled >= 70: _complete(&"crouch")
		if not _was_grounded and _jumped:
			if absf(elizabeth.global_position.x - _jump_from_x) >= 40: _complete(&"jump")
			if _swam: _complete(&"swim")
			_jumped = false
	if Input.is_action_just_pressed("jump") and (elizabeth.is_on_floor() or elizabeth.is_swimming()):
		_jumped = true
		_jump_from_x = elizabeth.global_position.x
	if elizabeth.action in [&"jump_start", &"water_exit"] and elizabeth.velocity.y < 0:
		if not _jumped:
			_jumped = true
			_jump_from_x = elizabeth.global_position.x
	if elizabeth.is_swimming() and moving > 0.1: _swam = true
	if elizabeth.action == &"dash" and moving > 0.1: _complete(&"dash")
	_was_grounded = elizabeth.is_on_floor()
	var selected: StringName = &""
	for id: StringName in [&"swim", &"crouch", &"jump", &"dash", &"walk"]:
		if id in _available_hints and not progress.get(id, false):
			if id == &"swim" and not elizabeth.is_swimming(): continue
			selected = id
			break
	# Falling acorns must introduce Shift even if dash was tried earlier, or
	# an optional earlier lesson is still pending. Require a dash in this zone.
	if _update_acorn_hint(delta, moving): selected = &"dash"
	hud.hint = tutorial_hints.get(selected, "")
	hint.visible = _can_examine()
	if hint.visible: hud.show_lesson(&"interact")

func _can_examine() -> bool:
	return quest.sector == &"forest" and not _restoring and elizabeth.controls_enabled and not elizabeth.dead and not elizabeth.is_stunned() and elizabeth.is_on_floor() and elizabeth.action == &"" and not elizabeth.is_swimming() and elizabeth.global_position.distance_to(tree.global_position) <= tree_interaction_distance

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(ControlScheme.interaction_action(elizabeth)) or event.is_echo() or not _interaction_armed: return
	_interaction_armed = false
	if _restoring or get_tree().paused: return
	if quest.sector in [&"royal", &"mouse_house"]:
		get_viewport().set_input_as_handled()
		royal.interact()
		return
	if quest.sector != &"forest":
		get_viewport().set_input_as_handled()
		quest.interact()
		return
	if not _can_examine(): return
	get_viewport().set_input_as_handled()
	quest.enter_burrow()

func _on_player_died() -> void:
	if _restoring: return
	_restoring = true
	hud.clear_messages()
	hint.hide()
	$Hazards.process_mode = Node.PROCESS_MODE_DISABLED
	quest.enemies.process_mode = Node.PROCESS_MODE_DISABLED
	royal.stop_risks()
	await elizabeth.art.animation_finished
	SceneFlow.show_defeat(scene_file_path)

func _reload_level() -> void:
	await SceneFlow.change_scene(scene_file_path)
