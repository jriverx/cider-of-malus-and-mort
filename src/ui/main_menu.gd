extends Control

@export_file("*.tscn") var extras_scene_path: String = "res://scenes/ui/extras_menu.tscn"
@export var intro_scene: PackedScene

@onready var home: MarginContainer = $Home
@onready var levels: Control = $LevelSelect
@onready var options: Control = $Options
@onready var play: Button = $Home/Columns/Buttons/Play
@onready var settings: Button = $Home/Columns/Buttons/Options
@onready var extras_button: Button = $Home/Columns/Buttons/Extras
@onready var continue_button: Button = $Home/Columns/Buttons/Continue
@onready var new_game_button: Button = $Home/Columns/Buttons/NewGame
@onready var confirmation: Control = $NewGameConfirmation

var _changing_scene: bool = false
var _extras: Control

func _exit_tree() -> void:
	$MenuAmbience.stop()


func _ready() -> void:
	get_tree().paused = false
	play.pressed.connect(_start_new_game)
	continue_button.pressed.connect(func(): _start_level(SaveManager.level_path()))
	new_game_button.pressed.connect(_show_new_game_confirmation)
	$NewGameConfirmation/Center/Panel/List/Cancel.pressed.connect(_cancel_new_game)
	$NewGameConfirmation/Center/Panel/List/Confirm.pressed.connect(_confirm_new_game)
	settings.pressed.connect(_show_options)
	extras_button.pressed.connect(_show_extras)
	$Home/Columns/Buttons/Quit.pressed.connect(func() -> void: get_tree().quit())
	levels.back_requested.connect(_back_from_levels)
	levels.level_selected.connect(_start_level)
	options.back_requested.connect(_back_from_options)
	home.visibility_changed.connect(func():
		$HomeHints.visible = home.visible
		$HomeArtwork.visible = home.visible)
	_refresh_save_buttons()
	# Mouse users start without a preselected item. Tab/arrows/gamepad
	# choose a focus target when navigation actually begins.
	get_viewport().gui_release_focus()


func _start_new_game() -> void:
	home.hide()
	get_viewport().gui_release_focus()
	$MenuAmbience.stop()
	var intro := intro_scene.instantiate()
	intro.connect(&"completed", _show_levels, CONNECT_ONE_SHOT)
	add_child(intro)


func _show_levels() -> void:
	$MenuAmbience.play()
	levels.show()
	levels.focus_first()


func _show_options() -> void:
	home.hide()
	$OptionsShade.show()
	options.show()
	options.focus_first()


func _show_extras() -> void:
	if _changing_scene or is_instance_valid(_extras):
		return
	var scene := load(extras_scene_path) as PackedScene
	if scene == null:
		push_error("No se pudo abrir Extras")
		return
	_extras = scene.instantiate() as Control
	add_child(_extras)
	_extras.connect("back_requested", _back_from_extras)
	home.hide()


func _back_from_extras() -> void:
	if not is_instance_valid(_extras):
		return
	_extras.hide()
	_extras.queue_free()
	_extras = null
	home.show()
	extras_button.grab_focus()


func _back_from_levels() -> void:
	if _changing_scene:
		return
	levels.hide()
	home.show()
	_refresh_save_buttons()
	_first_button().grab_focus()


func _back_from_options() -> void:
	options.hide()
	$OptionsShade.hide()
	home.show()
	settings.grab_focus()


func _start_level(scene_path: String) -> void:
	if _changing_scene:
		return
	_changing_scene = true
	# Wait for UI activation to be released before gameplay can poll Space/J.
	while Input.is_action_pressed("ui_accept") or Input.is_action_pressed("attack") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		await get_tree().process_frame
	await get_tree().process_frame
	get_tree().paused = false
	SaveManager.begin_level_visit()
	var error: Error = await SceneFlow.change_scene(scene_path)
	if error != OK:
		_changing_scene = false
		push_error("No se pudo abrir el nivel: %s" % error_string(error))

func _first_button() -> Button:
	return new_game_button if SaveManager.has_save() else play

func _refresh_save_buttons() -> void:
	var exists: bool = SaveManager.has_save()
	play.visible = not exists
	continue_button.visible = exists
	continue_button.disabled = not exists
	new_game_button.visible = exists
	if exists:
		new_game_button.get_parent().move_child(new_game_button, 0)
	var buttons: Array[Button] = []
	if exists:
		buttons.assign([new_game_button, continue_button, settings, extras_button, $Home/Columns/Buttons/Quit])
	else:
		buttons.assign([play, settings, extras_button, $Home/Columns/Buttons/Quit])
	for i: int in buttons.size():
		buttons[i].focus_neighbor_top = buttons[i].get_path_to(buttons[(i - 1 + buttons.size()) % buttons.size()])
		buttons[i].focus_neighbor_bottom = buttons[i].get_path_to(buttons[(i + 1) % buttons.size()])
		buttons[i].focus_previous = buttons[i].focus_neighbor_top
		buttons[i].focus_next = buttons[i].focus_neighbor_bottom

func _show_new_game_confirmation() -> void:
	home.hide()
	confirmation.show()
	$NewGameConfirmation/Center/Panel/List/Text.text = "Se borrarán la partida y el progreso de los cuatro niveles. ¿Quieres empezar una nueva?"
	$NewGameConfirmation/Center/Panel/List/Cancel.grab_focus()

func _cancel_new_game() -> void:
	confirmation.hide()
	home.show()
	new_game_button.grab_focus()

func _confirm_new_game() -> void:
	if not SaveManager.clear_game():
		$NewGameConfirmation/Center/Panel/List/Text.text = "No se pudo borrar la partida. Inténtalo de nuevo."
		return
	confirmation.hide()
	_refresh_save_buttons()
	_start_new_game()

func _unhandled_input(event: InputEvent) -> void:
	if home.visible and get_viewport().gui_get_focus_owner() == null and not event.is_echo():
		if event.is_action_pressed("ui_down") or event.is_action_pressed("ui_up"):
			_first_button().grab_focus()
			get_viewport().set_input_as_handled()
			return
	if confirmation.visible and event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		_cancel_new_game()
