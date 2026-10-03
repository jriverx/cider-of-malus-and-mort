extends "res://tests/campaign/playthrough.gd"

func run_tests() -> void:
	app = load("res://scenes/app/kingdom_main.tscn").instantiate()
	app.settings_path = "user://kingdom_mechanics_settings.cfg"
	app.save_path = "user://kingdom_mechanics_save.json"
	root.add_child(app)
	app.begin_new_game()
	while app.transition_busy: await process_frame
	# Editable geometry: every transition and checkpoint must have safe ground.
	var total_gaps := 0
	for id in load("res://src/world/room_registry.gd").IDS:
		await go(id,"start" if id=="forest" or id=="gallery" else "door")
		for name in app.world.layout.entries:
			check(app.world.has_ground(app.world.layout.entries[name],9),id+" entrada segura: "+name)
		for item in app.world.objects:
			check(app.world.has_ground(item.point),id+" objeto sobre superficie: "+item.id)
		total_gaps += app.world.layout.gaps.size()
	check(total_gaps>=12,"doce huecos configurados, además de escalones y escaleras")
	await go("gallery","start")
	var w = app.world
	var p = w.player
	for e in w.enemies: e.set_physics_process(false)
	# Rise 32 units; the 64-unit face must stop both walking and jumping.
	p.reset_at(Vector2(2112,2580))
	check(not w.can_player_move(Vector2(2112,2258),Vector2(2112,2250),0,true),"escalón de 32 bloquea caminar")
	p.reset_at(Vector2(2112,2290))
	p.try_jump()
	key("move_up",true)
	await frames(63)
	key("move_up",false)
	check(p.support_elevation==32 and p.state==p.State.GROUNDED,"salto aterriza en terraza de 32")
	p.reset_at(Vector2(2070,1430))
	p.try_jump()
	key("move_up",true)
	await frames(64)
	key("move_up",false)
	check(p.position.y>=1399 and p.support_elevation==32,"pared alta no se salta")
	p.reset_at(Vector2(2320,1600))
	key("move_up",true)
	await frames(170)
	key("move_up",false)
	check(p.support_elevation==96,"escaleras alcanzan terraza superior")
	p.reset_at(Vector2(2100,1340))
	key("move_down",true)
	await frames(80)
	key("move_down",false)
	check(p.support_elevation==32 and w.hearts==3,"bajar terraza no daña")
	# Dash collision and stamina, including exhaustion release requirement.
	p.reset_run(Vector2(2100,1450))
	p.try_dash(Vector2.UP)
	await frames(14)
	check(p.position.y>=1399,"dash no atraviesa pared alta")
	p.reset_run(Vector2(1880,3730))
	key("move_right",true)
	key("sprint",true)
	await frames(138)
	check(p.exhausted,"carrera agota stamina")
	await frames(70)
	check(not p.is_sprinting,"mantener Shift agotado no reactiva carrera")
	key("sprint",false)
	key("move_right",false)
	await frames(90)
	check(not p.exhausted and p.stamina>=25,"soltar Shift recupera carrera")
	# Melee input, cooldown, facing and one impact per target per click.
	app.run.sword = true
	var rabbit = w.enemies[0]
	rabbit.position = Vector2(1930,3480)
	rabbit.health = 3
	p.reset_run(Vector2(1870,3480))
	p.facing = Vector2.LEFT
	p.sword.try_attack()
	check(rabbit.health==3,"espada respeta dirección")
	await frames(23)
	p.facing = Vector2.RIGHT
	check(p.sword.try_attack() and rabbit.health==2,"espada alcanza al enemigo frontal")
	check(not p.sword.try_attack() and rabbit.health==2,"enfriamiento evita golpe duplicado")
	await frames(23)
	p.try_jump()
	check(not p.sword.try_attack(),"sin ataque aéreo")
	await frames(65)
	p.sword.reset()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	Input.parse_input_event(click)
	await frames(50)
	check(rabbit.health==1,"mantener clic no repite ataques")
	click.pressed = false
	Input.parse_input_event(click)
	# Different elevation rejects melee and enemy contact.
	rabbit.elevation = 96
	check(not w.can_hit_target(rabbit),"espada no cruza alturas")
	w.invulnerability = 0
	rabbit.position = p.position
	rabbit.contact()
	check(w.hearts==3,"contacto en otra altura no daña")
	# Normal mandrake capture is once per scream, including airborne Elizabeth.
	var plant = w.enemies[2]
	p.reset_at(Vector2(2020,2010))
	plant.position = Vector2(2010,2000)
	plant.captured = false
	w.invulnerability = 0
	p.try_jump()
	plant.capture(105)
	check(w.hearts==2 and p.state==p.State.STUNNED,"grito captura en el aire y quita un corazón")
	var before: Vector2 = p.position
	key("move_right",true)
	await frames(30)
	check(p.position==before and not p.sword.try_attack(),"captura bloquea movimiento y espada")
	app.show_screen("pause")
	var stun: float = p.stun_remaining
	await frames(40)
	check(p.stun_remaining==stun,"pausa congela captura")
	app.show_screen("playing")
	key("move_right",false)
	await frames(40)
	check(p.state==p.State.GROUNDED,"captura se libera al segundo")
	w.invulnerability = 0
	plant.capture(105)
	check(w.hearts==2,"el mismo grito no daña otra vez")
	# Healing and persistence.
	var apple: Dictionary = object_by_id("gallery_apple")
	p.reset_at(apple.point)
	w._auto_pickups()
	check(w.hearts==3 and app.run.collected.has("gallery_apple"),"manzana cura y se consume")
	await go("roots","gallery")
	w = app.world
	p = w.player
	for e in w.enemies: e.set_physics_process(false)
	apple = object_by_id("root_apple_1")
	p.reset_at(apple.point)
	w._auto_pickups()
	check(apple.node.visible and not app.run.collected.has("root_apple_1"),"manzana permanece con salud completa")
	# Crawl is an explicit state with deliberate exits at both ends.
	p.reset_at(Vector2(2830,2136))
	check(not w.can_player_move(p.position,Vector2(2890,2136),32,true),"túnel impide entrar de pie")
	w.interact()
	check(p.crawling and not p.try_jump() and not p.sword.try_attack(),"gateo bloquea salto y espada")
	key("move_right",true)
	await frames(290)
	key("move_right",false)
	check(p.position.x>3130,"se recorre el túnel gateando")
	w.interact()
	check(not p.crawling,"E permite salir al otro extremo")
	# Void damage, progress conservation, and safe reappearance.
	p.reset_at(Vector2(1460,3984))
	w.invulnerability = 0
	key("move_right",true)
	await frames(30)
	key("move_right",false)
	await frames(40)
	check(w.hearts==2 and p.state==p.State.GROUNDED,"caída quita un corazón y reaparece")
	check(app.run.sword and w.explored.size()>0,"caída conserva espada y exploración")
	var refuge: Dictionary = object_by_id("root_refuge")
	p.reset_at(refuge.point+Vector2(0,45))
	w.interact()
	check(w.hearts==3 and app.run.checkpoint.zone=="roots","refugio cura y cambia punto de control")
	# Return shortcut is locked until reached from its far end.
	var gate: Dictionary = object_by_id("roots_return")
	p.reset_at(Vector2(1000,3770))
	w.interact()
	check(app.screen=="dialogue" and not app.run.shortcuts.has("roots_return"),"atajo cerrado desde entrada")
	await close_dialogue()
	p.reset_at(gate.point)
	w.interact()
	check(app.run.shortcuts.has("roots_return") and p.position.distance_to(Vector2(1000,3770))<3,"cerrojo lejano abre atajo")
	# Health exhaustion leads to retry, while checkpoint and acquired items persist.
	p.reset_at(Vector2(2000,2360))
	for i in 3:
		w.invulnerability = 0
		w.damage_player(false)
	await frames(42)
	check(app.screen=="defeat","tres impactos causan derrota")
	app.restart_game()
	while app.transition_busy: await process_frame
	check(app.world.zone_id=="roots" and app.world.hearts==3,"muerte vuelve al refugio")
	check(app.run.sword and app.run.collected.has("gallery_apple") and app.run.shortcuts.has("roots_return"),"muerte conserva objetos consumidos y atajos")
	app.return_to_menu()
	app.continue_game()
	while app.transition_busy: await process_frame
	check(app.run.sword and app.run.collected.has("gallery_apple"),"carga conserva espada y comida consumida")
	# All boss patterns execute real timers and generate their intended hazards.
	for zone in ["sanctuary","statues","king"]:
		await go(zone)
		w = app.world
		for e in w.enemies: e.set_physics_process(false)
		var boss = w.enemies[0]
		for pattern in (["scream","roots"] if zone=="sanctuary" else (["hop","leap"] if zone=="statues" else ["bite","leap","burrow"])):
			boss.phase = "idle"
			boss.begin_pattern()
			boss.attack = pattern
			check(boss.duration>=0.7,"anticipación mínima "+pattern)
			boss.execute_pattern()
			for i in (160 if pattern=="burrow" else 110):
				boss._physics_process(1.0/60)
			check(boss.phase=="recover" or boss.phase=="idle","patrón llega a recuperación "+pattern)
			w.hazards.clear()
			w.hearts = 3
			w.invulnerability = 0
			w.defeated = false
			w.player.reset_at(Vector2(768,950))
		boss.set_phase("recover",2)
		var health: float = boss.health
		boss.take_hit(1,Vector2.ZERO)
		boss.take_hit(1,Vector2.ZERO)
		check(boss.health==health-2,"varios impactos en recuperación "+zone)
		boss.set_phase("recover",2)
		w.add_hazard("wave",Vector2(768,900),Vector2.ZERO,100,1,0,boss)
		boss.take_hit(999,Vector2.ZERO)
		check(w.hazards.is_empty(),"muerte cancela ataques pendientes "+zone)
	app.return_to_menu()
	app.audio.stop_music()
	var until := Time.get_ticks_msec()+250
	while Time.get_ticks_msec()<until: await process_frame
	app.queue_free()
	await process_frame
	print("KINGDOM MECHANICS: %d checks, %d failures"%[checks,failures])
	quit(0 if failures==0 else 1)
