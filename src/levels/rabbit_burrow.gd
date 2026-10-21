extends Node2D

@export var recovery_bounds: Rect2 = Rect2(900, 0, 8900, 5000)
@export_range(1, 300, 1) var door_interaction_distance: float = 96.0

@onready var elizabeth: Elizabeth = $Start/Elizabeth
@onready var camera: Camera2D = $Start/Elizabeth/Camera2D
@onready var hearts: HeartHUD = $Interface/HUD/HeartHUD
@onready var healing_count: Label = $Interface/HUD/HealingStatus/Count
@onready var key_icon: TextureRect = $Interface/HUD/KeyIcon
@onready var house: Node2D = $Rooms/Room02
@onready var outside_door: Node2D = $Rooms/Room01/HouseDoor
@onready var inside_door: Node2D = $Rooms/Room02/ExitDoor
@onready var outside_arrival: Marker2D = $Rooms/Room01/HouseArrival
@onready var inside_arrival: Marker2D = $Rooms/Room02/Arrival
@onready var house_view: Marker2D = $Rooms/Room02/ViewCenter
@onready var entrance: BurrowEntrance = $Entry/TreeEntrance
@onready var rabbit: BurrowRabbit = $Rooms/Room02/Rabbit
@onready var first_hatch: BurrowGate = $Connections/Drop01To03/Hatch
@onready var royal_hatch: BurrowGate = $Connections/Drop07To09/Hatch
@onready var royal_door: BurrowGate = $Connections/RoyalDoor
@onready var royal_key: RoyalKey = $Rooms/Room08/RoyalKey
@onready var hint: Node2D = $InteractionHint
@onready var arena: RabbitKingArena = $Rooms/Room10/RabbitKingArena
@onready var guardians: Node2D = $Rooms/Room09/Enemies
@onready var notice: PanelContainer = $Interface/Notice

var inside_house: bool = false
var spoken_to_rabbit: bool = false
var has_royal_key: bool = false
var guardians_cleared: bool = false
var _remaining_guardians: int = 3
var _restoring: bool = false
var _notice_left: float = 0.0
var _interaction_armed: bool = true
var _outside_visibility: Dictionary = {}
var _camera_follow_position: Vector2
var _camera_smoothing: bool

func _ready() -> void:
	_camera_follow_position = camera.position
	_camera_smoothing = camera.position_smoothing_enabled
	_interaction_armed = not Input.is_action_pressed("interact")
	elizabeth.hearts_changed.connect(hearts.set_hearts)
	elizabeth.healing_charges_changed.connect(_update_healing_charges)
	rabbit.conversation_completed.connect(_on_conversation_completed)
	royal_key.collected.connect(_on_key_collected)
	hearts.set_hearts(elizabeth.current_hearts, elizabeth.maximum_hearts)
	_update_healing_charges(elizabeth.current_healing_charges, elizabeth.maximum_healing_charges)
	key_icon.hide()
	for checkpoint: LevelCheckpoint in get_tree().get_nodes_in_group("level_checkpoints"):
		if is_ancestor_of(checkpoint):
			checkpoint.reached.connect(_on_checkpoint_reached)
	for guardian: Node in guardians.get_children():
		guardian.died.connect(_on_guardian_died)
	elizabeth.died.connect(_on_player_died)
	arena.encounter_finished.connect(_on_encounter_finished)
	_restore_save()

func _physics_process(delta: float) -> void:
	if _restoring:
		return
	_notice_left = maxf(0.0, _notice_left - delta)
	notice.visible = _notice_left > 0.0
	if not Input.is_action_pressed("interact"):
		_interaction_armed = true
	if not recovery_bounds.has_point(elizabeth.global_position):
		_restoring = true
		_freeze_enemies()
		_reload_level.call_deferred()
		return
	if inside_house:
		camera.global_position = house_view.global_position
		camera.force_update_scroll()
	var target: Node2D = _interaction_target() if _can_interact() else null
	hint.visible = target != null
	if target != null:
		hint.global_position = target.get_node("HintAnchor").global_position

func _can_interact() -> bool:
	for action_name: StringName in [elizabeth.jump_action, elizabeth.attack_action, elizabeth.dash_action, elizabeth.healing_action]:
		if Input.is_action_just_pressed(action_name):
			return false
	return not get_tree().paused and not elizabeth.dead and not elizabeth.is_stunned() and elizabeth.is_on_floor() and elizabeth.action == &"" and elizabeth.active_ladder == null

func _interaction_target() -> Node2D:
	var candidates: Array[Node2D] = []
	if inside_house:
		if rabbit.talking:
			return rabbit if elizabeth.global_position.distance_to(rabbit.global_position) <= rabbit.interaction_distance else null
		candidates.assign([inside_door, rabbit])
	else:
		candidates.assign([entrance, outside_door])
		if not royal_door.is_open and not royal_door.opening and not royal_door.locked:
			candidates.append(royal_door)
	var nearest: Node2D
	var best_distance: float = INF
	for item: Node2D in candidates:
		var distance: float = elizabeth.global_position.distance_to(item.global_position)
		var reach: float = door_interaction_distance
		if item == entrance or item == rabbit or item == royal_door:
			reach = item.interaction_distance
		if distance <= reach and distance < best_distance:
			best_distance = distance
			nearest = item
	return nearest

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_released("interact"):
		_interaction_armed = true
		return
	if not event.is_action_pressed("interact") or event.is_echo() or not _interaction_armed:
		return
	_interaction_armed = false
	if not _can_interact():
		return
	var target: Node2D = _interaction_target()
	if target == null:
		return
	get_viewport().set_input_as_handled()
	if target == entrance:
		entrance.enter(elizabeth)
	elif target == rabbit:
		rabbit.interact(elizabeth)
	elif target == royal_door:
		if has_royal_key and guardians_cleared:
			royal_door.open()
		else:
			$Interface/Notice/Text.text = "Necesitas la llave real." if not has_royal_key else "Debes vencer a los tres guardianes."
			_notice_left = 2.5
			notice.show()
	else:
		_change_house()

func _change_house() -> void:
	rabbit.cancel_dialogue()
	var entering: bool = not inside_house
	elizabeth.global_position = inside_arrival.global_position if entering else outside_arrival.global_position
	elizabeth.velocity = Vector2.ZERO
	elizabeth.actual_motion = Vector2.ZERO
	_set_house_presentation(entering)
	camera.reset_smoothing()
	camera.force_update_scroll()

func _set_house_presentation(entering: bool) -> void:
	inside_house = entering
	house.visible = entering
	if entering:
		_outside_visibility.clear()
		var outside: Array[Node] = [$Entry, $Connections, $TerrainBodies]
		outside.append_array($Rooms.get_children())
		for item: Node in outside:
			if item is CanvasItem and item != house:
				_outside_visibility[item] = item.visible
				item.hide()
		camera.position_smoothing_enabled = false
		camera.global_position = house_view.global_position
	else:
		for item: CanvasItem in _outside_visibility:
			if is_instance_valid(item):
				item.visible = _outside_visibility[item]
		_outside_visibility.clear()
		camera.position = _camera_follow_position
		camera.position_smoothing_enabled = _camera_smoothing

func _on_conversation_completed() -> void:
	spoken_to_rabbit = true
	first_hatch.open()
	SaveManager.update_progress(_progress())

func _on_key_collected() -> void:
	has_royal_key = true
	key_icon.show()
	royal_hatch.open()
	_on_checkpoint_reached(&"key_refuge")

func _update_healing_charges(current: int, _maximum: int) -> void:
	healing_count.text = "× %d" % current

func _progress() -> Dictionary:
	return {&"spoken_to_rabbit": spoken_to_rabbit, &"has_royal_key": has_royal_key, &"guardians_cleared": guardians_cleared}

func _checkpoint(id: StringName) -> LevelCheckpoint:
	for item: LevelCheckpoint in get_tree().get_nodes_in_group("level_checkpoints"):
		if is_ancestor_of(item) and item.checkpoint_id == id:
			return item
	return null

func _on_checkpoint_reached(id: StringName) -> void:
	if elizabeth.dead or _restoring:
		return
	if id == &"king_arena" and (not has_royal_key or not guardians_cleared):
		_checkpoint(id).activated = false
		return
	SaveManager.reach_checkpoint(id, elizabeth, _progress())
	if id == &"king_arena":
		_start_encounter()

func _on_guardian_died() -> void:
	_remaining_guardians -= 1
	if _remaining_guardians <= 0 and not guardians_cleared:
		guardians_cleared = true
		SaveManager.update_progress(_progress())

func _restore_save() -> void:
	var saved: Dictionary = SaveManager.snapshot()
	if saved.is_empty() or saved.level != scene_file_path:
		return
	var progress: Dictionary = saved.progress
	spoken_to_rabbit = progress.get(&"spoken_to_rabbit", false)
	has_royal_key = progress.get(&"has_royal_key", false)
	guardians_cleared = progress.get(&"guardians_cleared", false)
	rabbit.completed = spoken_to_rabbit
	first_hatch.set_open_state(spoken_to_rabbit)
	royal_hatch.set_open_state(has_royal_key)
	key_icon.visible = has_royal_key
	if has_royal_key:
		royal_key.taken = true
		royal_key.hide()
		royal_key.set_deferred("monitoring", false)
	if guardians_cleared:
		_remaining_guardians = 0
		for guardian: Node in guardians.get_children():
			guardian.process_mode = Node.PROCESS_MODE_DISABLED
			guardian.queue_free()
	var id := StringName(saved.checkpoint)
	var point: LevelCheckpoint = _checkpoint(id)
	if point == null:
		return
	var rank: int = SaveManager.CHECKPOINTS.find(id)
	for earlier: StringName in SaveManager.CHECKPOINTS:
		var marker: LevelCheckpoint = _checkpoint(earlier)
		if marker != null and SaveManager.CHECKPOINTS.find(earlier) <= rank:
			marker.activated = true
	if id == &"house":
		_set_house_presentation(true)
	elizabeth.respawn_at(point.respawn.global_position, int(saved.hearts), int(saved.charges))
	camera.reset_smoothing()
	camera.force_update_scroll()
	if id == &"king_arena":
		_start_encounter.call_deferred()

func _start_encounter() -> void:
	if arena.started or _restoring:
		return
	royal_door.locked = true
	royal_door.close()
	arena.start(elizabeth)

func _on_encounter_finished() -> void:
	royal_door.locked = false
	royal_door.open()

func _on_player_died() -> void:
	if _restoring:
		return
	_restoring = true
	hint.hide()
	rabbit.cancel_dialogue()
	_freeze_enemies()
	await elizabeth.art.animation_finished
	_reload_level.call_deferred()

func _freeze_enemies() -> void:
	for enemy: Node in get_tree().get_nodes_in_group("enemies"):
		if not is_ancestor_of(enemy):
			continue
		if enemy.has_method("_stop_scream"):
			enemy.call("_stop_scream")
		enemy.process_mode = Node.PROCESS_MODE_DISABLED
	if is_instance_valid(arena.boss):
		arena.boss.cancel_attacks()

func _reload_level() -> void:
	get_tree().reload_current_scene()
