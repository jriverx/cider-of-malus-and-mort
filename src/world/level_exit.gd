class_name LevelExit
extends Area2D

signal departure_started
signal departure_failed
@export_file("*.tscn") var destination_scene_path: String = "res://scenes/ui/main_menu.tscn"
@export_range(0.05, 3, 0.05) var fade_duration: float = 0.35
@export var enabled: bool = false
@onready var shade: ColorRect = $Transition/Shade
var transitioning: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if not enabled or transitioning or not body is Elizabeth or body.dead:
		return
	# Defer out of physics; only this area owns the outgoing scene change.
	transitioning = true
	_depart.call_deferred(body)

func _depart(player: Elizabeth) -> void:
	player.stop_for_presentation()
	departure_started.emit()
	var tween := create_tween()
	tween.tween_property(shade, "color:a", 1.0, fade_duration)
	await tween.finished
	# Navigation must not activate a menu button on the next scene's first frame.
	while get_tree().paused or Input.is_action_pressed("ui_accept") or Input.is_action_pressed("jump") or Input.is_action_pressed("attack") or Input.is_action_pressed("interact") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		await get_tree().process_frame
	await get_tree().process_frame
	if get_tree().paused:
		await _wait_for_resume()
	get_tree().paused = false
	var error: Error = get_tree().change_scene_to_file(destination_scene_path)
	if error != OK:
		push_error("No se pudo abrir la salida: %s" % error_string(error))
		var recovery := create_tween()
		recovery.tween_property(shade, "color:a", 0.0, fade_duration)
		await recovery.finished
		player.controls_enabled = true
		transitioning = false
		departure_failed.emit()

func _wait_for_resume() -> void:
	while get_tree().paused:
		await get_tree().process_frame
