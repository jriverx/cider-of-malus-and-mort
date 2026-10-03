extends SceneTree
var app: Node
func _initialize() -> void:
	call_deferred("capture_all")
func settle() -> void:
	await create_timer(0.45,true).timeout
func shot(id: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.artifacts/kingdom-"+id+".png")
func capture_all() -> void:
	root.size = Vector2i(1152,720)
	app = load("res://scenes/app/kingdom_main.tscn").instantiate()
	app.settings_path = "user://kingdom_capture_settings.cfg"
	app.save_path = "user://kingdom_capture_save.json"
	root.add_child(app)
	await settle()
	await shot("menu")
	app.begin_new_game()
	while app.transition_busy: await process_frame
	await settle()
	await shot("forest")
	app.world.player.reset_at(Vector2(1130,820))
	await settle()
	await shot("forest-hole")
	for zone in ["gallery","mouse_house","roots","sanctuary","neighborhood","workshop","rabbit_house","statues","king"]:
		await app.change_zone(zone,"door","")
		if app.screen == "dialogue": app.finish_dialogue()
		if zone == "gallery": app.world.player.reset_at(Vector2(2120,1470))
		if zone == "roots": app.world.player.reset_at(Vector2(2670,1860))
		if zone == "neighborhood": app.world.player.reset_at(Vector2(2490,920))
		if zone == "mouse_house": app.world.dialogue_completed("sword")
		await settle()
		await shot(zone)
		if zone == "statues":
			var enemy = app.world.enemies[0]
			enemy.set_phase("recover",2)
			app.world.player.reset_at(enemy.position+Vector2(0,90))
			app.world.player.facing = Vector2.UP
			app.world.player.sword.try_attack()
			await shot("impact")
		if zone == "king":
			var enemy = app.world.enemies[0]
			enemy.health = 50
			enemy.begin_pattern()
			await shot("king-phase-two")
			enemy.set_physics_process(false)
			enemy.execute_pattern()
			await shot("king-underground")
			enemy._physics_process(1.01)
			await shot("king-emerging")
		if zone == "sanctuary":
			app.world.enemies[0].begin_pattern()
			await shot("boss-warning")
			app.run.rescued = true
			app.run.briefed = true
	app.open_options()
	await shot("options")
	app.close_options()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	await settle()
	await shot("fullscreen")
	app.run.completed = true
	app.run.max_hearts = 4
	app.run.hearts = 4
	app.world.hearts = 4
	app.on_milestone("liberation")
	await create_timer(2.6,true).timeout
	await shot("celebration")
	app.skip_movie = true
	while app.transition_busy: await process_frame
	app.show_victory()
	await shot("victory")
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	app.return_to_menu()
	app.audio.stop_music()
	var until := Time.get_ticks_msec()+250
	while Time.get_ticks_msec()<until: await process_frame
	app.queue_free()
	await process_frame
	quit()
