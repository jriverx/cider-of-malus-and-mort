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
		var level := packed.instantiate()
		get_tree().root.add_child(level)
		get_tree().current_scene = level
		for i: int in 5: await get_tree().physics_frame
		check(level.get_node_or_null("Elizabeth") is Elizabeth, "Hero instantiated: " + name)
		var hero: Elizabeth = level.get_node("Elizabeth")
		for clip: StringName in hero.art.sprite_frames.get_animation_names():
			for index: int in hero.art.sprite_frames.get_frame_count(clip):
				var texture := hero.art.sprite_frames.get_frame_texture(clip, index)
				check(texture != null and texture.resource_path.begins_with("res://assets/delivery/characters/elizabeth/"),
					name + ": updated Elizabeth texture for " + str(clip))
		if name == "church":
			var previous := hero.animation_frames
			hero.animation_frames = level.unarmed_frames
			check(not hero.art.sprite_frames.has_animation(&"attack"), "Crypt: swordless skin")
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
			if name == "rabbit_burrow": points = [Vector2(640,360),Vector2(640,1960),Vector2(8448,3752),Vector2(12128,451),Vector2(5952,3752),Vector2(5824,2464)]
			if name == "church": points = [Vector2(640,120),Vector2(3060,120),Vector2(4200,120),Vector2(14592,120),Vector2(9400,120),Vector2(9040,-1160),Vector2(8160,-370),Vector2(11920,120),Vector2(8620,-1160),Vector2(9250,-1160)]
			if name == "eden_garden": points = [Vector2(640,360),Vector2(3700,520),Vector2(5100,1000),Vector2(8704,360),Vector2(5500,360),Vector2(5140,640)]
			for index: int in points.size():
				if name == "rabbit_burrow":
					level.get_node("Quest").set_sector(&"forest" if index in [0, 3] else &"royal")
				camera.global_position = points[index]
				camera.make_current()
				camera.force_update_scroll()
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("res://.artifacts/level-"+name+"-"+str(index)+".png")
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
