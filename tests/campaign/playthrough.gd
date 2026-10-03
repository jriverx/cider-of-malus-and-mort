extends SceneTree
## Runs against the actual scenes and physics; uses isolated save/preferences.
var app: Node
var checks := 0
var failures := 0
var quiet := false

func _initialize() -> void:
	call_deferred("run_tests")

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("FAIL: "+message)
	elif not quiet: print("PASS: "+message)

func frames(count: int) -> void:
	for i in count: await physics_frame

func close_dialogue() -> void:
	if app.screen == "dialogue": app.finish_dialogue()
	await frames(2)

func go(zone: String, entry := "door") -> void:
	await app.change_zone(zone,entry,"")
	await close_dialogue()

func key(action: String, pressed: bool) -> void:
	if pressed: Input.action_press(action)
	else: Input.action_release(action)

func run_tests() -> void:
	app = load("res://scenes/app/kingdom_main.tscn").instantiate()
	app.settings_path = "user://kingdom_test_settings.cfg"
	app.save_path = "user://kingdom_test_save.json"
	root.add_child(app)
	await frames(2)
	check(app.screen=="main","menu inicial")
	app.begin_new_game()
	while app.transition_busy: await process_frame
	check(app.world.zone_id=="forest" and not app.run.sword,"bosque sin espada")
	check(not app.world.player.sword.try_attack(),"ataque bloqueado antes del cofre")
	var p = app.world.player
	var start: Vector2 = p.position
	key("move_right",true)
	await frames(60)
	key("move_right",false)
	check(absf(p.position.distance_to(start)-155)<5,"velocidad de caminar")
	p.reset_at(start)
	key("move_right",true)
	key("move_up",true)
	await frames(60)
	key("move_right",false)
	key("move_up",false)
	check(absf(p.position.distance_to(start)-155)<5,"diagonal normalizada")
	p.reset_at(start)
	p.facing = Vector2.UP
	key("sprint",true)
	await frames(5)
	key("sprint",false)
	await frames(2)
	check(p.dash_remaining>0 and p.stamina<=75,"toque Shift inicia dash")
	await frames(12)
	check(absf(p.position.distance_to(start)-83.7)<8,"alcance del dash")
	check(app.world.invulnerability<=0,"dash sin invulnerabilidad")
	p.reset_run(start)
	key("sprint",true)
	key("move_up",true)
	await frames(30)
	check(p.is_sprinting,"mantener Shift corre")
	key("sprint",false)
	key("move_up",false)
	await frames(1)
	check(p.dash_remaining==0,"soltar tras correr no hace dash")
	key("sprint",true)
	await frames(3)
	app.show_screen("pause")
	key("sprint",false)
	await frames(5)
	app.show_screen("playing")
	await frames(2)
	check(p.dash_remaining==0,"pausa cancela toque pendiente")
	await go("mouse_house")
	app.world.dialogue_completed("sword")
	check(app.run.sword and app.run.collected.has("sword_chest"),"cofre entrega espada una vez")
	app.world.dialogue_completed("sword")
	check(app.run.sword_damage==1,"cofre repetido no mejora daño")
	await go("workshop")
	check(not object_by_id("smith").node.visible,"artesano ausente antes del rescate")
	await go("rabbit_house")
	app.world.npc_dialogue("rabbit_host")
	await close_dialogue()
	check(not app.run.key,"conejo no entrega llave prematura")
	await go("roots","gallery")
	check(app.world.enemies.size()==7,"enemigos del laberinto")
	var rabbit = app.world.enemies[0]
	rabbit.set_physics_process(false)
	check(rabbit.take_hit(1,Vector2.ZERO) and rabbit.health==2,"impacto visible daño 1")
	rabbit.take_hit(1,Vector2.ZERO)
	rabbit.take_hit(1,Vector2.ZERO)
	check(rabbit.health==0,"conejo muere con tres golpes")
	var bug = app.world.enemies[1]
	bug.set_phase("roll",2)
	bug.take_hit(1,Vector2.ZERO)
	check(bug.health==2.5,"insecto rodando recibe medio daño")
	bug.set_phase("idle",1)
	bug.take_hit(1,Vector2.ZERO)
	check(bug.health==1.5,"insecto desplegado recibe daño completo")
	# Every declared gap is crossed with actual player integration, without sprint.
	for zone in ["forest","gallery","roots","neighborhood"]:
		await go(zone,"start" if zone in ["forest","gallery"] else ("gallery" if zone=="roots" else "roots"))
		for enemy in app.world.enemies: enemy.set_physics_process(false)
		for route in app.world.layout.routes:
			var dir: Vector2 = route.a.direction_to(route.b)
			var launch: Vector2 = route.gap-dir*68
			p = app.world.player
			p.reset_at(launch)
			check(app.world.has_ground(launch,7),"suelo de salida "+zone)
			p.try_jump()
			var action := "move_down" if dir.y>0 else "move_right"
			key(action,true)
			await frames(63)
			key(action,false)
			check(p.state==p.State.GROUNDED and p.position.distance_to(launch)>145,"salto obligatorio "+zone)
	await go("sanctuary")
	var boss = app.world.enemies[0]
	boss.set_physics_process(false)
	check(not boss.take_hit(1,Vector2.ZERO),"jefe protegido fuera de recuperación")
	boss.set_phase("recover",2)
	for i in 69: boss.take_hit(1,Vector2.ZERO)
	check(boss.health==1,"mandrágora conserva el golpe final")
	boss.take_hit(1,Vector2.ZERO)
	check(boss.health==0,"subjefe 70 puntos")
	boss.set_physics_process(true)
	await frames(48)
	check(app.screen=="dialogue","rescate inicia conversación")
	app.finish_dialogue()
	while app.transition_busy: await process_frame
	check(app.world.zone_id=="mouse_house" and app.run.rescued,"rescate traslada a casa")
	await close_dialogue()
	check(app.run.briefed,"ratón habilita la siguiente etapa")
	await go("workshop")
	check(object_by_id("smith").node.visible,"artesano aparece tras rescate")
	app.world.dialogue_completed("upgrade")
	app.world.dialogue_completed("upgrade")
	check(app.run.sword_damage==2,"mejora permanente sin duplicación")
	await go("rabbit_house")
	app.world.npc_dialogue("rabbit_host")
	await close_dialogue()
	check(app.run.key,"llave después del rescate")
	await go("statues")
	check(app.world.enemies.size()==3,"three statues retained")
	check(app.world.enemies[0].active and not app.world.enemies[1].active and not app.world.enemies[2].active,"one statue active")
	check(not app.world.enemies[1].take_hit(999),"pending statue rejects damage")
	for i in 3:
		var statue = app.world.enemies[i]
		check(statue.max_health==[40,55,71][i],"vida interna estatua %d"%i)
		statue.set_phase("recover",2)
		for j in ceili(statue.health/2): statue.take_hit(2,Vector2.ZERO)
		await frames(48)
	await frames(1)
	while app.transition_busy:
		app.skip_movie = true
		await process_frame
	check(app.world.zone_id=="king" and app.run.statues_done,"estatuas consolidadas antes del rey")
	boss = app.world.enemies[0]
	boss.set_physics_process(false)
	boss.set_phase("recover",2)
	for i in 25: boss.take_hit(2,Vector2.ZERO)
	check(boss.health==50,"rey alcanza segunda fase")
	boss.begin_pattern()
	check(boss.attack=="burrow","segunda fase subterránea")
	# Pause also freezes the timers of damage and hazards.
	app.world.invulnerability = 1
	app.world.add_hazard("wave",Vector2(768,400),Vector2.ZERO,400,1,0)
	app.show_screen("pause")
	await frames(30)
	check(app.world.invulnerability==1 and app.world.hazards[0].age==0,"pausa congela daño y ataques")
	app.show_screen("playing")
	app.restart_game()
	while app.transition_busy: await process_frame
	check(app.world.zone_id=="king" and app.world.enemies[0].health==100,"reintento restaura solo encuentro incompleto")
	check(app.run.sword and app.run.key and app.run.statues_done and app.world.hearts==3,"reintento conserva progreso y cura")
	boss = app.world.enemies[0]
	boss.set_phase("recover",2)
	for i in 50: boss.take_hit(2,Vector2.ZERO)
	await frames(48)
	while app.transition_busy:
		app.skip_movie = true
		await process_frame
	check(app.screen=="victory" and app.run.max_hearts==4,"liberación y cuarto corazón")
	var saved = load("res://src/app/campaign_state.gd").new()
	saved.path = app.save_path
	check(saved.load_game() and saved.completed and saved.max_hearts==4,"partida completada persiste")
	app.return_to_menu()
	check(app.screen=="main" and not app.continue_button.disabled,"volver a menú conserva Continuar")
	app.audio.stop_music()
	var until := Time.get_ticks_msec()+250
	while Time.get_ticks_msec()<until: await process_frame
	app.queue_free()
	await process_frame
	print("KINGDOM: %d checks, %d failures"%[checks,failures])
	quit(0 if failures==0 else 1)

func object_by_id(id: String) -> Dictionary:
	for item in app.world.objects:
		if item.id==id: return item
	return {}
