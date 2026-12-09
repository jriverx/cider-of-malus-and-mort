extends Node
## Run: godot --headless --path . tests/delivery_smoke.tscn
var failures: Array[String] = []

func _ready() -> void:
	_run.call_deferred()

func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)

func _run() -> void:
	await get_tree().process_frame
	var saves: Node = get_tree().root.get_node("SaveManager")
	saves.storage_path = "res://.artifacts/delivery-test-save.cfg"
	saves.completion_storage_path = "res://.artifacts/delivery-test-completion.cfg"
	saves._record = {}
	saves._completed_levels.clear()
	for name: String in ["menu", "tutorial", "burrow", "blemios", "church", "eden"]:
		var stream := load("res://assets/audio/music/delivery/" + name + ".mp3") as AudioStreamMP3
		check(stream != null and stream.loop and stream.get_length() > 10, "Looping music: " + name)
	for name: String in ["rabbit_burrow", "blemios_kingdom", "church", "eden_garden"]:
		print("LOAD_LEVEL ", name)
		var packed := load("res://scenes/levels/" + name + ".tscn") as PackedScene
		check(packed != null, "Load level: " + name)
		if packed == null: continue
		if name == "church":
			saves._record = {"level": SaveManager.CHURCH_LEVEL, "checkpoint": "church_start",
				"progress": {}, "hearts": 5, "charges": 2, "abilities": {"maximum_hearts": 5, "sword_damage": 1}}
		var level := packed.instantiate()
		get_tree().root.add_child(level)
		get_tree().current_scene = level
		for i: int in 5: await get_tree().physics_frame
		check(level.get_node_or_null("Elizabeth") is Elizabeth, "Hero instantiated: " + name)
		var hero: Elizabeth = level.get_node("Elizabeth")
		check(hero.art.sprite_frames.get_frame_texture(&"idle", 0).resource_path.ends_with("_braid.png"), name + ": idle includes Elizabeth's braid")
		for clip: StringName in hero.art.sprite_frames.get_animation_names():
			for index: int in hero.art.sprite_frames.get_frame_count(clip):
				var texture := hero.art.sprite_frames.get_frame_texture(clip, index)
				check(texture != null and texture.resource_path.begins_with("res://assets/delivery/characters/elizabeth/"),
					name + ": updated Elizabeth texture for " + str(clip))
		if name == "church":
			check(hero.sword_damage == 2, "Church upgrades a resumed base sword")
			var probe := PhysicsTestMotionParameters2D.new()
			probe.from = Transform2D(0, Vector2(9288, 1780))
			probe.motion = Vector2(120, 0)
			var wall_hit := PhysicsTestMotionResult2D.new()
			check(PhysicsServer2D.body_test_motion(hero.get_rid(), probe, wall_hit)
				and probe.from.origin.x + wall_hit.get_travel().x < 9344.0,
				"Crypt: collision stops Elizabeth at the finished wall")
			var painted_floor: Sprite2D = level.get_node("Geometry/House/NaveRear/Floor0/Art")
			var trial: Node2D = level.get_node("Geometry/Catacombs/CryptTrial")
			var trial_shadow: Polygon2D = trial.get_node("Darkness")
			var trial_wall: Sprite2D = trial.get_node("RightWall/Art")
			var crypt_shade: Polygon2D = level.get_node("Geometry/Catacombs/CatacombShade")
			var floor_bottom: float = painted_floor.to_global(painted_floor.get_rect().end).y
			check(trial_shadow.to_global(trial_shadow.polygon[0]).y >= floor_bottom
				and trial_wall.global_position.y >= floor_bottom, "Church: trial shading and walls start below the nave floor")
			for point: Vector2 in crypt_shade.polygon:
				check(crypt_shade.to_global(point).y >= floor_bottom, "Church: underground shade clears the full tile face")
			for size: String in ["small", "medium", "large"]:
				var spider_scene := load("res://scenes/enemies/arachnid_" + size + ".tscn") as PackedScene
				var spider := spider_scene.instantiate() as OchreArachnid
				level.add_child(spider)
				var strikes: int = {"small": 3, "medium": 4, "large": 5}[size]
				for strike: int in range(strikes):
					check(spider.receive_hit(hero.global_position, hero.sword_damage), "Church accepts sword strike: " + size)
					check(spider.dead == (strike == strikes - 1), "Church spider strike count: " + size)
				spider.queue_free()
			var previous := hero.animation_frames
			hero.animation_frames = level.unarmed_frames
			check(not hero.art.sprite_frames.has_animation(&"attack"), "Crypt: swordless skin")
			check(hero.art.sprite_frames.get_frame_texture(&"idle", 0).resource_path.ends_with("idle_unarmed_braid.png"),
				"Crypt: idle braid without sword")
			check(hero.art.sprite_frames.get_frame_texture(&"venom", 2).resource_path.ends_with("cast_unarmed.png"),
				"Crypt: swordless poison artwork")
			check(hero.art.sprite_frames.get_frame_texture(&"room_light", 2).resource_path.ends_with("cast_unarmed.png"),
				"Crypt: swordless light artwork")
			hero.animation_frames = previous
		if "--capture" in OS.get_cmdline_user_args():
			level.process_mode = Node.PROCESS_MODE_DISABLED
			for layer: Node in level.find_children("*", "CanvasLayer", true, false): layer.hide()
			var camera := Camera2D.new()
			camera.process_mode = Node.PROCESS_MODE_ALWAYS
			level.add_child(camera)
			var points: Array[Vector2] = [Vector2(640,360)]
			if name == "blemios_kingdom":
				level.get_node("Arena").restore_completed(hero)
				level.get_node("Backgrounds/DryForest").process_mode = Node.PROCESS_MODE_ALWAYS
				points = [Vector2(640,360), Vector2(11136,216), Vector2(8100,-250),
					Vector2(1280,360), Vector2(2920,600), Vector2(5630,664), Vector2(12368,216)]
			if name == "rabbit_burrow": points = [Vector2(640,360),Vector2(640,1960),Vector2(8448,3752),Vector2(12128,451),Vector2(5952,3752),Vector2(5824,2464),Vector2(7060,360),Vector2(7168,3752),Vector2(15248,451),Vector2(27828,451)]
			if name == "rabbit_burrow":
				points.append_array([Vector2(8832,1960), Vector2(6424,2712), Vector2(5904,2712), Vector2(4744,2712)])
			if name == "church": points = [Vector2(640,120),Vector2(3060,120),Vector2(4200,120),Vector2(14592,120),Vector2(9400,120),Vector2(9040,-1160),Vector2(8160,-370),Vector2(11920,120),Vector2(8620,-1160),Vector2(9250,-1160),Vector2(8560,120),Vector2(11112,120),Vector2(8864,1560),Vector2(4032,1560)]
			if name == "eden_garden": points = [Vector2(640,360),Vector2(3700,520),Vector2(5100,1000),Vector2(8704,360),Vector2(5500,360),Vector2(5140,640),Vector2(1376,782)]
			var hero_origin := hero.global_position
			for index: int in points.size():
				var show_crawl := name == "rabbit_burrow" and index == 6
				if name == "rabbit_burrow":
					var sector := &"house" if index == 10 else (&"forest" if index in [0, 3, 6, 8, 9] else &"royal")
					level.get_node("Quest").set_sector(sector)
				if show_crawl:
					hero.global_position = Vector2(7060, 624)
					hero.art.animation = &"crawl"
					hero.art.frame = 2
				if name == "church" and index == 12:
					hero.global_position = Vector2(9306, 1824)
					hero._set_facing(1)
					hero.art.animation = &"attack"
					hero.art.frame = 3
				camera.global_position = points[index]
				camera.make_current()
				camera.force_update_scroll()
				await get_tree().process_frame
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("res://.artifacts/level-"+name+"-"+str(index)+".png")
				if show_crawl:
					hero.global_position = hero_origin
					hero.art.animation = &"idle"
		elif name == "blemios_kingdom":
			var patrol: Node2D = level.get_node("Enemies/13_basic")
			var thrower: Node2D = level.get_node("Enemies/14_limb_thrower")
			var throw_audio: AudioStreamPlayer2D = thrower.get_node("AttackAudio/Action")
			throw_audio.play()
			hero.global_position = Vector2(10720, 480)
			level._begin_boss()
			await get_tree().physics_frame
			check(level.get_node("Arena/Background").visible, "Blemio arena shows delivered scenery")
			var entrance_floor: Sprite2D = level.get_node("Terrain/Entrance/Start/Surface")
			var arena_floor: Sprite2D = level.get_node("Arena/Terrain/Floor/Art")
			check(entrance_floor.texture == arena_floor.texture, "Blemio entrance and arena share the delivered floor")
			check(not patrol.visible and not patrol.can_process(), "Blemio arena hides the approach patrol")
			check(not thrower.visible and not thrower.can_process(), "Blemio arena hides the approach thrower")
			check(throw_audio.stream_paused or not throw_audio.playing, "Blemio arena silences the approach thrower")
			var quarry_floor: Sprite2D = level.get_node("Terrain/BridgeCave/RefugeFloorLeft/Edge")
			check(quarry_floor.texture.resource_path.ends_with("terrain/edge.png"), "Blemio quarry uses the original floor")
			var final_background: Sprite2D = level.get_node("Arena/Background")
			final_background.hide()
			level.get_node("Arena").restore_completed(hero)
			check(final_background.visible and final_background.to_global(final_background.get_rect().end).x > level.get_node("LevelExit").global_position.x,
				"Blemio's second background reaches the exit after restoring a completed fight")
		level.queue_free()
		get_tree().current_scene = null
		for i: int in 3: await get_tree().process_frame
		saves._record = {}
	for name: String in ["fish_man", "eye_flower"]:
		var packed := load("res://scenes/enemies/" + name + ".tscn") as PackedScene
		var enemy := packed.instantiate() as DeliveryShooter
		check(enemy != null, "New shooter type: " + name)
		get_tree().root.add_child(enemy)
		check(enemy.art.sprite_frames.has_animation(&"prepare") and enemy.art.sprite_frames.has_animation(&"release"), "Shooter attack clips: " + name)
		enemy.queue_free()
		await get_tree().process_frame
	for name: String in ["hare_king", "tall_blemio", "spider_queen", "dark_lord_reborn"]:
		var packed := load("res://scenes/bosses/" + name + ".tscn") as PackedScene
		check(packed != null, "New boss resource: " + name)
		if packed == null: continue
		var boss := packed.instantiate() as DeliveryBoss
		check(boss != null, "Independent boss controller: " + name)
		if boss == null: continue
		get_tree().root.add_child(boss)
		check(boss.art.sprite_frames.has_animation(&"attack") and boss.art.sprite_frames.has_animation(&"defeat"), "Boss clips: " + name)
		boss.queue_free()
		await get_tree().process_frame
	print("DELIVERY_SMOKE ", "PASS" if failures.is_empty() else failures)
	get_tree().quit(0 if failures.is_empty() else 1)
