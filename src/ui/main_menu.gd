extends Control

@onready var home: MarginContainer = $Home
@onready var levels: Control = $LevelSelect
@onready var options: Control = $Options
@onready var play: Button = $Home/Columns/Buttons/Play
@onready var settings: Button = $Home/Columns/Buttons/Options

var _changing_scene: bool = false


func _ready() -> void:
	get_tree().paused = false
	play.pressed.connect(_show_levels)
	settings.pressed.connect(_show_options)
	$Home/Columns/Buttons/Quit.pressed.connect(func() -> void: get_tree().quit())
	levels.back_requested.connect(_back_from_levels)
	levels.level_selected.connect(_start_level)
	options.back_requested.connect(_back_from_options)
	play.grab_focus()


func _show_levels() -> void:
	home.hide()
	levels.show()
	levels.focus_first()


func _show_options() -> void:
	home.hide()
	$OptionsShade.show()
	options.show()
	options.focus_first()


func _back_from_levels() -> void:
	if _changing_scene:
		return
	levels.hide()
	home.show()
	play.grab_focus()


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
	var error: Error = get_tree().change_scene_to_file(scene_path)
	if error != OK:
		_changing_scene = false
		push_error("No se pudo abrir el nivel: %s" % error_string(error))
