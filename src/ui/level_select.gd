extends Control

signal level_selected(scene_path: String)
signal back_requested

@export_file("*.tscn") var level_scene_path: String = "res://scenes/levels/rabbit_burrow.tscn"
@export_file("*.tscn") var blemios_scene_path: String = "res://scenes/levels/blemios_kingdom.tscn"
@export_file("*.tscn") var church_scene_path: String = "res://scenes/levels/church.tscn"
@export_file("*.tscn") var eden_scene_path: String = "res://scenes/levels/eden_garden.tscn"


func _ready() -> void:
	$Center/Buttons/Level.pressed.connect(func() -> void: level_selected.emit(level_scene_path))
	$Center/Buttons/Blemios.pressed.connect(func() -> void: level_selected.emit(blemios_scene_path))
	$Center/Buttons/Church.pressed.connect(func() -> void: level_selected.emit(church_scene_path))
	$Center/Buttons/Eden.pressed.connect(func() -> void: level_selected.emit(eden_scene_path))
	$Center/Buttons/Back.pressed.connect(func() -> void: back_requested.emit())


func focus_first() -> void:
	$Center/Buttons/Level.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		back_requested.emit()
