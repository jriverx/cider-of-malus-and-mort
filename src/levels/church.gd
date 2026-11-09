extends Node2D

@export var recovery_bounds := Rect2(-64, -512, 3968, 1612)
@export var devil_fly_scene: PackedScene
@export var moth_scene: PackedScene
@export var small_arachnid_scene: PackedScene
@export var medium_arachnid_scene: PackedScene
@export var large_arachnid_scene: PackedScene
@export var boss_arena_scene: PackedScene
@export var moth_spawn_shift := Vector2(0, 100)
@export var ground_spawn_shift := Vector2(0, 184)
@export var ground_enemy_bounds := Rect2(128, 0, 3584, 640)
@export var small_arachnid_spawn_shape: Shape2D
@export var medium_arachnid_spawn_shape: Shape2D
@export var large_arachnid_spawn_shape: Shape2D
@export var enemy_flight_bounds := Rect2(64, 128, 3712, 464)
@export var enemy_spawn_shape: Shape2D
@export var spawn_offset := Vector2(0, -13)
@export var minimum_spawn_distance: float = 224.0

@onready var elizabeth: Elizabeth = $Elizabeth
@onready var camera: Camera2D = $Elizabeth/Camera2D
@onready var hud: ForestHUD = $Interface
@onready var start: Marker2D = $Start
var _spawn_pending: bool = false
var _boss_arena: SpectralSpiderArena
var _boss_snapshot: Dictionary = {}
var _boss_rewarded: bool = false
var _light_lesson_shown: bool = false


func _ready() -> void:
	elizabeth.hearts_changed.connect(hud.get_node("HeartHUD").set_hearts)
	elizabeth.healing_charges_changed.connect(hud.set_healing)
	elizabeth.died.connect(_on_player_died)
	hud.get_node("HeartHUD").set_hearts(elizabeth.current_hearts, elizabeth.maximum_hearts)
	hud.set_healing(elizabeth.current_healing_charges, elizabeth.maximum_healing_charges)
	hud.show_equipment(true)
	hud.notice.hide()
	hud.clear_messages()
	hud.set_objective("")
	hud.suppressed = true


func _physics_process(_delta: float) -> void:
	if is_instance_valid(_boss_arena): return
	if not _light_lesson_shown and elizabeth.room_light.available() and not elizabeth.dead:
		_light_lesson_shown = true
		# Temporary Church test: do not write tutorials into the campaign save.
		PlayerGuide.request_lesson(&"room_light", hud, false)
	if elizabeth.dead or recovery_bounds.has_point(elizabeth.global_position):
		return
	var pound_wait: float = elizabeth.ground_pound.remaining
	var poison_wait: float = elizabeth.venom.remaining
	elizabeth.respawn_at(start.global_position, elizabeth.current_hearts, elizabeth.current_healing_charges)
	elizabeth.ground_pound.remaining = pound_wait
	elizabeth.venom.remaining = poison_wait
	camera.reset_smoothing()
	camera.force_update_scroll()


func _on_player_died() -> void:
	if is_instance_valid(_boss_arena): _boss_arena.stop()
	for enemy: Node in $Enemies.get_children():
		if enemy.has_method("suspend_attacks"): enemy.suspend_attacks()
	await elizabeth.art.animation_finished
	SceneFlow.show_defeat(scene_file_path)


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	var key: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	if key == KEY_R and is_instance_valid(_boss_arena):
		if not get_tree().paused and not elizabeth.dead and not _boss_arena.is_departing():
			get_viewport().set_input_as_handled()
			_leave_boss.call_deferred()
		return
	if key in [KEY_6, KEY_KP_6]:
		if get_tree().paused or elizabeth.dead or not elizabeth.controls_enabled or SceneFlow.blocks_pause() or PlayerGuide.opened: return
		get_viewport().set_input_as_handled()
		if not is_instance_valid(_boss_arena): _begin_boss.call_deferred()
		return
	if is_instance_valid(_boss_arena): return
	if key not in [KEY_1, KEY_KP_1, KEY_2, KEY_KP_2, KEY_3, KEY_KP_3, KEY_4, KEY_KP_4, KEY_5, KEY_KP_5]: return
	if get_tree().paused or elizabeth.dead or not elizabeth.controls_enabled or SceneFlow.blocks_pause() or PlayerGuide.opened: return
	var selected: PackedScene = devil_fly_scene
	var shift := Vector2.ZERO
	match key:
		KEY_2, KEY_KP_2:
			selected = moth_scene
			shift = moth_spawn_shift
		KEY_3, KEY_KP_3:
			selected = small_arachnid_scene
			shift = ground_spawn_shift
		KEY_4, KEY_KP_4:
			selected = medium_arachnid_scene
			shift = ground_spawn_shift
		KEY_5, KEY_KP_5:
			selected = large_arachnid_scene
			shift = ground_spawn_shift
	if selected == null: return
	get_viewport().set_input_as_handled()
	if _spawn_pending: return
	_spawn_pending = true
	_spawn_enemy.call_deferred(selected, shift)


func _spawn_enemy(selected: PackedScene = null, shift: Vector2 = Vector2.ZERO) -> void:
	_spawn_pending = false
	if selected == null: selected = devil_fly_scene
	if is_instance_valid(_boss_arena): return
	if get_tree().paused or elizabeth.dead or not elizabeth.controls_enabled or selected == null or enemy_spawn_shape == null: return
	var ground_enemy: bool = selected in [small_arachnid_scene, medium_arachnid_scene, large_arachnid_scene]
	var shape: Shape2D = enemy_spawn_shape
	if selected == small_arachnid_scene: shape = small_arachnid_spawn_shape
	elif selected == medium_arachnid_scene: shape = medium_arachnid_spawn_shape
	elif selected == large_arachnid_scene: shape = large_arachnid_spawn_shape
	if shape == null: return
	var offset: Vector2 = Vector2(0, -shape.get_rect().size.y * 0.5 - 1) if ground_enemy else spawn_offset
	var view_size: Vector2 = get_viewport_rect().size / camera.zoom
	var view := Rect2(camera.get_screen_center_position() - view_size * 0.5, view_size).grow(-32)
	var candidates: Array[Node] = $SpawnPoints.get_children()
	candidates.sort_custom(func(a: Node2D, b: Node2D) -> bool:
		var a_front: bool = (a.global_position.x - elizabeth.global_position.x) * elizabeth.facing > 0
		var b_front: bool = (b.global_position.x - elizabeth.global_position.x) * elizabeth.facing > 0
		if a_front != b_front: return a_front
		return absf(a.global_position.x - elizabeth.global_position.x) < absf(b.global_position.x - elizabeth.global_position.x))
	for marker: Marker2D in candidates:
		var point: Vector2 = marker.global_position + shift
		var rectangle := Rect2(point + offset + shape.get_rect().position, shape.get_rect().size)
		if not view.encloses(rectangle) or absf(point.x - elizabeth.global_position.x) < minimum_spawn_distance: continue
		var query := PhysicsShapeQueryParameters2D.new()
		query.shape = shape
		query.transform = Transform2D(0, point + offset)
		query.collision_mask = 1 | 2 | 8
		if not get_world_2d().direct_space_state.intersect_shape(query, 16).is_empty(): continue
		var occupied: bool = false
		for enemy: Node in $Enemies.get_children():
			if enemy.has_method("occupied_rect") and rectangle.intersects(enemy.occupied_rect()):
				occupied = true
				break
		if occupied: continue
		var insect := selected.instantiate() as CharacterBody2D
		insect.position = $Enemies.to_local(point)
		if ground_enemy: insect.set("movement_bounds", ground_enemy_bounds)
		else: insect.set("flight_bounds", enemy_flight_bounds)
		insect.set("cleanup_y", recovery_bounds.end.y)
		insect.set("initial_direction", -1 if point.x > elizabeth.global_position.x else 1)
		$Enemies.add_child(insect)
		$LightRoom.refresh_enemies()
		return


func _begin_boss() -> void:
	if is_instance_valid(_boss_arena) or boss_arena_scene == null or elizabeth.dead or get_tree().paused: return
	_boss_snapshot = {"position": elizabeth.global_position, "hearts": elizabeth.current_hearts,
		"charges": elizabeth.current_healing_charges, "maximum": elizabeth.maximum_hearts,
		"facing": elizabeth.facing, "pound": elizabeth.ground_pound.remaining,
		"venom": elizabeth.venom.remaining, "modes": {}}
	for name: String in ["Background", "Terrain", "Enemies", "Pickups", "SpawnPoints", "LightRoom"]:
		var node: Node2D = get_node(name)
		_boss_snapshot.modes[name] = node.process_mode
		node.process_mode = Node.PROCESS_MODE_DISABLED
		node.hide()
	elizabeth.room_light.enabled = false
	camera.enabled = false
	_boss_arena = boss_arena_scene.instantiate() as SpectralSpiderArena
	_boss_arena.position = Vector2(0, 2048)
	add_child(_boss_arena)
	_boss_arena.encounter_finished.connect(_reward_boss)
	_boss_arena.start(elizabeth)


func _reward_boss() -> void:
	if _boss_rewarded or not is_instance_valid(_boss_arena) or not _boss_arena.completed or elizabeth.dead: return
	_boss_rewarded = true
	elizabeth.grant_heart_upgrade(elizabeth.maximum_hearts + 1)
	hud.set_objective(_boss_arena.exit_objective)


func _leave_boss() -> void:
	if not is_instance_valid(_boss_arena) or elizabeth.dead: return
	var completed: bool = _boss_arena.completed
	var hearts: int = elizabeth.current_hearts if completed else int(_boss_snapshot.hearts)
	var charges: int = elizabeth.current_healing_charges if completed else int(_boss_snapshot.charges)
	var pound: float = elizabeth.ground_pound.remaining if completed else float(_boss_snapshot.pound)
	var venom: float = elizabeth.venom.remaining if completed else float(_boss_snapshot.venom)
	_boss_arena.stop()
	_boss_arena.camera.enabled = false
	_boss_arena.queue_free()
	_boss_arena = null
	hud.set_objective("")
	for name: String in _boss_snapshot.modes:
		var node: Node2D = get_node(name)
		node.process_mode = _boss_snapshot.modes[name]
		node.show()
	elizabeth.respawn_at(_boss_snapshot.position, hearts, charges)
	elizabeth.ground_pound.remaining = pound
	elizabeth.venom.remaining = venom
	elizabeth.controls_enabled = true
	elizabeth._set_facing(int(_boss_snapshot.facing))
	elizabeth.room_light.enabled = true
	camera.enabled = true
	camera.make_current()
	camera.reset_smoothing()
	camera.force_update_scroll()
