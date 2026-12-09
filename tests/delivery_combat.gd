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
		if kind == "hare":
			arena.start(hero, true, true)
			var staged: DeliveryBoss = arena.boss
			var floor_y: float = arena.global_position.y
			await frames(8)
			check(staged.global_position.y < floor_y - 700 and arena.get_node("Entry/Thought").visible,
				"Hare: audience starts empty while the thought plays")
			await frames(90)
			check(staged.art.animation == &"fall" and staged.velocity.y > 0 and not staged.active,
				"Hare: visible descent precedes combat")
			await arena.entry_finished
			check(staged.is_on_floor() and staged.art.animation == &"land", "Hare: lands before handing control back")
			arena.begin_combat()
		elif kind == "dark": arena.begin(hero,{"boss_intro_seen":true})
		else: arena.start(hero)
		hero.current_hearts = hero.maximum_hearts
		var boss: DeliveryBoss = arena.lord if kind == "dark" else arena.boss
		var seen: Dictionary = {}
		var shot_directions: Dictionary = {}
		var last_shot_id: int = 0
		var jump_frames := 0
		var jump_height := 0.0
		var dodge_action: StringName = &""
		var dodged_hare_jump := false
		var hearts_at_takeoff := 0
		for tick: int in 1050:
			await get_tree().physics_frame
			seen[boss.state] = true
			if kind == "hare" and boss.state == &"jump":
				if jump_frames == 0 and not dodged_hare_jump:
					dodge_action = &"move_left" if hero.global_position.x < boss.global_position.x else &"move_right"
					hero._immune_left = 0
					hearts_at_takeoff = hero.current_hearts
					Input.action_press(dodge_action)
				jump_frames += 1
				jump_height = maxf(jump_height, arena.global_position.y - boss.global_position.y)
			elif kind == "hare" and jump_frames > 0:
				check(jump_frames >= 65 and jump_height > 235, "Hare: higher jump gives at least one second to dodge")
				if dodge_action != &"":
					Input.action_release(dodge_action)
					dodge_action = &""
					dodged_hare_jump = true
					check(hero.current_hearts == hearts_at_takeoff, "Hare: moving after takeoff avoids the landing")
				jump_frames = 0
				jump_height = 0.0
			if not boss._shots.is_empty():
				var shot := boss._shots.back().get_ref() as DeliveryProjectile
				if is_instance_valid(shot) and shot.get_instance_id() != last_shot_id:
					last_shot_id = shot.get_instance_id()
					shot_directions[boss.facing] = true
					check(shot.velocity.x * boss.facing > 0, "Dark lord: projectile follows casting direction")
			# Keep Elizabeth in reach without input, allowing real damage/reactions.
			if tick % 120 == 0 and tick > 90 and dodge_action == &"":
				var distance: float = 260.0 if kind == "dark" else (68.0 if kind == "blemio" else 100.0)
				if kind == "dark" and tick % 240 == 0: distance = -distance
				hero.global_position.x = boss.global_position.x - distance
			if capture and tick == 200:
				var camera := Camera2D.new()
				world.add_child(camera)
				camera.global_position = Vector2(boss.global_position.x-100,360)
				camera.make_current()
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("res://.artifacts/combat-"+kind+".png")
		check(seen.has(&"attack"), kind+": reaches attack")
		if kind == "hare":
			if dodge_action != &"": Input.action_release(dodge_action)
			check(dodged_hare_jump, "Hare: first jump can be dodged")
			check(boss.art.sprite_frames.get_frame_count(&"jump_prepare") > 0
				and boss.art.sprite_frames.get_frame_texture(&"land", 5) == boss.art.sprite_frames.get_frame_texture(&"idle", 0),
				"Hare: takeoff has anticipation frames and lands back in its idle silhouette")
		if kind in ["hare","spider"]: check(seen.has(&"jump"),kind+": jumps")
		if kind == "dark": check(shot_directions.has(-1) and shot_directions.has(1), "Dark lord: casts to both sides")
		check(hero.current_hearts < hero.maximum_hearts,kind+": attack damages player")
		# Movement earlier in the test can already collect the first drop.
		for tick: int in 1200:
			if is_instance_valid(boss._arena_heart) and boss._arena_heart.is_on_floor(): break
			await frames(1)
		var heart := boss._arena_heart
		check(is_instance_valid(heart) and heart.is_on_floor(), kind+": heart appears on the arena floor")
		if is_instance_valid(heart):
			hero.current_hearts = hero.maximum_hearts - 2
			hero._immune_left = 6.0
			hero.current_healing_charges = hero.maximum_healing_charges
			hero.global_position = heart.global_position
			hero.velocity = Vector2.ZERO
			await frames(30)
			check(is_instance_valid(heart), kind+": heart stays on the floor when the reserve is full")
			var sounds: Array[StringName] = []
			hero.get_node("Foley").sound_played.connect(func(event: StringName, _stream: AudioStream): sounds.append(event))
			hero.current_healing_charges -= 1
			await frames(6)
			check(not is_instance_valid(heart), kind+": heart can be picked up")
			check(hero.current_hearts == hero.maximum_hearts - 2, kind+": pickup leaves current life unchanged")
			check(hero.current_healing_charges == hero.maximum_healing_charges, kind+": heart fills the reserve")
			check(&"heart" in sounds, kind+": pickup plays the heart sound")
			var heal_key := InputEventAction.new()
			heal_key.action = &"heal"
			heal_key.pressed = true
			Input.parse_input_event(heal_key)
			await frames(3)
			heal_key.pressed = false
			Input.parse_input_event(heal_key)
			await frames(ceili(hero.healing_duration * 60))
			check(hero.current_hearts == hero.maximum_hearts - 1, kind+": heal input restores one heart")
			check(hero.current_healing_charges == hero.maximum_healing_charges - 1, kind+": heal input spends one charge")
			check(&"healing" in sounds, kind+": heal input plays the healing sound")
			for tick: int in 1140:
				if is_instance_valid(boss._arena_heart): break
				await frames(1)
			check(is_instance_valid(boss._arena_heart), kind+": another heart appears after the interval")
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
			arena._begin_ending()
			var epilogue: EdenEpilogue = arena.get_node("Ending")
			var picture: TextureRect = epilogue.get_node("Root/Picture")
			for illustration: String in ["sacred_apple", "return_cider", "cure_withheld", "return_cider"]:
				await frames(38)
				epilogue._advance()
				check(picture.texture != null and picture.texture.resource_path.ends_with("ending_" + illustration + "_elizabeth_v2.png"),
					"Epilogue page %d: updated Elizabeth illustration" % epilogue.page)
		check(boss._shots.is_empty(),kind+": projectiles cleaned")
		check(not is_instance_valid(boss._arena_heart),kind+": hearts cleaned")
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
	for kind: String in ["fish_man","eye_flower","rabbit","arachnid_medium","orange_moth","devil_fly","blemio_limb_thrower","pillbug","mandrake","mandrake_aggressive","rabbit_statue","eden_mushroom"]:
		print("ENEMY ",kind)
		hero.position = Vector2(500,624)
		hero.velocity = Vector2.ZERO
		var enemy: Node2D = load("res://scenes/enemies/"+kind+".tscn").instantiate()
		enemy.position = Vector2(650 if kind in ["fish_man","eye_flower","blemio_limb_thrower"] else 560,560 if kind in ["orange_moth","devil_fly"] else 624)
		world.add_child(enemy)
		var seen: Dictionary = {}
		var emitted: bool = false
		var faced_target: bool = false
		var mushroom_directions: Dictionary = {}
		for tick: int in 540:
			await get_tree().physics_frame
			if not is_instance_valid(enemy): break
			seen[enemy.get("state")] = true
			if enemy is DeliveryShooter and not enemy._shots.is_empty():
				emitted = true
				if kind == "fish_man": check(enemy._shots.size() <= 1, "Fish: one live projectile")
			if kind == "arachnid_medium" and tick == 180:
				hero.position.x = enemy.position.x - 130.0
				hero.velocity = Vector2.ZERO
			if enemy is BlemioLimbThrower and enemy.state == &"throw":
				faced_target = faced_target or (enemy.art.flip_h == (hero.global_position.x > enemy.global_position.x))
			if kind == "eden_mushroom" and tick % 120 == 0:
				hero.position.x = enemy.position.x + (120.0 if tick % 240 == 0 else -120.0)
				hero.velocity = Vector2.ZERO
			if kind == "eden_mushroom" and enemy.state == &"hop" and enemy.state_elapsed < 0.016:
				mushroom_directions[enemy.facing] = true
				check(enemy.art.flip_h and enemy.velocity.x * enemy.facing > 0, "Mushroom: faces its takeoff direction")
		if kind in ["rabbit","arachnid_medium","orange_moth"]: check(seen.has(&"attack"),kind+": delivered attack used")
		if kind == "rabbit_statue":
			check(seen.has(&"big_jump") and seen.has(&"recover"), "Statue: attack lands and recovers")
		if kind == "arachnid_medium":
			check(seen.has(&"jump") and seen.has(&"land"), "Medium spider: jumps and lands")
		if kind == "eden_mushroom":
			check(mushroom_directions.has(-1) and mushroom_directions.has(1), "Mushroom: attacks toward both sides")
			var mushroom := enemy as EdenEnemy
			var limit := EncounterLimit.new()
			limit.bounds = Rect2(-108, -256, 216, 288)
			limit.recover_offscreen = false
			enemy.add_child(limit)
			mushroom.set("encounter_limit", limit)
			mushroom.global_position = limit.home + Vector2(79, 0)
			hero.global_position = limit.home + Vector2(200, 0)
			mushroom._enter(&"idle")
			check(mushroom.receive_hit(hero.global_position, 1) and mushroom.state == &"hurt", "Mushroom: survives and reacts to sword damage")
			var resumed_hop := false
			for tick: int in 165:
				await frames(1)
				if mushroom.state == &"hop":
					resumed_hop = true
					check(mushroom.facing == 1 and mushroom.velocity.x > 0, "Mushroom: shortens its first hop near the edge and faces Elizabeth")
					break
			check(resumed_hop, "Mushroom: resumes movement after a hit")
		if kind == "blemio_limb_thrower":
			check(faced_target, "Mini blemio: throw animation faces Elizabeth")
			check(enemy.hits_to_defeat == 6, "Mini blemio: two fewer upgraded sword hits")
		if enemy is DeliveryShooter:
			check(emitted,kind+": emits projectile")
			enemy.receive_hit(hero.global_position,1000)
			check(enemy._shots.is_empty(),kind+": cancels projectiles on death")
			if kind == "fish_man": check(enemy.hits_to_defeat == 6, "Fish: two fewer upgraded sword hits")
		if is_instance_valid(enemy): enemy.queue_free()
		await frames(5)
	# Check the new sword sequence and a real jump with the gameplay camera.
	hero.position = Vector2(500,624)
	hero.controls_enabled = true
	hero.can_attack = true
	hero._immune_left = 0
	await frames(90)
	hero._start_attack()
	check(hero.action == &"attack_start", "Elizabeth: draws the sword before striking")
	var attack_states: Dictionary = {}
	for tick: int in 90:
		attack_states[hero.action] = true
		if hero.action in [&"attack_start", &"attack_end"]:
			check(not hero._damage_window, "Elizabeth: damage is confined to the swing")
		await frames(1)
	check(attack_states.has(&"attack") and attack_states.has(&"attack_end"), "Elizabeth: sword sequence plays through")
	check(hero.action == &"","Elizabeth: attack returns to locomotion")
	var camera := preload("res://src/world/grounded_camera.gd").new() as Camera2D
	hero.add_child(camera)
	await frames(3)
	var ground_view := camera.global_position.y
	var start_y := hero.global_position.y
	Input.action_press(&"jump")
	await frames(4)
	Input.action_release(&"jump")
	await frames(6)
	check(hero.global_position.y < start_y - 15, "Elizabeth: actually jumped")
	check(is_equal_approx(camera.global_position.y, ground_view), "Camera: stays at ground height during a jump")
	await frames(60)
	hero.global_position.y -= 320
	await frames(2)
	check(camera.global_position.y < ground_view - 200, "Camera: follows a significant elevation change")
	world.queue_free()
	await frames(5)
