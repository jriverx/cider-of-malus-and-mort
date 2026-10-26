extends CanvasLayer

@export_file("*.tscn") var main_menu_path: String = "res://scenes/ui/main_menu.tscn"

@onready var overlay: Control = $Overlay
@onready var buttons: CenterContainer = $Overlay/Buttons
@onready var options: Control = $Overlay/Options

var _resuming: bool = false


func _ready() -> void:
	overlay.hide()
	$Overlay/Buttons/List/Resume.pressed.connect(resume_game)
	$Overlay/Buttons/List/Options.pressed.connect(_show_options)
	$Overlay/Buttons/List/MainMenu.pressed.connect(_leave_to_menu)
	$Overlay/Buttons/List/Quit.pressed.connect(func() -> void: get_tree().quit())
	options.back_requested.connect(_back_from_options)


func _input(event: InputEvent) -> void:
	if get_tree().root.get_meta("lore_reader_open", false): return
	if not event.is_action_pressed("ui_cancel") or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	if _resuming:
		return
	if not overlay.visible:
		pause_game()
	elif options.visible:
		_back_from_options()
	else:
		resume_game()


func pause_game() -> void:
	if overlay.visible:
		return
	get_tree().paused = true
	options.hide()
	buttons.show()
	overlay.show()
	$Overlay/Buttons/List/Resume.grab_focus()


func resume_game() -> void:
	if _resuming or not overlay.visible:
		return
	_resuming = true
	# Keep the tree paused until navigation keys can no longer trigger an action.
	while Input.is_action_pressed("ui_accept") or Input.is_action_pressed("ui_cancel") or Input.is_action_pressed("attack") or Input.is_action_pressed("jump") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		await get_tree().process_frame
	await get_tree().process_frame
	get_viewport().gui_release_focus()
	overlay.hide()
	get_tree().paused = false
	_resuming = false


func _show_options() -> void:
	if _resuming:
		return
	buttons.hide()
	options.show()
	options.focus_first()


func _back_from_options() -> void:
	options.hide()
	buttons.show()
	$Overlay/Buttons/List/Options.grab_focus()


func _leave_to_menu() -> void:
	if _resuming:
		return
	_resuming = true
	get_tree().paused = false
	get_tree().change_scene_to_file(main_menu_path)
