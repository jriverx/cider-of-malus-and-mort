extends Node2D

@export var recovery_bounds := Rect2(-128,-896,12544,2944)
@export_range(16,192,1) var interaction_distance: float = 96.0
@export_multiline var poison_reward_thought: String = "Has conseguido un quinto corazón y el poder de veneno. Pulsa Q para lanzarlo."
@export_multiline var double_jump_hint: String = "Pulsa Espacio y vuelve a pulsarlo en el aire para usar el doble salto del Rey Conejo."
@export_multiline var impact_hint: String = "Las losas con grietas se rompen con S + J en el aire. El impacto también daña a los enemigos cercanos."
@export_multiline var introduction: Array[String] = [
	"Elizabeth: Hola, me llamo Elizabeth. El Rey Conejo me advirtió que los Blemios tomaron estas canteras, necesito cruzarlas para llegar a la iglesia",
	"Topo: Hola Elizabeth, este refugio está fuera del alcance de sus patrullas",
	"Elizabeth: ¿Qué sucedió exactamente?",
	"Topo: Cuando la Oscuridad arruinó las cosechas, empezaron a exigir parte de nuestras reservas. Decían que sus tierras también se estaban quedando sin alimentos",
	"Elizabeth: ¿Y por eso tomaron la cantera?",
	"Topo: No solo por la comida. Este lugar guardaba provisiones y comunicaba con varios territorios. Quien controle el paso decide quién puede comerciar y quién puede recibir suministros",
	"Elizabeth: Aprovecharon el caos para quedarse con todo",
	"Topo: Primero se llevaron los cargamentos. Después ocuparon las entradas y expulsaron a quienes se resistieron",
	"Topo: Cuando intentamos detenerlos, destruyeron los soportes de los túneles para obligarnos a salir. Parte de la cantera terminó derrumbándose",
	"Topo: Logré escapar, pero me herí la pierna. Mi familia quedó atrapada al otro lado. Espero que hayan encontrado otra salida",
	"Elizabeth: Lo siento mucho. ¿Hay algo que pueda hacer para ayudarte?",
	"Topo: Los dos contrapesos que sostienen este refugio se han soltado. Hay uno a cada lado y, con esta pierna, no puedo alcanzarlos",
	"Topo: Si consigues asegurarlos, te enseñaré una técnica para romper las piedras agrietadas sin dañar tu espada. Te ayudará a atravesar los caminos bloqueados",
	"Elizabeth: De acuerdo. Revisaré los contrapesos antes de que este lugar también se derrumbe"
]
@export_multiline var gratitude: Array[String] = [
	"Topo: Los soportes están firmes otra vez. Gracias, Elizabeth",
	"Elizabeth: Me alegra haber podido ayudar. Ahora debo encontrar una forma de continuar hacia la iglesia",
	"Topo: Creo que esto te servirá. Usamos esta técnica para romper las piedras más frágiles.",
	"Topo: Salta y, mientras estés en el aire, pulsa S y J para caer con fuerza. Así podrás romper las losas agrietadas",
	"Elizabeth: Entonces podré abrir el camino que estaba bloqueado",
	"Topo: Exactamente. Aquí puedes practicar sin peligro.",
	"Topo: Pero ten cuidado cuando salgas. Los Blemios atacan a cualquiera que vean",
	"Elizabeth: ¿Y qué hay del camino hacia la iglesia?",
	"Topo: Está más allá de las cornisas, pero el Gran Blemio vigila la salida y no te permitirá que pases.",
	"Elizabeth: Tendré cuidado. Espero que puedas encontrar a tu familia",
	"Topo: Eso espero yo también. Buena suerte, Elizabeth"
]
@onready var elizabeth: Elizabeth = $Elizabeth
@onready var camera: Camera2D = $Elizabeth/Camera2D
@onready var hud: ForestHUD = $Interface
@onready var mole: BurrowRabbit = $Mole
@onready var arena: GreatBlemioArena = $Arena
@onready var reader: LoreReader = $LoreReader
@onready var hint: Node2D = $InteractionHint
@onready var level_exit: LevelExit = $LevelExit
var progress: Dictionary = {}
var defeated_enemies: Array[StringName] = []
var _busy: bool = true
var _dying: bool = false
var _started: bool = false
var _interaction_armed: bool = false
var _target: Node2D
var _dialogue_kind: StringName = &""
var _last_safe: Marker2D
var _arena_camera: bool = false
var _shade: ColorRect
var _movement_lesson: StringName = &""
var _lesson_elapsed: float = 0.0
var _lesson_performed: bool = false

func interaction_context() -> Dictionary:
	if _busy or _dying or not _started or reader.opened or arena.active: return {}
	if mole.talking: return {"hero": elizabeth, "candidates": [mole], "target": _closest_interaction()}
	var candidates: Array = [mole]
	for mechanism: QuarryMechanism in $Mechanisms.get_children():
		if mechanism.interaction_enabled and not mechanism.active: candidates.append(mechanism)
	candidates.append_array($Readings.get_children())
	return {"hero": elizabeth, "candidates": candidates, "target": _closest_interaction()}

func _ready() -> void:
	_shade = $Transition/Shade
	elizabeth.controls_enabled = false
	elizabeth.get_node("Foley").surface_material = "stone"
	$Enemies.process_mode = Node.PROCESS_MODE_DISABLED
	_connect_hearts()
	elizabeth.healing_charges_changed.connect(hud.set_healing)
	elizabeth.died.connect(_on_player_died)
	hud.continue_requested.connect(_continue_notice)
	hud.thought_started.connect(_on_thought_started)
	mole.conversation_completed.connect(_on_conversation_completed)
	mole.message_shown.connect(_on_mole_message)
	for trigger: QuarryTrigger in $Triggers.get_children(): trigger.triggered.connect(_on_trigger)
	for structure: QuarryStructure in $Structures.get_children(): structure.broken.connect(_on_structure_broken)
	for mechanism: QuarryMechanism in $Mechanisms.get_children(): mechanism.activated.connect(_on_mechanism_activated)
	for enemy: Node2D in $Enemies.get_children():
		var encounter := enemy.get_node_or_null("EncounterLimit") as EncounterLimit
		if encounter != null and encounter.persistence_id != &"": enemy.connect("died",_on_enemy_defeated.bind(encounter.persistence_id))
	arena.encounter_finished.connect(_on_boss_finished)
	arena.combat_started.connect(_update_objective)
	reader.closed.connect(func(): _interaction_armed = false; hud.suppressed = false)
	level_exit.departure_started.connect(_on_departure)
	level_exit.departure_failed.connect(func(): _busy = false; hud.suppressed = false)
	hud.show_equipment(true)
	hud.get_node("Quest").offset_left = -430
	hud.get_node("Quest").offset_right = -92
	_last_safe = $SafePoints/Start
	_restore()
	hud.get_node("HeartHUD").set_hearts(elizabeth.current_hearts,elizabeth.maximum_hearts)
	hud.set_healing(elizabeth.current_healing_charges,elizabeth.maximum_healing_charges)
	_update_objective()
	if SaveManager.notice_shown:
		hud.notice.hide()
		_start_play.call_deferred()
	else: hud.show_notice()

func _connect_hearts() -> void:
	elizabeth.hearts_changed.connect(hud.get_node("HeartHUD").set_hearts)

func _continue_notice() -> void:
	hud.notice.hide()
	SaveManager.notice_shown = true
	while Input.is_action_pressed("ui_accept") or Input.is_action_pressed("jump") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		await get_tree().process_frame
	await get_tree().process_frame
	get_viewport().gui_release_focus()
	_start_play()

func _start_play() -> void:
	if _started: return
	_started = true
	_busy = false
	elizabeth.controls_enabled = true
	$Enemies.process_mode = Node.PROCESS_MODE_INHERIT
	if not SaveManager.has_save() or SaveManager.level_path() != SaveManager.BLEMIOS_LEVEL:
		_save(&"quarry_start")

func _restore() -> void:
	var data: Dictionary = SaveManager.take_pending_entry(SaveManager.BLEMIOS_LEVEL)
	if data.is_empty():
		var saved: Dictionary = SaveManager.snapshot()
		if saved.get("level","") == SaveManager.BLEMIOS_LEVEL: data = saved
	if not data.is_empty():
		progress = data.progress.duplicate(true)
		for id: Variant in data.get("defeated_enemies",[]): defeated_enemies.append(StringName(id))
		SaveManager.restore_abilities(elizabeth,data)
		# Level two always includes the first level's movement rewards.
		elizabeth.maximum_hearts = maxi(4,elizabeth.maximum_hearts)
		if _flag(&"heart_five"): elizabeth.maximum_hearts = 5
		elizabeth.maximum_air_jumps = maxi(1,elizabeth.maximum_air_jumps)
		var marker := $Checkpoints.get_node_or_null(str(data.checkpoint)) as Marker2D
		if marker == null: marker = $Checkpoints/quarry_start
		elizabeth.respawn_at(marker.global_position,data.hearts,data.charges)
		_last_safe = _nearest_safe(marker.global_position)
	else:
		elizabeth.respawn_at($Checkpoints/quarry_start.global_position,4,2)
	elizabeth.can_ground_pound = _flag(&"ground_pound")
	elizabeth.can_poison = _flag(&"poison")
	if _flag(&"ground_pound"): hud.show_lesson(&"ground_pound")
	if _flag(&"poison"): hud.show_lesson(&"poison")
	if _flag(&"heart_five"): elizabeth.maximum_hearts = 5
	for structure: QuarryStructure in $Structures.get_children(): structure.set_destroyed(_flag(structure.progress_key))
	for mechanism: QuarryMechanism in $Mechanisms.get_children():
		mechanism.set_active(_flag(mechanism.mechanism_id))
		mechanism.interaction_enabled = _flag(&"quest_accepted")
	for enemy: Node2D in $Enemies.get_children():
		var encounter := enemy.get_node_or_null("EncounterLimit") as EncounterLimit
		if encounter != null and defeated_enemies.has(encounter.persistence_id):
			enemy.process_mode = Node.PROCESS_MODE_DISABLED
			enemy.collision_layer = 0
			enemy.hide()
			enemy.queue_free()
	$Ladders/Ascent.set_unlocked(_flag(&"ladder_unlocked"))
	for trigger: QuarryTrigger in $Triggers.get_children():
		if trigger.kind == 1: trigger.activated = _flag(trigger.trigger_id)
	if _flag(&"boss_defeated"):
		arena.restore_completed(elizabeth)
		level_exit.enabled = true
		if elizabeth.global_position.x >= arena.global_position.x and elizabeth.global_position.x < arena.global_position.x+1280:
			arena.focus_completed(elizabeth)
			_arena_camera = true
			_set_arena_approach_visible(false)
	camera.reset_smoothing()
	camera.force_update_scroll()

func _flag(key: StringName) -> bool: return progress.get(key,false) == true

func _save(id: StringName) -> void:
	if elizabeth.dead: return
	var data: Dictionary = SaveManager.snapshot()
	if data.get("level","") == SaveManager.BLEMIOS_LEVEL and SaveManager.BLEMIOS_CHECKPOINTS.find(id) <= SaveManager.BLEMIOS_CHECKPOINTS.find(StringName(data.checkpoint)):
		SaveManager.update_progress(progress,SaveManager.BLEMIOS_LEVEL,defeated_enemies)
	else: SaveManager.reach_checkpoint(id,elizabeth,progress,[],SaveManager.BLEMIOS_LEVEL,defeated_enemies)

func _on_enemy_defeated(id: StringName) -> void:
	if not defeated_enemies.has(id): defeated_enemies.append(id)

func _persist() -> void:
	SaveManager.update_progress(progress,SaveManager.BLEMIOS_LEVEL)

func _physics_process(delta: float) -> void:
	if ControlScheme.interaction_released(): _interaction_armed = true
	if _dying or not _started: return
	hud.suppressed = _busy or mole.talking or reader.opened or arena.active
	if _dialogue_kind != &"" and not mole.talking: _dialogue_kind = &""
	if _busy:
		hint.hide()
		return
	_update_contextual_hint(delta)
	if not recovery_bounds.has_point(elizabeth.global_position):
		_request_fall()
		return
	if _arena_camera and arena.completed and (elizabeth.global_position.x < arena.global_position.x or elizabeth.global_position.x > arena.global_position.x+1280):
		arena.camera.enabled = false
		camera.enabled = true
		camera.make_current()
		camera.reset_smoothing()
		_arena_camera = false
		_set_arena_approach_visible(true)
	_target = _closest_interaction()
	hint.visible = _target != null and not reader.opened
	if _target != null: hint.global_position = _target.global_position+Vector2(0,-160)

func _can_interact() -> bool:
	return not _busy and not _dying and elizabeth.controls_enabled and not elizabeth.dead and not elizabeth.is_stunned() and elizabeth.is_on_floor() and elizabeth.action == &"" and not elizabeth.is_swimming()

func _update_contextual_hint(delta: float) -> void:
	if mole.talking or reader.opened or arena.active:
		hud.hint = ""
		return
	if _movement_lesson == &"":
		if not _flag(&"double_jump_lesson") and elizabeth.position.x >= 520 and elizabeth.position.x < 1456:
			_movement_lesson = &"double_jump_lesson"
		elif _flag(&"ground_pound") and not _flag(&"impact_lesson") and elizabeth.position.x >= 4380 and elizabeth.position.x < 4720 and elizabeth.position.y >= 760:
			_movement_lesson = &"impact_lesson"
		_lesson_elapsed = 0.0
		_lesson_performed = false
	if _movement_lesson == &"":
		hud.hint = ""
		return
	_lesson_elapsed += delta
	var learned: bool = (elizabeth.air_jumps_used > 0 or elizabeth.position.x >= 1456) if _movement_lesson == &"double_jump_lesson" else _flag(&"cave_floor_broken")
	_lesson_performed = _lesson_performed or learned
	if (_lesson_elapsed >= 3.0 and _lesson_performed) or _lesson_elapsed >= 8.0:
		progress[_movement_lesson] = true
		_movement_lesson = &""
		hud.hint = ""
		_persist()
	else:
		hud.hint = double_jump_hint if _movement_lesson == &"double_jump_lesson" else impact_hint

func _closest_interaction() -> Node2D:
	if not _can_interact(): return null
	if mole.talking: return mole if elizabeth.global_position.distance_to(mole.global_position) <= minf(interaction_distance,mole.interaction_distance) else null
	var candidates: Array[Node2D] = [mole]
	for item: Node2D in $Mechanisms.get_children():
		if item.interaction_enabled and not item.active: candidates.append(item)
	for paper: LorePaper in $Readings.get_children(): candidates.append(paper)
	var closest: Node2D
	var distance: float = INF
	for candidate: Node2D in candidates:
		var current: float = elizabeth.global_position.distance_to(candidate.global_position)
		var allowed: float = minf(interaction_distance,float(candidate.get("interaction_distance")))
		if current <= allowed and current < distance:
			closest = candidate
			distance = current
	return closest

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(ControlScheme.interaction_action(elizabeth)) or event.is_echo() or not _interaction_armed or get_tree().paused or reader.opened: return
	if not _can_interact(): return
	_target = _closest_interaction()
	if _target == null: return
	_interaction_armed = false
	get_viewport().set_input_as_handled()
	if _target == mole: _talk()
	elif _target is QuarryMechanism: _target.interact(elizabeth)
	elif _target is LorePaper:
		progress[_target.reading_id] = true
		_persist()
		hud.suppressed = true
		reader.open(_target.title,_target.text)

func mechanism_count() -> int:
	return int(_flag(&"mechanism_left"))+int(_flag(&"mechanism_right"))

func _talk() -> void:
	if not mole.talking:
		if not _flag(&"quest_accepted"):
			_dialogue_kind = &"intro"
			mole.messages.assign(introduction)
			if mechanism_count() == 2: mole.messages.append("Elizabeth: He puesto en marcha los dos soportes del refugio")
		elif not _flag(&"ground_pound") and mechanism_count() == 2:
			_dialogue_kind = &"reward"
			mole.messages.assign(gratitude)
		else:
			_dialogue_kind = &"reminder"
			var missing: Array[String] = []
			if not _flag(&"mechanism_left"): missing.append("el de la parte izquierda")
			if not _flag(&"mechanism_right"): missing.append("el de la parte derecha")
			var reminder: String = "Topo: Sigue tu camino Elizabeth."
			if missing.size() == 2: reminder = "Topo: Todavía faltan los dos contrapesos, el izquierdo y el derecho. Ayúdame a asegurarlos antes de que el techo ceda"
			elif not missing.is_empty(): reminder = "Topo: Falta " + missing[0] + ". El refugio no aguantará mucho tiempo así"
			elif _flag(&"ground_pound") and not _flag(&"cave_floor_broken"): reminder = "Topo: Puedes practicar el impacto descendente con la losa agrietada de la derecha. Aquí estarás a salvo de las patrullas"
			elif not _flag(&"ladder_unlocked"): reminder = "Topo: La escalera de las cornisas está sujeta por otro bloque agrietado. Puedes romperlo con el impacto descendente"
			mole.messages.assign([reminder])
		progress[&"mole_met"] = true
		_save(&"mole_refuge")
	mole.interact(elizabeth)
	_update_objective()

func _on_mole_message(index: int) -> void:
	if _dialogue_kind == &"reward" and index == 3:
		mole.art.play(&"teach")
		mole.art.pause()

func _on_conversation_completed() -> void:
	if _dialogue_kind == &"intro":
		progress[&"quest_accepted"] = true
		for mechanism: QuarryMechanism in $Mechanisms.get_children(): mechanism.interaction_enabled = true
		_persist()
	elif _dialogue_kind == &"reward" and not _flag(&"ground_pound"):
		progress[&"ground_pound"] = true
		elizabeth.grant_ground_pound()
		hud.show_lesson(&"ground_pound")
		_save(&"impact_learned")
	_dialogue_kind = &""
	_update_objective()

func _on_mechanism_activated(id: StringName) -> void:
	progress[id] = true
	_persist()
	_update_objective()

func _on_structure_broken(id: StringName) -> void:
	progress[id] = true
	if id == &"ladder_unlocked": $Ladders/Ascent.deploy()
	_persist()
	_update_objective()

func _on_thought_started(id: String) -> void:
	if id.begins_with("thought_"):
		progress[StringName(id)] = true
		_persist()
		_update_objective()

func _on_trigger(trigger: QuarryTrigger, _player: Elizabeth) -> void:
	if _busy or _dying: return
	match trigger.kind:
		0: _save(trigger.trigger_id)
		1:
			var obsolete: bool = (trigger.trigger_id == &"thought_4" and _flag(&"ladder_unlocked")) or (trigger.trigger_id == &"thought_5" and _flag(&"ridge_floor_broken"))
			if not obsolete and not _flag(trigger.trigger_id): hud.queue_thought(str(trigger.trigger_id),trigger.text)
		2:
			var marker := trigger.get_node_or_null(trigger.marker_path) as Marker2D
			if marker != null: _last_safe = marker
		3: _request_fall()
		4:
			if _flag(&"boss_defeated"):
				arena.focus_completed(elizabeth)
				_arena_camera = true
				_set_arena_approach_visible(false)
			elif not arena.active: _begin_boss.call_deferred()

func _begin_boss() -> void:
	if _dying or arena.active or _flag(&"boss_defeated"): return
	_save(&"great_blemio_entry")
	mole.cancel_dialogue()
	camera.enabled = false
	_arena_camera = true
	_set_arena_approach_visible(false)
	arena.start(elizabeth)
	_update_objective()

func _set_arena_approach_visible(value: bool) -> void:
	for path: NodePath in [^"Enemies/13_basic", ^"Enemies/14_limb_thrower"]:
		var enemy := get_node_or_null(path) as Node2D
		if enemy == null or enemy.is_queued_for_deletion(): continue
		if not value and enemy.has_method(&"cancel_projectiles"):
			enemy.call(&"cancel_projectiles")
		enemy.visible = value
		enemy.process_mode = Node.PROCESS_MODE_INHERIT if value else Node.PROCESS_MODE_DISABLED

func _on_boss_finished() -> void:
	if elizabeth.dead or _flag(&"boss_defeated"): return
	progress[&"boss_defeated"] = true
	progress[&"poison"] = true
	progress[&"heart_five"] = true
	elizabeth.grant_poison()
	elizabeth.grant_heart_upgrade(5)
	level_exit.enabled = true
	hud.clear_messages()
	hud.queue_thought("quarry_poison_reward",poison_reward_thought)
	hud.show_lesson(&"poison")
	_save(&"great_blemio_defeated")
	_update_objective()

func _nearest_safe(point: Vector2) -> Marker2D:
	var result: Marker2D = $SafePoints/Start
	var distance: float = INF
	for marker: Marker2D in $SafePoints.get_children():
		var current: float = point.distance_squared_to(marker.global_position)
		if current < distance:
			result = marker
			distance = current
	return result

func _request_fall() -> void:
	if _busy or _dying or elizabeth.dead: return
	_busy = true
	_recover_fall.call_deferred()

func _fade(alpha: float, duration: float = 0.175) -> void:
	var tween := create_tween()
	tween.tween_property(_shade,"color:a",alpha,duration)
	await tween.finished

func _recover_fall() -> void:
	mole.cancel_dialogue()
	elizabeth._immune_left = 0
	elizabeth.receive_hit(elizabeth.global_position,1)
	if elizabeth.dead: return
	var hp: int = elizabeth.current_hearts
	var charges: int = elizabeth.current_healing_charges
	var pound_wait: float = elizabeth.ground_pound.remaining
	var poison_wait: float = elizabeth.venom.remaining
	elizabeth.stop_for_presentation()
	await _fade(1)
	elizabeth.respawn_at(_last_safe.global_position,hp,charges)
	elizabeth.ground_pound.remaining = pound_wait
	elizabeth.venom.remaining = poison_wait
	elizabeth._immune_left = elizabeth.damage_immunity
	camera.reset_smoothing()
	await _fade(0)
	elizabeth.controls_enabled = true
	_busy = false

func _on_player_died() -> void:
	if _dying: return
	_dying = true
	_busy = true
	SaveManager.notice_shown = true
	mole.cancel_dialogue()
	hint.hide()
	arena.stop()
	for node: Node in $Projectiles.get_children():
		if node.has_method("cancel"): node.cancel()
	for container: Node in [$Enemies,$Projectiles,$Pickups,$Structures,$Ambient]:
		container.process_mode = Node.PROCESS_MODE_DISABLED
	await elizabeth.art.animation_finished
	SceneFlow.show_defeat(scene_file_path)

func _on_departure() -> void:
	progress[&"level_completed"] = true
	_save(&"quarry_completed")
	SaveManager.mark_level_completed(&"blemios")
	if level_exit.destination_scene_path == SaveManager.CHURCH_LEVEL:
		SaveManager.prepare_level_transfer(SaveManager.CHURCH_LEVEL, elizabeth)
	_busy = true
	hud.suppressed = true

func _update_objective() -> void:
	var text: String = "Explora las canteras"
	if _flag(&"boss_defeated"): text = "Sigue el camino hacia la iglesia"
	elif arena.active: text = "Vence al guardián de la cantera" if arena._intro_finished else ""
	elif _flag(&"ground_pound"):
		if not _flag(&"cave_floor_broken"): text = "Abre la losa agrietada del refugio"
		elif not _flag(&"ladder_unlocked"): text = "Sigue el paso hacia las cornisas"
		elif not _flag(&"ridge_floor_broken"): text = "Busca una bajada en la cornisa" if _flag(&"thought_5") else "Sigue el paso hacia las cornisas"
		else: text = "Cruza las canteras hacia la iglesia"
	elif _flag(&"quest_accepted"):
		text = "Vuelve con el cantero" if mechanism_count() == 2 else "Asegura el refugio\nContrapesos: %d/2" % mechanism_count()
	elif _flag(&"mole_met"): text = "Habla con el cantero"
	hud.set_objective(text)
