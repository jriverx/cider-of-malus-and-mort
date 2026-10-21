extends Control

signal level_selected(scene_path: String)
signal back_requested

@export_file("*.tscn") var level_scene_path: String = "res://scenes/testing/elizabeth_preview.tscn"


func _ready() -> void:
	$Center/Buttons/Level.pressed.connect(func() -> void: level_selected.emit(level_scene_path))
	$Center/Buttons/Back.pressed.connect(func() -> void: back_requested.emit())


func focus_first() -> void:
	$Center/Buttons/Level.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		back_requested.emit()
