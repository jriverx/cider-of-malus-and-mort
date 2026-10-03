extends "res://tests/campaign/playthrough.gd"
var travel_seconds := 0.0

func walk_path(points: Array) -> void:
	for point in points:
		var arrived := false
		var p = app.world.player
		for tick in 3500:
			var offset: Vector2 = point-p.position
			if offset.length()<7:
				arrived = true
				break
			var direction := offset.normalized()
			Input.action_press("move_right",maxf(0,direction.x))
			Input.action_press("move_left",maxf(0,-direction.x))
			Input.action_press("move_down",maxf(0,direction.y))
			Input.action_press("move_up",maxf(0,-direction.y))
			var ahead: Vector2 = p.position+direction*43
			var h: float = app.world.get_surface_height(ahead)
			if p.state==p.State.GROUNDED and (h>p.height+2 or h < -9000): p.try_jump()
			await physics_frame
			travel_seconds += 1.0/60
			app.world.invulnerability = 100
		for action in ["move_left","move_right","move_up","move_down"]: Input.action_release(action)
		await frames(2)
		check(arrived,"ruta %s → %s (posición %s)"%[app.world.zone_id,point,p.position])
		if not arrived: return

func safe_zone(zone: String, entry: String) -> void:
	await go(zone,entry)
	for e in app.world.enemies:
		e.set_physics_process(false)
		e.health = 0 # Isolate traversal; combat is exercised by the other suites.
	app.world.invulnerability = 100

func run_tests() -> void:
	app = load("res://scenes/app/kingdom_main.tscn").instantiate()
	app.save_path = "user://kingdom_routes_save.json"
	app.settings_path = "user://kingdom_routes_settings.cfg"
	root.add_child(app)
	app.begin_new_game()
	while app.transition_busy: await process_frame
	await walk_path([Vector2(1152,2620),Vector2(1152,1780),Vector2(1152,1100),Vector2(1104,670),Vector2(1104,455)])
	check(app.world.player.support_elevation==24,"bosque termina sobre el escalón de la madriguera")
	await safe_zone("gallery","start")
	await walk_path([Vector2(900,3504),Vector2(1860,3504),Vector2(2112,3060),Vector2(2112,2420),Vector2(2112,2000),Vector2(2320,1660),Vector2(2320,1110),Vector2(1750,1056),Vector2(700,1056),Vector2(480,860)])
	await safe_zone("roots","gallery")
	app.run.sword = true
	await walk_path([Vector2(1040,3984),Vector2(1940,3984),Vector2(2304,3670),Vector2(2304,2720),Vector2(2304,2140),Vector2(2620,1920),Vector2(2620,1400),Vector2(2820,1368),Vector2(3790,1368),Vector2(4320,1520),Vector2(4320,875)])
	await safe_zone("neighborhood","roots")
	app.run.briefed = true
	await walk_path([Vector2(1230,4128),Vector2(2270,4128),Vector2(2592,3690),Vector2(2592,2920),Vector2(2592,2460),Vector2(2880,2210),Vector2(2880,1630),Vector2(3090,1608),Vector2(4180,1608),Vector2(4500,1270)])
	await walk_path([Vector2(4180,1608),Vector2(3090,1608),Vector2(2448,1560),Vector2(2448,1100),Vector2(2448,540),Vector2(2450,430)])
	check(app.world.player.support_elevation==160,"puerta real alcanzable sobre terraza alta")
	print("Mandatory forward travel at walking speed (without combat or dialogue): %.1f seconds"%travel_seconds)
	app.return_to_menu()
	app.audio.stop_music()
	var until := Time.get_ticks_msec()+250
	while Time.get_ticks_msec()<until: await process_frame
	app.queue_free()
	await process_frame
	print("KINGDOM ROUTES: %d checks, %d failures"%[checks,failures])
	quit(0 if failures==0 else 1)
