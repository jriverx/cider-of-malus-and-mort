extends Node2D
## Integration exercise: real physics, attacks, phases and arena rewards.
var failures: Array[String] = []
var capture: bool = false

func _ready() -> void:
	capture = "--capture" in OS.get_cmdline_user_args()
	_run.call_deferred()

func check(value: bool, message: String) -> void:
	if not value:
		failures.append(message)
		push_error(message)

func frames(count: int) -> void:
	for i: int in count: await get_tree().physics_frame

func _run() -> void:
	SaveManager.storage_path = "res://.artifacts/combat-save.cfg"
	SaveManager.completion_storage_path = "res://.artifacts/combat-completion.cfg"
	SaveManager._record = {}
	SaveManager._completed_levels.clear()
	for kind: String in ["hare", "blemio", "spider", "dark"]:
		print("COMBAT ", kind)
		var world := Node2D.new()
		add_child(world)
		var path: String = {"hare":"bosses/rabbit_king_arena", "blemio":"bosses/great_blemio_arena", "spider":"levels/church/boss_arena", "dark":"bosses/eden_final_arena"}[kind]
		var arena: Node2D = load("res://scenes/" + path + ".tscn").instantiate()
		world.add_child(arena)
		var hero := preload("res://scenes/characters/elizabeth.tscn").instantiate() as Elizabeth
		hero.maximum_hearts = 1000
		hero.position = Vector2(320, 624)
		world.add_child(hero)
		if kind == "hare":
			arena.position = Vector2(800,624)
			var ground := StaticBody2D.new()
			var shape := CollisionShape2D.new()
			var rect := RectangleShape2D.new()
			rect.size = Vector2(4000,200)
			shape.shape = rect
			ground.position = Vector2(640,724)
			ground.add_child(shape)
			world.add_child(ground)
			arena.get_node("Camera2D").limit_left = -2000
			arena.get_node("Camera2D").limit_right = 4000
			arena.get_node("Camera2D").limit_top = -2000
			arena.get_node("Camera2D").limit_bottom = 2000
		await frames(5)
		if kind == "dark": arena.begin(hero,{"boss_intro_seen":true})
		else: arena.start(hero)
		hero.current_hearts = hero.maximum_hearts
		var boss: DeliveryBoss = arena.lord if kind == "dark" else arena.boss
		var seen: Dictionary = {}
		var shots_seen: bool = false
		for tick: int in 1050:
			await get_tree().physics_frame
			seen[boss.state] = true
			if not boss._shots.is_empty(): shots_seen = true
			# Keep Elizabeth in reach without input, allowing real damage/reactions.
			if tick % 120 == 0 and tick > 90:
				hero.global_position.x = boss.global_position.x - (260 if kind == "dark" else 100)
			if capture and tick == 200:
				var camera := Camera2D.new()
				world.add_child(camera)
				camera.global_position = Vector2(boss.global_position.x-100,360)
				camera.make_current()
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("res://.artifacts/combat-"+kind+".png")
		check(seen.has(&"attack"), kind+": reaches attack")
		if kind in ["hare","spider"]: check(seen.has(&"jump"),kind+": jumps")
		if kind == "dark": check(shots_seen, "dark: emits projectiles")
		check(hero.current_hearts < hero.maximum_hearts,kind+": attack damages player")
		# Wait for the dark lord's documented vulnerability window.
		for tick: int in 300:
			if boss.vulnerable(): break
			await get_tree().physics_frame
		check(boss.receive_hit(hero.global_position,boss.hits_to_defeat-19),kind+": accepts damage")
		if not boss.phase_thresholds.is_empty(): check(boss.phase > 1,kind+": phase transition")
		for tick: int in 300:
			if boss.vulnerable(): break
			await get_tree().physics_frame
		# Defeat above the floor must settle before spawning the reward.
		boss.global_position.y -= 120
		check(boss.receive_hit(hero.global_position,1000),kind+": lethal hit")
		await frames(180)
		check(arena.completed,kind+": arena completion")
		check(boss.is_on_floor(),kind+": corpse settles on floor")
		if kind == "hare": check(arena.released.get_child_count() == 1,"hare: liberated king")
		if kind == "blemio": check(arena.get_node("Exit/Art").visible,"blemio: exit opens")
		if kind == "spider": check(arena.get_node("Exit").enabled,"spider: exit opens")
		if kind == "dark":
			check(arena.apple.visible and boss.tree.visible,"dark: tree and apple")
			check(arena.progress.get("dark_lord_defeated",false),"dark: checkpoint progress")
		check(boss._shots.is_empty(),kind+": projectiles cleaned")
		world.queue_free()
		await frames(5)
	await exercise_enemies()
	print("DELIVERY_COMBAT ", "PASS" if failures.is_empty() else failures)
	GameAudio.stop_all()
	# Let the real audio thread release MP3 voices when --fixed-fps runs faster
	# than wall time. Physics assertions above do not depend on this drain.
	OS.delay_msec(150)
	get_tree().quit(0 if failures.is_empty() else 1)

func exercise_enemies() -> void:
	var world := Node2D.new()
	add_child(world)
	var ground := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(4000,200)
	shape.shape = rect
	ground.position = Vector2(640,724)
	ground.add_child(shape)
	world.add_child(ground)
	var hero := preload("res://scenes/characters/elizabeth.tscn").instantiate() as Elizabeth
	hero.maximum_hearts = 1000
	hero.add_to_group("player")
	world.add_child(hero)
	for kind: String in ["fish_man","eye_flower","rabbit","arachnid_medium","orange_moth","devil_fly","blemio_limb_thrower","pillbug","mandrake","mandrake_aggressive","rabbit_statue"]:
		print("ENEMY ",kind)
		hero.position = Vector2(500,624)
		hero.velocity = Vector2.ZERO
		var enemy: Node2D = load("res://scenes/enemies/"+kind+".tscn").instantiate()
		enemy.position = Vector2(650 if kind in ["fish_man","eye_flower","blemio_limb_thrower"] else 560,560 if kind in ["orange_moth","devil_fly"] else 624)
		world.add_child(enemy)
		var seen: Dictionary = {}
		var emitted: bool = false
		for tick: int in 540:
			await get_tree().physics_frame
			if not is_instance_valid(enemy): break
			seen[enemy.get("state")] = true
			if enemy is DeliveryShooter and not enemy._shots.is_empty(): emitted = true
		if kind in ["rabbit","arachnid_medium","orange_moth"]: check(seen.has(&"attack"),kind+": delivered attack used")
		if enemy is DeliveryShooter:
			check(emitted,kind+": emits projectile")
			enemy.receive_hit(hero.global_position,1000)
			check(enemy._shots.is_empty(),kind+": cancels projectiles on death")
		if is_instance_valid(enemy): enemy.queue_free()
		await frames(5)
	# Exercise the authored attack lead-in and recovery through the real player.
	hero.position = Vector2(500,624)
	hero.controls_enabled = true
	hero.can_attack = true
	hero._immune_left = 0
	await frames(90)
	hero._start_attack()
	var actions: Dictionary = {}
	for tick: int in 90:
		actions[hero.action] = true
		if hero.action in [&"attack_start",&"attack_end"]: check(not hero._damage_window,"Elizabeth: no damage outside attack")
		await get_tree().physics_frame
	for action: StringName in [&"attack_start",&"attack",&"attack_end"]: check(actions.has(action),"Elizabeth: "+str(action))
	check(hero.action == &"","Elizabeth: attack returns to locomotion")
	world.queue_free()
	await frames(5)
