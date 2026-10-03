extends "res://tests/campaign/playthrough.gd"
const REGISTRY = preload("res://src/world/room_registry.gd")

func run_tests() -> void:
	quiet = true
	root.size = Vector2i(1152,720)
	app = load("res://scenes/app/kingdom_main.tscn").instantiate()
	app.save_path = "user://editable_scenes_test.json"
	app.settings_path = "user://editable_scenes_settings.cfg"
	root.add_child(app)
	await frames(2)
	var options_button: Button
	for button in app.panels.main.find_children("*","Button",true,false):
		if button.get_meta("action","")=="open_options": options_button = button
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = options_button.get_global_rect().get_center()
	click.global_position = click.position
	var motion := InputEventMouseMotion.new()
	motion.position = click.position
	motion.global_position = click.position
	root.push_input(motion,true)
	click.pressed = true
	root.push_input(click,true)
	click = click.duplicate()
	click.pressed = false
	root.push_input(click,true)
	await frames(2)
	check(app.screen=="options","mouse opens authored options menu")
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape)
	await frames(2)
	check(app.screen=="main","Escape returns from options")
	check(root.gui_get_focus_owner()!=null,"authored menu keeps keyboard focus")
	var baseline: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/campaign/fixtures/layout_before.json"))
	for id in REGISTRY.IDS:
		await go(id,"start" if id in ["forest","gallery"] else "door")
		var w = app.world
		for enemy in w.enemies: enemy.set_physics_process(false)
		var reference: Dictionary = baseline[id]
		check(w.surfaces.size()==reference.surfaces.size(),id+" surface count preserved")
		for i in w.surfaces.size():
			var surface = w.surfaces[i]
			check(surface.world_region()==str_to_var(reference.surfaces[i][0]) and surface.elevation==reference.surfaces[i][1] and surface.ramp_end==reference.surfaces[i][2],id+" terrain unchanged")
		check(w.obstacles.size()==reference.obstacles.size(),id+" obstacle count unchanged")
		for i in w.obstacles.size():
			check(w.obstacles[i].rect==str_to_var(reference.obstacles[i][0]) and w.obstacles[i].height==reference.obstacles[i][1],id+" footprint unchanged")
		for object in reference.objects:
			var matching: Array = w.objects.filter(func(value): return value.id==object[0] and value.kind==object[1] and value.point==str_to_var(object[2]))
			var item: Dictionary = matching[0] if not matching.is_empty() else {}
			check(not item.is_empty() and item.point==str_to_var(object[2]) and item.kind==object[1],id+" object identity/position preserved")
			if not item.is_empty(): check(not item.node.scene_file_path.is_empty(),id+" reusable object scene")
		for i in w.enemies.size():
			var enemy = w.enemies[i]
			check(enemy.encounter_id==reference.enemies[i][0] and enemy.max_health==reference.enemies[i][3],id+" enemy balance/ID unchanged")
			check(not enemy.scene_file_path.is_empty() and enemy.has_node("Visual/Art"),id+" authored enemy appearance")
		check(w.has_node("Actors/Elizabeth/Visual/Art") and w.has_node("LevelHUD") and w.hud.visible,id+" player and HUD are authored scenes")
	# Moving the authored transform changes geometry and interactions, not the original generator.
	await go("mouse_house")
	var w = app.world
	var chest := object_by_id("sword_chest")
	if chest.is_empty():
		for item in w.objects:
			if item.kind=="chest": chest = item
	var old_point: Vector2 = chest.node.position
	chest.node.position += Vector2(45,25)
	w._read_scene()
	check(object_by_id(chest.id).point==old_point+Vector2(45,25),"scene transform is interaction authority")
	var surface = w.surfaces[0]
	var old_rect: Rect2 = surface.world_region()
	surface.position += Vector2(2000,0)
	check(not surface.contains(old_rect.get_center()) and surface.contains(old_rect.get_center()+Vector2(2000,0)),"moving surface moves ground queries")
	surface.position -= Vector2(2000,0)
	# An arbitrarily sized sprite uses a separate visual transform and real frames.
	var sprite = w.player.get_node("Visual/Art")
	var frames_resource := SpriteFrames.new()
	frames_resource.add_animation("idle_down")
	var image := Image.create(160,200,false,Image.FORMAT_RGBA8)
	image.fill(Color.RED)
	frames_resource.add_frame("idle_down",ImageTexture.create_from_image(image))
	sprite.sprite_frames = frames_resource
	sprite.offset = Vector2(0,-100)
	sprite.scale = Vector2(0.3,0.3)
	sprite.play_state("idle",Vector2.DOWN)
	check(sprite.visible and not w.player.get_node("Visual/Fallback").visible,"scene SpriteFrames replace fallback")
	check(w.player.body_radius==9 and w.player.sword.reach==70,"larger artwork never changes collision or sword reach")
	sprite.play_state("attack",Vector2.UP)
	check(not sprite.visible and w.player.get_node("Visual/Fallback").visible,"missing state preserves existing artwork")
	# Sequential encounter, finite provisions and retry integrity.
	await go("statues")
	w = app.world
	for enemy in w.enemies: enemy.set_physics_process(false)
	check(w.enemies[0].active and not w.enemies[1].active and not w.enemies[2].active,"only first guardian awake")
	var dormant = w.enemies[1]
	dormant.set_phase("recover",2)
	check(not dormant.take_hit(999),"pending guardian cannot be killed early")
	w.player.reset_at(dormant.position+Vector2(0,40))
	w.invulnerability = 0
	var hearts: int = w.hearts
	dormant._physics_process(1)
	check(w.hearts==hearts,"dormant body does not damage")
	check(not w.can_player_move(w.player.position,dormant.position,0,true),"dormant body remains solid")
	var apples: Array = w.objects.filter(func(item): return item.get("attempt_only",false))
	check(apples.size()==2,"exactly two apples for three guardians")
	w.player.reset_at(apples[0].point)
	w._auto_pickups()
	check(apples[0].node.visible,"full health does not consume apple")
	w.hearts = 1
	w._auto_pickups()
	check(w.hearts==2 and not apples[0].node.visible,"apple restores one heart")
	w._auto_pickups()
	check(w.hearts==2 and not app.run.collected.has(apples[0].id),"combat food is once per attempt and not persistent food")
	var first = w.enemies[0]
	first.set_phase("recover",2)
	first.take_hit(999)
	first._physics_process(0.71)
	check(w.enemies[1].active and not w.enemies[2].active and w.hearts==2,"next statue awakens without free healing")
	app.restart_game()
	while app.transition_busy: await process_frame
	w = app.world
	check(w.enemies[0].health==40 and w.enemies[1].health==55 and w.enemies[2].health==71,"retry resets all three guardians")
	check(w.hearts==3 and w.hazards.is_empty() and w.attempt_collected.is_empty(),"retry clears damage hazards and consumed arena supplies")
	# A burrow entry, not emergence, causes tremors and temporary insects.
	await go("king")
	w = app.world
	var king = w.enemies[0]
	king.set_physics_process(false)
	king.health = 50
	king.begin_pattern()
	king.execute_pattern()
	check(king.phase=="burrow" and not king.visual.visible,"king genuinely disappears underground")
	check(w.tremor_remaining>0 and w.hazards.filter(func(h): return h.kind=="falling_bug").size()==4,"entry triggers tremor and four falling insects")
	check(not king.take_hit(1),"underground king cannot receive damage")
	w.player.reset_at(king.position+Vector2(0,90))
	check(w.can_player_move(w.player.position,king.position,0,true),"underground body does not block")
	var target: Vector2 = king.target
	king._physics_process(1.01)
	check(king.phase=="warning" and king.position==target and king.visual.visible,"emergence precedes attack warning")
	check(king.attack in ["bite","leap"] and king.duration>=0.7,"phase two retains signalled attacks")
	var fixed_target: Vector2 = king.target
	w.player.position += Vector2(160,0)
	king._physics_process(0.2)
	check(king.target==fixed_target,"warning target stays fixed")
	var age: float = w.hazards[0].age
	var tremor: float = w.tremor_remaining
	app.show_screen("pause")
	await frames(5)
	check(w.hazards[0].age==age and w.tremor_remaining==tremor,"pause freezes insects and tremor")
	app.show_screen("playing")
	w.invulnerability = 100
	for i in 600: w._tick_hazards(1.0/60)
	check(w.hazards.filter(func(h): return h.kind=="falling_bug").is_empty(),"insects leave the arena boundary")
	app.return_to_menu()
	app.audio.stop_music()
	var audio_deadline := Time.get_ticks_msec()+300
	while Time.get_ticks_msec()<audio_deadline: await process_frame
	app.queue_free()
	await process_frame
	print("EDITABLE SCENES: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
