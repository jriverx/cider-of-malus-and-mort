extends Node2D
## All terrain and connections are authored in the scene, never built at runtime.
@export var recovery_bounds := Rect2(-128, -2560, 16640, 4992)
@export var interaction_distance: float = 96.0
@export var armed_frames: SpriteFrames
@export var unarmed_frames: SpriteFrames
@export var recovery_frames: SpriteFrames
@export var item_names: Dictionary = {}
@export_multiline var hollow_ground_thought: String = "Este suelo suena hueco…"
@export_multiline var sword_found_thought: String = "¡Mi espada! Ahí está. Tengo que recuperarla."
@export_range(1, 6, 1) var exterior_fall_damage: int = 1
@export_range(0.05, 1.0, 0.025) var exterior_fall_fade: float = 0.175
@onready var elizabeth: Elizabeth = $Elizabeth
@onready var camera: Camera2D = $Elizabeth/Camera2D
@onready var hud: ForestHUD = $Interface
@onready var reader: LoreReader = $Reader
@onready var trial: ChurchSpiderTrial = $Geometry/Catacombs/SpiderTrial
@onready var arena: ChurchSpiderArena = $BossArena
@onready var puzzles: ChurchPuzzles = $Geometry/House
@onready var population: ChurchSpiderPopulation = $SpiderPopulation
@onready var _fall_shade: ColorRect = $Atmosphere/FallFade
var progress: Dictionary = {}
var items: Dictionary = {}
var _rooms: Array[ChurchRoom] = []
var _interactions: Array[ChurchInteractable] = []
var _interaction_armed: bool = false
var _busy: bool = true
var _crypt_fall_active: bool = false
var _started: bool = false
var _ghost: ChurchGhost
var _dialogue_kind: StringName
var _camera_zone: Rect2
var _last_checkpoint: StringName = &"church_start"
var _pending_trigger: StringName
var recovery_count: int = 0
var _exterior_safe: Marker2D

func _ready() -> void:
	for room: Node in get_tree().get_nodes_in_group("church_rooms"):
		if is_ancestor_of(room):
			_rooms.append(room)
			room.light_changed.connect(_on_room_light)
	for item: Node in get_tree().get_nodes_in_group("church_interactions"):
		if is_ancestor_of(item): _interactions.append(item)
	for structure: Node in get_tree().get_nodes_in_group("church_structures"):
		if is_ancestor_of(structure): structure.broken.connect(_on_structure_broken)
	for trigger: Node in get_tree().get_nodes_in_group("church_triggers"):
		if is_ancestor_of(trigger): trigger.entered.connect(_on_trigger)
	for ghost: ChurchGhost in $Ghosts.get_children(): ghost.conversation_completed.connect(_on_conversation_completed)
	trial.enemy_defeated.connect(func(_total): _update_objective())
	trial.completed.connect(_on_trial_completed)
	arena.encounter_finished.connect(_on_boss_finished)
	arena.get_node("Exit").departure_started.connect(_on_departure)
	elizabeth.hearts_changed.connect(hud.get_node("HeartHUD").set_hearts)
	elizabeth.healing_charges_changed.connect(hud.set_healing)
	elizabeth.died.connect(_on_player_died)
	puzzles.progress_changed.connect(_on_puzzle_progress)
	population.population_restored.connect(_persist)
	hud.continue_requested.connect(_close_notice)
	hud.show_equipment(true); hud.clear_messages()
	_restore()
	hud.get_node("HeartHUD").set_hearts(elizabeth.current_hearts, elizabeth.maximum_hearts)
	hud.set_healing(elizabeth.current_healing_charges, elizabeth.maximum_healing_charges)
	elizabeth.controls_enabled = false
	hud.suppressed = true
	if not SaveManager.notice_shown:
		SaveManager.notice_shown = true
		hud.show_notice()
	else:
		hud.notice.hide()
		_start_play.call_deferred()

func _close_notice() -> void:
	hud.notice.hide()
	while ControlScheme.held_navigation(): await get_tree().process_frame
	await get_tree().process_frame
	_start_play()

func _start_play() -> void:
	if _started: return
	_started = true; _busy = false
	elizabeth.controls_enabled = true; hud.suppressed = false
	if SaveManager.level_path() != SaveManager.CHURCH_LEVEL or not SaveManager.has_save(): _save(&"church_start")
	if _flag("trial_intro") and _flag("sword_recovered") and not _flag("trial_cleared"):
		_lock_trial(); trial.start(elizabeth)
	_persist()
	_update_objective()

func _flag(id: String) -> bool: return progress.get(id, false) == true

func _restore() -> void:
	var data := SaveManager.take_pending_entry(SaveManager.CHURCH_LEVEL)
	if data.is_empty(): data = SaveManager.snapshot()
	if data.get("level", "") == SaveManager.CHURCH_LEVEL:
		progress = data.progress.duplicate(true)
		_last_checkpoint = StringName(data.checkpoint)
		SaveManager.restore_abilities(elizabeth, data)
		elizabeth.respawn_at($Checkpoints.get_node(str(_last_checkpoint)).global_position, data.hearts, data.charges)
	# Every church route includes the upgraded sword, even when an old save
	# carries the base damage from another level.
	elizabeth.grant_sword_upgrade()
	for item: ChurchInteractable in _interactions:
		if item.kind == 0 and _flag("item_" + String(item.item_id)):
			items[String(item.item_id)] = true; item.finish()
		if item.output_item != &"" and _flag("item_" + String(item.output_item)):
			items[String(item.output_item)] = true; item.completed = true
			if item.has_node("Reward"): item.get_node("Reward").show()
			if item.kind == 9:
				item.setting = item.solution
				if item.has_node("Art"): item.get_node("Art").rotation = (item.setting - 1) * 0.16
		if item.kind == 3 and _flag("door_" + String(item.item_id)):
			for path: NodePath in item.gate_paths: item.get_node(path).set_open(true)
			item.completed = true
		if item.kind == 7 and _flag("attraction"): item.finish()
		if item.kind == 4 and _flag("light_owned"): item.finish()
	for structure: Node in get_tree().get_nodes_in_group("church_structures"):
		if is_ancestor_of(structure): structure.set_destroyed(_flag("broken_" + String(structure.progress_key)))
	for room: ChurchRoom in _rooms:
		var saved: Dictionary = progress.get("room_lights", {})
		if room.enabled and room.manual_light_enabled:
			if not room.lit: room.toggle()
			room.darkness_remaining = 0
		elif saved.has(String(room.name)):
			if room.lit != saved[String(room.name)]: room.toggle()
			room._brightness = float(room.lit)
	elizabeth.attracts_healing = _flag("attraction")
	elizabeth.room_light.enabled = _flag("light_owned")
	$Geometry/Exterior/EntryLadder.set_unlocked(_flag("broken_relic_slab"))
	$Geometry/Catacombs/AscentLadder.set_unlocked(_flag("trial_cleared") and not _flag("house_arrived"))
	$Geometry/Nave/ReturnGate.set_open(false)
	$Geometry/Nave/ReturnGate.locked = true
	$Geometry/Nave/Trapdoor.set_open(false)
	$Geometry/Catacombs/TrialEntrance.locked = false
	$Geometry/Catacombs/TrialEntrance.set_open(true)
	$Geometry/Catacombs/TrialExit.set_open(_flag("trial_cleared") and not _flag("house_arrived"))
	puzzles.restore(progress)
	population.restore()
	$Ghosts/Entrance.visible = not _flag("sword_lost")
	$Ghosts/Trial.hide(); $Ghosts/Final.hide()
	if _flag("sword_recovered"): $Geometry/Catacombs/LostSword.finish()
	if _flag("sword_lost") and not _flag("sword_recovered"):
		elizabeth.animation_frames = unarmed_frames; elizabeth.can_attack = false
	if _flag("boss_defeated"): arena.restore_completed(elizabeth)
	_update_camera(); camera.reset_smoothing()

func _capture_lights() -> void:
	var states: Dictionary = {}
	for room: ChurchRoom in _rooms:
		if room.enabled: states[String(room.name)] = true if room.manual_light_enabled else room.lit
	progress["room_lights"] = states

func _persist() -> void:
	if not _started: return
	_capture_lights(); SaveManager.update_church_progress(elizabeth, progress)

func _save(id: StringName) -> void:
	_capture_lights()
	var points := SaveManager.CHURCH_CHECKPOINTS
	if points.find(id) > points.find(_last_checkpoint): _last_checkpoint = id
	if not SaveManager.reach_checkpoint(id, elizabeth, progress, [], SaveManager.CHURCH_LEVEL): _persist()

func _on_room_light(_lit: bool) -> void: _persist()

func _on_puzzle_progress(changes: Dictionary) -> void:
	progress.merge(changes, true)
	_persist()
	_update_objective()

func _physics_process(_delta: float) -> void:
	if not arena.active and not (_busy and _dialogue_kind == &"boss"):
		arena.camera.enabled = false
		camera.enabled = true
		_update_camera()
	if ControlScheme.interaction_released(): _interaction_armed = true
	if not _started or elizabeth.dead: return
	_check_crypt_ascent()
	if not _busy and not recovery_bounds.has_point(elizabeth.global_position): _recover()
	hud.suppressed = _busy or reader.opened or (is_instance_valid(_ghost) and _ghost.talking) or arena.active
	if _busy or reader.opened: return
	_track_exterior_safe_point()
	_check_hollow_ground()
	if elizabeth.room_light.available(): hud.show_lesson(&"room_light")
	if _pending_trigger != &"":
		var pending := _pending_trigger
		_pending_trigger = &""; _on_trigger(pending, elizabeth)

func _check_crypt_ascent() -> void:
	if not _flag("trial_cleared") or _flag("house_arrived") or elizabeth.active_ladder != null: return
	var ladder: QuarryLadder = $Geometry/Catacombs/AscentLadder
	var feet := elizabeth.global_position
	if absf(feet.x - ladder.global_position.x) > 160.0: return
	# Close under her feet only after her entire body has cleared the opening.
	if feet.y > ladder.global_position.y + 0.5 or feet.y < ladder.global_position.y - 208.0: return
	_arrive_house()

func _arrive_house() -> void:
	if _flag("house_arrived"): return
	$Geometry/Catacombs/TrialExit.close(true)
	$Geometry/Catacombs/AscentLadder.set_unlocked(false)
	GameAudio.play_effect(&"gate_close", $Geometry/Catacombs/TrialExit)
	progress["house_arrived"] = true
	_save(&"house_arrival")
	hud.queue_thought("house", "Estas habitaciones parecen abandonadas. Quizá encuentre algo que explique qué ocurrió aquí.")
	_update_objective()

func _check_hollow_ground() -> void:
	if _flag("hollow_ground_heard") or hollow_ground_thought.is_empty(): return
	var slab: QuarryStructure = $Geometry/Exterior/BreakableSlab
	if slab.destroyed or not elizabeth.controls_enabled or not elizabeth.is_on_floor(): return
	if elizabeth.active_ladder != null or elizabeth.action != &"" or elizabeth.is_stunned(): return
	for i: int in elizabeth.get_slide_collision_count():
		if elizabeth.get_slide_collision(i).get_collider() == slab:
			progress["hollow_ground_heard"] = true
			hud.queue_thought("hollow_ground", hollow_ground_thought)
			_persist()
			return

func _track_exterior_safe_point() -> void:
	if not elizabeth.is_on_floor() or elizabeth.active_ladder != null: return
	if absf(elizabeth.global_position.y - $Geometry/Exterior/StartGround.global_position.y) > 2.0: return
	if elizabeth.global_position.x < 0 or elizabeth.global_position.x >= $Geometry/Exterior/EntryRetainingWall.global_position.x: return
	var distance: float = INF
	for marker: Marker2D in $Geometry/Exterior/FallSafePoints.get_children():
		var current := absf(marker.global_position.x - elizabeth.global_position.x)
		if current < distance:
			distance = current
			_exterior_safe = marker

func _request_exterior_fall() -> void:
	if _busy or elizabeth.dead: return
	_busy = true
	hud.suppressed = true
	_recover_exterior_fall.call_deferred()

func _fade_exterior_fall(alpha: float) -> void:
	var tween := create_tween()
	tween.tween_property(_fall_shade, "color:a", alpha, exterior_fall_fade)
	await tween.finished

func _recover_exterior_fall() -> void:
	# Falling has the same one-heart cost as the quarry's chasms.
	elizabeth._immune_left = 0.0
	elizabeth.receive_hit(elizabeth.global_position, exterior_fall_damage)
	if elizabeth.dead: return
	var hearts := elizabeth.current_hearts
	var charges := elizabeth.current_healing_charges
	var pound_wait: float = elizabeth.ground_pound.remaining
	var poison_wait: float = elizabeth.venom.remaining
	var direction := elizabeth.facing
	var marker := _exterior_safe if is_instance_valid(_exterior_safe) else $Geometry/Exterior/FallSafePoints/Start
	elizabeth.stop_for_presentation()
	elizabeth.velocity.y = 0.0
	await _fade_exterior_fall(1.0)
	elizabeth.respawn_at(marker.global_position, hearts, charges)
	elizabeth.controls_enabled = false
	elizabeth._set_facing(direction)
	elizabeth.ground_pound.remaining = pound_wait
	elizabeth.venom.remaining = poison_wait
	elizabeth._immune_left = elizabeth.damage_immunity
	_update_camera()
	camera.reset_smoothing()
	await _fade_exterior_fall(0.0)
	elizabeth.controls_enabled = true
	_busy = false

func _update_camera() -> void:
	# Door thresholds and ladder mouths can briefly lie between room interiors.
	# Keep the previous sector through those seams instead of jumping outdoors.
	var next := _camera_zone if _camera_zone.has_area() else Rect2(0, -512, 2816, 1984)
	# The entrance shaft also leads back outdoors, between the two room bounds.
	if elizabeth.global_position.x < $Geometry/Exterior/EntryRetainingWall.global_position.x:
		next = Rect2(0, -512, 2816, 1984)
	var size: float = INF
	var surface: String = "sand" if elizabeth.global_position.x < $Geometry/Exterior/EntryRetainingWall.global_position.x and elizabeth.global_position.y <= $Geometry/Exterior/ApproachGround.global_position.y + 8.0 else "stone"
	for room: ChurchRoom in _rooms:
		if Rect2(room.global_position, room.room_size - Vector2(0, 64)).has_point(elizabeth.global_position + Vector2(0, -64)) and room.room_size.x * room.room_size.y < size:
			next = room.camera_bounds; size = room.room_size.x * room.room_size.y
			surface = "stone"
	elizabeth.get_node("Foley").surface_material = surface
	if next == _camera_zone: return
	_camera_zone = next
	camera.limit_left = int(next.position.x); camera.limit_top = int(next.position.y)
	camera.limit_right = int(next.end.x); camera.limit_bottom = int(next.end.y)

func _can_interact() -> bool:
	return _started and not _busy and not reader.opened and not get_tree().paused and not PlayerGuide.opened and not elizabeth.dead and elizabeth.controls_enabled and not elizabeth.is_in_dialogue() and not elizabeth.is_stunned() and elizabeth.is_on_floor() and elizabeth.action == &"" and elizabeth.active_ladder == null

func _closest_interaction() -> ChurchInteractable:
	if not _can_interact(): return null
	var best: ChurchInteractable
	var distance: float = INF
	for candidate: ChurchInteractable in _interactions:
		if not candidate.is_available(): continue
		var d := elizabeth.global_position.distance_to(candidate.global_position)
		if d > minf(interaction_distance, candidate.interaction_distance) or d >= distance: continue
		var ray := PhysicsRayQueryParameters2D.create(elizabeth.global_position + Vector2(0,-72), candidate.global_position + Vector2(0,-64), 1, [elizabeth.get_rid()])
		var hit := get_world_2d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty() and not candidate.is_ancestor_of(hit.collider): continue
		best = candidate; distance = d
	return best

func interaction_context() -> Dictionary:
	if not _can_interact(): return {}
	var candidates: Array[Node2D] = []
	for item: ChurchInteractable in _interactions:
		if item.is_available(): candidates.append(item)
	return {"hero":elizabeth, "candidates":candidates, "target":_closest_interaction()}

func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo() or not _interaction_armed or not (event.is_action_pressed("interact") or event.is_action_pressed("dialogue_advance")): return
	if is_instance_valid(_ghost) and _ghost.talking:
		_interaction_armed = false; get_viewport().set_input_as_handled(); _ghost.advance()
	elif _can_interact() and event.is_action_pressed("interact"):
		var chosen := _closest_interaction()
		if chosen != null:
			_interaction_armed = false; get_viewport().set_input_as_handled(); interact_with(chosen)

func interact_with(chosen: ChurchInteractable) -> void:
	if not chosen.is_available(): return
	if puzzles.is_ancestor_of(chosen) and not puzzles.authorize_interaction(chosen): return
	if chosen is ChurchPuzzleControl:
		puzzles.interact(chosen)
		return
	if chosen.unlock_condition != &"" and not _flag(String(chosen.unlock_condition)):
		hud.queue_thought("locked_" + String(chosen.item_id), chosen.locked_message)
		return
	if chosen.kind == 8:
		if not elizabeth.room_light.enabled:
			reader.open("Un soporte vacío. Parece que antes había algo aquí.", "Hay una pequeña abertura en el soporte. Quizá deba colocar algo aquí.")
		elif not elizabeth.room_light.start(): hud.queue_thought("station_wait", "El cristal todavía está recuperando su brillo.")
		return
	if not chosen.has_light():
		reader.open(chosen.display_name, "Estos detalles solo se distinguen con la luz encendida." if chosen.lighting_requirement != 2 else "La luz oculta sus marcas. Tendré que apagarla."); return
	var missing: PackedStringArray = []
	for id: String in chosen.requirements:
		if not items.get(id, false): missing.append(str(item_names.get(id, id)))
	if not missing.is_empty():
		reader.open(chosen.display_name, chosen.description + "\n\nFalta: " + ", ".join(missing) + "."); return
	match chosen.kind:
		0:
			_grant_item(String(chosen.item_id)); chosen.finish()
		1:
			progress["read_" + String(chosen.item_id)] = true
			reader.open(chosen.display_name, chosen.description)
		9:
			if chosen.settings.is_empty(): return
			var solved := chosen.turn()
			hud.queue_thought("dial_" + String(chosen.item_id) + str(chosen.setting), chosen.display_name + ": " + chosen.settings[chosen.setting] + ".")
			if solved:
				_grant_item(String(chosen.output_item)); chosen.completed = true
				if chosen.has_node("Reward"): chosen.get_node("Reward").show()
		2, 3:
			for path: NodePath in chosen.gate_paths:
				var gate := chosen.get_node(path)
				if gate is ChurchLatch: gate.open()
				elif gate is QuarryLadder: gate.deploy()
			if chosen.kind == 3: progress["door_" + String(chosen.item_id)] = true
			if chosen.item_id == &"courtyard_exit":
				progress["door_apse_lock"] = true
				_save(&"final_door")
			if chosen.output_item != &"": _grant_item(String(chosen.output_item))
			chosen.finish()
			if chosen.has_node("AnimationPlayer"): chosen.get_node("AnimationPlayer").play(&"activate")
		4:
			progress["light_owned"] = true; elizabeth.room_light.enabled = true; chosen.finish()
			puzzles.refresh()
			population.crystal_obtained()
			GameAudio.play_effect(&"discovery", elizabeth)
			hud.show_lesson(&"church_relic")
		5:
			progress["sword_recovered"] = true; elizabeth.equip_sword(armed_frames); chosen.finish()
			_lock_trial(); _save(&"sword_recovered"); _start_trial.call_deferred()
		7:
			progress["attraction"] = true; elizabeth.attracts_healing = true; chosen.finish()
			hud.show_lesson(&"church_attraction")
	_persist(); _update_objective()

func _grant_item(id: String) -> void:
	if items.get(id, false): return
	items[id] = true; progress["item_" + id] = true
	hud.queue_thought("item_" + id, "He encontrado " + str(item_names.get(id, id)) + ".")

func _on_structure_broken(id: StringName) -> void:
	progress["broken_" + String(id)] = true
	if id == &"relic_slab":
		$Geometry/Exterior/EntryLadder.deploy(); progress["entry_ladder"] = true
	_persist()

func _on_trigger(id: StringName, _hero: Elizabeth) -> void:
	if id in [&"exterior_fall_first", &"exterior_fall_second"]:
		if _started: _request_exterior_fall()
		return
	if not _started or _busy:
		_pending_trigger = id; return
	if id == &"entrance" and not _flag("sword_lost"): _begin_conversation($Ghosts/Entrance, &"entrance")
	elif id == &"trial" and not _flag("trial_cleared"):
		_enter_trial()
	elif id == &"house" and _flag("trial_cleared") and not _flag("house_arrived"):
		_arrive_house()
	elif id == &"boss" and _flag("door_apse_lock") and not _flag("boss_defeated") and not arena.active:
		_save(&"spider_entry")
		arena.get_node("Terrain/LeftWall/Collision").set_deferred("disabled", false)
		arena.prepare_view(elizabeth)
		if _flag("boss_intro_seen"): arena.start(elizabeth)
		else: _begin_conversation($Ghosts/Final, &"boss")
	_update_objective()

func _begin_conversation(ghost: ChurchGhost, kind: StringName) -> void:
	camera.offset.x = 384 if kind != &"boss" else 0
	_busy = true; _ghost = ghost; _dialogue_kind = kind; ghost.begin(elizabeth)

func _on_conversation_completed() -> void:
	if _dialogue_kind == &"entrance": _drop_into_crypt.call_deferred()
	elif _dialogue_kind == &"trial":
		_finish_trial_intro.call_deferred()
	elif _dialogue_kind == &"boss":
		progress["boss_intro_seen"] = true; _ghost.hide(); _busy = false; _persist(); arena.start(elizabeth)

func _finish_trial_intro() -> void:
	elizabeth.stop_for_presentation()
	await $Ghosts/Trial.depart()
	camera.offset.x = 0
	progress["trial_intro"] = true
	_persist()
	elizabeth.controls_enabled = true
	_busy = false
	hud.queue_thought("sword_found", sword_found_thought)
	_update_objective()

func _drop_into_crypt() -> void:
	_crypt_fall_active = true
	camera.offset.x = 0
	elizabeth.stop_for_presentation()
	var sword: Sprite2D = $TheftSword
	sword.global_position = elizabeth.global_position + Vector2(32,-68)
	sword.show()
	elizabeth.animation_frames = unarmed_frames; elizabeth.can_attack = false
	var theft := create_tween()
	theft.tween_property(sword, "global_position", $Ghosts/Entrance.global_position + Vector2(0,-70), 0.9).set_trans(Tween.TRANS_SINE)
	theft.tween_property(sword, "modulate:a", 0.0, 0.2)
	await theft.finished
	sword.hide()
	var trap: ChurchLatch = $Geometry/Nave/Trapdoor
	trap.open(); await trap.opened
	progress["sword_lost"] = true; $Ghosts/Entrance.depart()
	elizabeth.animation_frames = unarmed_frames; elizabeth.can_attack = false
	elizabeth._show_one_shot_pose(&"fall")
	var cover: Sprite2D = trap.get_node("Art/Stone")
	var clear_below: float = cover.to_global(cover.get_rect().end).y + elizabeth.standing_collision.get_rect().size.y + 8.0
	var shut: bool = false
	while elizabeth.global_position.y < 1700 or not elizabeth.is_on_floor():
		if not shut and elizabeth.global_position.y > clear_below:
			trap.close(); shut = true
		await get_tree().physics_frame
	# Cinematic control lock suppresses ordinary Foley landing detection.
	GameAudio.play_effect(&"crypt_landing", elizabeth)
	_crypt_fall_active = false
	var combined := elizabeth.art.sprite_frames.duplicate() as SpriteFrames
	combined.add_animation(&"church_recover"); combined.set_animation_loop(&"church_recover", false); combined.set_animation_speed(&"church_recover", 16)
	for i: int in recovery_frames.get_frame_count(&"recover"): combined.add_frame(&"church_recover", recovery_frames.get_frame_texture(&"recover", i))
	elizabeth.art.sprite_frames = combined; elizabeth._play_action(&"church_recover", 1.15)
	await elizabeth.art.animation_finished
	elizabeth._finish_action(); elizabeth.controls_enabled = true; _busy = false
	_save(&"crypt_landing")
	hud.queue_thought("lost_sword", "¡Me ha quitado la espada! Tengo que recuperarla y encontrar una forma de salir de aquí.")
	_update_objective()

func _start_trial() -> void:
	if trial.active or _flag("trial_cleared") or not _flag("sword_recovered"): return
	trial.start(elizabeth)
	_update_objective()

func _enter_trial() -> void:
	_busy = true
	elizabeth.stop_for_presentation()
	camera.offset.x = 0
	_lock_trial(false)
	var entrance: ChurchLatch = $Geometry/Catacombs/TrialEntrance
	if entrance.closing: await entrance.closed
	if elizabeth.dead: return
	elizabeth.controls_enabled = true
	if not _flag("trial_intro") and not _flag("sword_recovered"):
		_begin_conversation($Ghosts/Trial, &"trial")
	else:
		_busy = false

func _lock_trial(immediate: bool = true) -> void:
	$Geometry/Catacombs/TrialEntrance.close(immediate); $Geometry/Catacombs/TrialExit.close(true)
	$Geometry/Catacombs/TrialEntrance.locked = true; $Geometry/Catacombs/TrialExit.locked = true

func _on_trial_completed() -> void:
	progress["trial_cleared"] = true
	$Geometry/Catacombs/TrialEntrance.locked = false; $Geometry/Catacombs/TrialExit.locked = false
	$Geometry/Catacombs/TrialEntrance.open(); $Geometry/Catacombs/TrialExit.open()
	$Geometry/Catacombs/AscentLadder.deploy()
	_save(&"trial_cleared"); _update_objective()

func _on_boss_finished() -> void:
	if elizabeth.dead or _flag("boss_defeated"): return
	progress["boss_defeated"] = true
	elizabeth.grant_heart_upgrade(6)
	elizabeth.sword_damage += 1
	_save(&"spider_defeated")
	hud.queue_thought("reward", "Por fin ha desaparecido... Si el fantasma decía la verdad, este camino me llevará al Jardín del Edén.")
	_update_objective()

func _on_departure() -> void:
	progress["completed"] = true; _save(&"church_completed"); _busy = true
	SaveManager.mark_level_completed(&"church")
	if arena.exit_destination == SaveManager.EDEN_LEVEL:
		SaveManager.prepare_level_transfer(SaveManager.EDEN_LEVEL, elizabeth)

func _update_objective() -> void:
	var text: String = "Explora la iglesia"
	if _flag("sword_lost") and not _flag("sword_recovered"): text = "Recupera tu espada"
	if trial.active: text = "Arañas derrotadas: %d / 12" % trial.defeated
	elif _flag("trial_cleared"): text = "Busca una salida de las catacumbas"
	if _flag("house_arrived"):
		text = puzzles.objective()
	if _flag("door_apse_lock"): text = "Busca el paso hacia el Edén"
	if arena.active: text = ""
	if _flag("boss_defeated"): text = "Continúa hasta la salida"
	hud.set_objective(text)

func _recover() -> void:
	recovery_count += 1
	elizabeth.respawn_at($Checkpoints.get_node(str(_last_checkpoint)).global_position, elizabeth.current_hearts, elizabeth.current_healing_charges)
	camera.reset_smoothing()

func _on_player_died() -> void:
	_busy = true; trial.stop(); arena.stop()
	for enemy: Node in $Enemies.get_children():
		if enemy.has_method("suspend_attacks"): enemy.suspend_attacks()
	await elizabeth.art.animation_finished
	SceneFlow.show_defeat(scene_file_path, int(SaveManager.snapshot().get("charges", 2)))
