extends Node

var failures: Array[String] = []

func _ready() -> void:
	_run.call_deferred()

func check(value: bool, message: String) -> void:
	if not value:
		failures.append(message)
		push_error(message)

func _run() -> void:
	SaveManager.storage_path = "res://.artifacts/intro-test-save.cfg"
	SaveManager.completion_storage_path = "res://.artifacts/intro-test-completion.cfg"
	SaveManager._record = {}
	var menu := preload("res://scenes/ui/main_menu.tscn").instantiate()
	add_child(menu)
	menu.play.pressed.emit()
	var intro := menu.get_node("NewGameIntro")
	check(not menu.levels.visible and intro.video.is_playing(), "First game starts with video")
	check(not menu.get_node("MenuAmbience").playing, "Menu track stops during intro")
	if "--complete-intro" in OS.get_cmdline_user_args():
		await intro.completed
		check(menu.levels.visible, "Natural playback opens the level selector")
	else:
		var jump := InputEventKey.new()
		jump.physical_keycode = KEY_SPACE
		var pad := InputEventJoypadButton.new()
		pad.button_index = JOY_BUTTON_A
		await get_tree().process_frame
		await get_tree().process_frame
		jump.pressed = true
		Input.parse_input_event(jump)
		await get_tree().create_timer(0.25).timeout
		check(intro.hold_progress.value > 0 and intro.hold_progress.value < 1 and not ControlScheme.using_gamepad, "Keyboard hold shows progress")
		if "--capture" in OS.get_cmdline_user_args():
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("res://.artifacts/corrections4-intro.png")
		jump.pressed = false
		Input.parse_input_event(jump)
		await get_tree().create_timer(0.15).timeout
		check(intro.hold_progress.value == 0 and intro.video.is_playing(), "A short press resets progress")
		pad.pressed = true
		Input.parse_input_event(pad)
		await get_tree().create_timer(1.4).timeout
		check(ControlScheme.using_gamepad and intro._finishing and not menu.levels.visible, "Controller skip waits for release")
		pad.pressed = false
		Input.parse_input_event(pad)
		await intro.completed
		check(menu.levels.visible, "Releasing skip opens the selector")
		await get_tree().process_frame
		menu._back_from_levels()
		SaveManager._record = {"level": SaveManager.DEFAULT_LEVEL}
		menu._refresh_save_buttons()
		check(menu.new_game_button.visible and menu.continue_button.visible, "Saved game keeps Continue available")
		menu._show_new_game_confirmation()
		menu._confirm_new_game()
		var restarted := menu.get_node_or_null("NewGameIntro")
		check(restarted != null and restarted.video.is_playing() and not menu.levels.visible, "Confirmed new game also starts with video")
		await get_tree().process_frame
		await get_tree().process_frame
		jump.pressed = true
		Input.parse_input_event(jump)
		await get_tree().create_timer(1.4).timeout
		check(restarted._finishing and not ControlScheme.using_gamepad, "Holding Space skips the video")
		jump.pressed = false
		Input.parse_input_event(jump)
		await restarted.completed
		check(menu.levels.visible and not SaveManager.has_save(), "New game opens the selector after keyboard skip")
	menu.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	OS.delay_msec(150)
	print("NEW_GAME_INTRO ", "PASS" if failures.is_empty() else failures)
	get_tree().quit(0 if failures.is_empty() else 1)
