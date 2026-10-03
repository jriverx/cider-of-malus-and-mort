extends SceneTree
## Synthetic art stays in memory. This exercises every renderer without replacing
## student files or contaminating the gameplay screenshots used in their ZIP.
const ART = preload("res://src/presentation/art_library.gd")
const CATALOG = preload("res://src/presentation/art_catalog.gd")
var app: Node

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.size = Vector2i(1152,720)
	for id in CATALOG.ENTRIES:
		var spec: Dictionary = CATALOG.ENTRIES[id]
		for state in spec.states:
			var count: int = spec.states[state].frames
			var w := int(spec.size[0])
			var h := int(spec.size[1])
			var picture := Image.create(w*count,h,false,Image.FORMAT_RGBA8)
			picture.fill(Color.TRANSPARENT)
			for i in count:
				picture.fill_rect(Rect2i(i*w+1,1,maxi(1,w-2),maxi(1,h-2)),Color.from_hsv(float(absi(id.hash())%100)/100,0.45,0.55+0.4*i/maxi(1,count)))
			var texture := ImageTexture.create_from_image(picture)
			var directions: Array = spec.directions if not spec.directions.is_empty() else [""]
			for direction in directions:
				var path: String = ART.root+id+"/"+state+("_"+direction if direction else "")+".png"
				ART.cache[path] = texture
	app = load("res://scenes/app/kingdom_main.tscn").instantiate()
	app.settings_path = "user://art_render_settings.cfg"
	app.save_path = "user://art_render_save.json"
	root.add_child(app)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.artifacts/art-replacement-menu.png")
	app.begin_new_game()
	while app.transition_busy: await process_frame
	for zone in ["forest","gallery","mouse_house","roots","sanctuary","neighborhood","rabbit_house","workshop","statues","king"]:
		await app.change_zone(zone,"door","")
		if app.screen == "dialogue": app.finish_dialogue()
		app.world.fx.play_art(app.world.player.position,"heal")
		for enemy in app.world.enemies:
			if enemy.is_boss(): enemy.begin_pattern()
		await create_timer(0.1).timeout
		await RenderingServer.frame_post_draw
		if zone == "statues": root.get_texture().get_image().save_png("res://.artifacts/art-replacement-statues.png")
		print("ART RENDER: "+zone)
	app.return_to_menu()
	app.audio.stop_music()
	var until := Time.get_ticks_msec()+300
	while Time.get_ticks_msec()<until: await process_frame
	app.queue_free()
	await process_frame
	ART.clear_cache()
	await process_frame
	print("ART RENDER: 10 zones and menu rendered with replacement sheets")
	quit()
