extends Node
## One complete tutorial area; the king's locked door does not end this chapter.
const UI = preload("res://src/ui/ui_theme.gd")
const SETTINGS = preload("res://src/app/base/burrow_preferences.gd")

@export var settings_path := "user://settings.cfg"
var preferences = SETTINGS.new()
var world: Node2D
var audio: Node
var screen := "main"
var options_origin := "main"
var dialogue_lines: Array[String] = []
var dialogue_index := 0
var dialogue_id := ""
var panels: Dictionary = {}
var focus_targets: Dictionary = {}
var volume_sliders: Dictionary = {}
var volume_labels: Dictionary = {}
var root_ui: Control
var menu_art: Control
var shade: ColorRect
var fullscreen_toggle: CheckButton
var minimap_toggle: CheckButton
var dialogue_text: Label
var dialogue_title: Label
var dialogue_button: Button
var settings_notice: Label
var quitting := false


func _build_ui() -> void:
	var menus := $MenuInterface
	for property in ["root_ui","menu_art","shade","fullscreen_toggle","minimap_toggle","dialogue_text","dialogue_title","dialogue_button","settings_notice"]:
		set(property, menus.get_node("%"+property.to_pascal_case()))
	for key in ["main","pause","options","dialogue","defeat","confirm_new","confirm_checkpoint","victory"]:
		panels[key] = menus.get_node("%"+key.to_pascal_case()+"Screen")
		var focus_name: String = "FullscreenToggle" if key == "options" else ("DialogueButton" if key == "dialogue" else key.to_pascal_case()+"Focus")
		focus_targets[key] = menus.get_node("%"+focus_name)
	for button in root_ui.find_children("*","Button",true,false):
		if button.has_meta("action"): button.pressed.connect(Callable(self,button.get_meta("action")))
	fullscreen_toggle.toggled.connect(_set_fullscreen)
	minimap_toggle.toggled.connect(_set_minimap)
	for key in ["music","ambience","effects"]:
		volume_sliders[key] = menus.get_node("%"+key.to_pascal_case()+"Volume")
		volume_labels[key] = menus.get_node("%"+key.to_pascal_case()+"Amount")
		volume_sliders[key].value_changed.connect(func(amount: float): _set_volume(key,amount))

func resume_game() -> void:
	show_screen("playing")

func cancel_new_game() -> void:
	if is_instance_valid(world): return_to_menu()
	else: show_screen("main")

func show_screen(value: String) -> void:
	screen = value
	for key in panels:
		panels[key].visible = key == value
	var in_game := is_instance_valid(world)
	menu_art.visible = not in_game
	shade.visible = in_game and value != "playing"
	get_tree().paused = in_game and value != "playing"
	if focus_targets.has(value):
		focus_targets[value].grab_focus()


func restart_game() -> void:
	start_game()


func return_to_menu() -> void:
	_clear_dialogue()
	if audio.has_method("stop_effects"):
		audio.stop_effects()
	if is_instance_valid(world):
		remove_child(world)
		world.queue_free()
		world = null
	audio.set_underground(false)
	show_screen("main")


func open_options() -> void:
	options_origin = screen
	fullscreen_toggle.set_pressed_no_signal(preferences.fullscreen)
	minimap_toggle.set_pressed_no_signal(preferences.show_minimap)
	for key in volume_sliders:
		var amount: float = preferences.get(key + "_volume")
		volume_sliders[key].set_value_no_signal(amount)
		volume_labels[key].text = "%d %%" % roundi(amount * 100)
	show_screen("options")


func close_options() -> void:
	show_screen(options_origin)


func _set_fullscreen(value: bool) -> void:
	preferences.fullscreen = value
	preferences.apply_display()
	_save_preferences()


func _set_minimap(value: bool) -> void:
	preferences.show_minimap = value
	if is_instance_valid(world):
		world.hud.set_minimap_visible(value)
	_save_preferences()


func _set_volume(key: String, amount: float) -> void:
	preferences.set(key + "_volume", clampf(amount, 0.0, 1.0))
	volume_labels[key].text = "%d %%" % roundi(amount * 100)
	audio.set_volumes(preferences.music_volume, preferences.ambience_volume, preferences.effects_volume)
	_save_preferences()


func _save_preferences() -> void:
	var result: Error = preferences.save_settings()
	settings_notice.text = "Preferencias guardadas." if result == OK else "No se pudieron guardar las preferencias."


func open_dialogue(speaker: String, lines: Array[String], conversation_id: String) -> void:
	if not is_instance_valid(world) or screen != "playing" or lines.is_empty():
		return
	dialogue_lines.assign(lines)
	dialogue_id = conversation_id
	dialogue_index = 0
	dialogue_title.text = speaker
	_update_dialogue()
	show_screen("dialogue")


func _update_dialogue() -> void:
	dialogue_text.text = dialogue_lines[dialogue_index]
	dialogue_button.text = "Terminar" if dialogue_index == dialogue_lines.size() - 1 else "Continuar"


func advance_dialogue() -> void:
	if screen != "dialogue":
		return
	dialogue_index += 1
	if dialogue_index >= dialogue_lines.size():
		var completed_id := dialogue_id
		_clear_dialogue()
		if is_instance_valid(world):
			world.dialogue_completed(completed_id)
		show_screen("playing")
	else:
		_update_dialogue()


func _clear_dialogue() -> void:
	dialogue_lines.clear()
	dialogue_index = 0
	dialogue_id = ""


func exit_game() -> void:
	if quitting:
		return
	quitting = true
	audio.stop_music()
	var until := Time.get_ticks_msec() + 200
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
	get_tree().quit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		exit_game()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.echo:
		return
	if screen == "dialogue" and (event.is_action_pressed("interact") or (event is InputEventKey and event.pressed and event.keycode == KEY_ENTER)):
		advance_dialogue()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause"):
		match screen:
			"playing": show_screen("pause")
			"pause": show_screen("playing")
			"options": close_options()
			"dialogue":
				_clear_dialogue()
				show_screen("playing")
		get_viewport().set_input_as_handled()


func start_game() -> void:
	# The campaign controller owns new-game confirmation and scene creation.
	pass
