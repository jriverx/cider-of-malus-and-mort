extends Node

signal loading_started(path: String)
signal loading_finished(path: String, success: bool)
signal defeat_shown

@export_range(0.0, 2.0, 0.05) var minimum_loading_time: float = 0.85
@export_file("*.tscn") var main_menu_path: String = "res://scenes/ui/main_menu.tscn"
@onready var loading: CanvasLayer = $LoadingScreen
@onready var defeat: CanvasLayer = $DefeatMenu
var loading_active: bool = false
var defeat_active: bool = false
var _retry_path: String = ""
var _retry_healing_charges: int = -1

func _ready() -> void:
	loading.hide()
	defeat.hide()
	$DefeatMenu/Overlay/Center/List/Retry.pressed.connect(_retry)
	$DefeatMenu/Overlay/Center/List/MainMenu.pressed.connect(_leave)
	$DefeatMenu/Overlay/Center/List/Quit.pressed.connect(func(): get_tree().quit())
	SaveManager.save_changed.connect(_on_save_changed)

func _on_save_changed() -> void:
	if not SaveManager.has_save():
		_retry_path = ""
		_retry_healing_charges = -1

func blocks_pause() -> bool:
	return loading_active or defeat_active

func _input(event: InputEvent) -> void:
	ControlScheme.observe_input(event)
	# Neither Escape nor a gameplay action can dismiss death or leak through
	# the loading screen. Let defeat buttons keep their normal UI navigation.
	if loading_active or (defeat_active and event.is_action("ui_cancel")):
		get_viewport().set_input_as_handled()

func show_defeat(level_path: String, saved_charges: int = -1) -> void:
	if blocks_pause(): return
	_retry_path = level_path
	var hero: Node = get_tree().current_scene.get_node_or_null("Elizabeth")
	_retry_healing_charges = int(hero.current_healing_charges) if hero != null else -1
	if saved_charges >= 0: _retry_healing_charges = saved_charges
	SaveManager.notice_shown = true
	defeat_active = true
	get_tree().paused = true
	defeat.show()
	$DefeatMenu/Overlay/Center/List/Retry.grab_focus()
	defeat_shown.emit()

func _retry() -> void:
	await change_scene(_retry_path)

func _leave() -> void:
	await change_scene(main_menu_path)

func _navigation_held() -> bool:
	return ControlScheme.held_navigation()

func change_scene(path: String) -> Error:
	if loading_active: return ERR_BUSY
	var was_paused: bool = get_tree().paused
	var was_defeated: bool = defeat_active
	loading_active = true
	defeat.hide()
	loading.show()
	loading.set_progress(0.0)
	get_viewport().gui_release_focus()
	get_tree().paused = true
	loading_started.emit(path)
	var started: int = Time.get_ticks_msec()
	# Draw the overlay before requesting resources or instantiating a level.
	await get_tree().process_frame
	await get_tree().process_frame
	var error: Error = ResourceLoader.load_threaded_request(path, "PackedScene")
	var scene: PackedScene
	if error == OK:
		while true:
			var progress: Array = []
			var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(path, progress)
			if not progress.is_empty(): loading.set_progress(float(progress[0]) * 0.92)
			if status == ResourceLoader.THREAD_LOAD_LOADED:
				scene = ResourceLoader.load_threaded_get(path) as PackedScene
				if scene == null: error = ERR_INVALID_DATA
				break
			if status in [ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE]:
				error = ERR_CANT_OPEN
				break
			await get_tree().process_frame
	while float(Time.get_ticks_msec() - started) / 1000.0 < minimum_loading_time:
		await get_tree().process_frame
	if error == OK:
		error = get_tree().change_scene_to_packed(scene)
		if error == OK:
			await get_tree().scene_changed
			get_tree().paused = true
			# A retry restores exactly three lives without rewriting checkpoint
			# resources or removing the fourth/fifth heart capacity rewards.
			if path == _retry_path and _retry_healing_charges >= 0:
				var hero: Node = get_tree().current_scene.get_node_or_null("Elizabeth")
				if hero != null and hero.has_method("respawn_at"):
					hero.respawn_at(hero.global_position, mini(3, hero.maximum_hearts), _retry_healing_charges)
					_retry_healing_charges = -1
			loading.set_progress(1.0)
			while loading.displayed_progress < 1.0: await get_tree().process_frame
			await get_tree().create_timer(0.15, true).timeout
			await get_tree().process_frame
			while _navigation_held(): await get_tree().process_frame
			await get_tree().process_frame
	loading.hide()
	loading_active = false
	if error == OK:
		defeat_active = false
		get_tree().paused = false
	else:
		get_tree().paused = was_paused
		if was_defeated:
			defeat.show()
			$DefeatMenu/Overlay/Center/List/Retry.grab_focus()
		push_error("No se pudo cargar la escena: %s (%s)" % [path, error_string(error)])
	loading_finished.emit(path, error == OK)
	return error
