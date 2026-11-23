class_name RoyalBurrow
extends Node2D

@export var world_bounds := Rect2(0, 1600, 11008, 2560)
@export_range(1, 300, 1) var interaction_distance: float = 96.0
@export var released_king_scene: PackedScene = preload("res://scenes/npcs/rabbit_king.tscn")
@export_group("Ratón: presentación")
@export_multiline var introduction: Array[String] = [
	"Ratón: No esperaba visitas. ¿Buscas algo?",
	"Elizabeth: El conejo de las primeras galerías me habló de un cerrajero del palacio. ¿Vive aquí?",
	"Ratón: Lo tienes delante. Aunque hace tiempo que no trabajo allí. ¿Y tú quién eres?",
	"Elizabeth: Me llamo Elizabeth. Necesito hablar con el rey. Busco la Manzana Sagrada",
	"Ratón: Ojalá pueda ayudarte. Aquí también hay enfermos. Algunos dejaron de reconocer a sus vecinos, los demás no se atreven a salir",
	"Ratón: Desde el palacio no responden. Quiero creer que, si conseguimos llegar al rey, todavía habrá algo que hacer",
	"Ratón: Pero hay cuatro guardianes ante la puerta real. Estatuas de conejo. No te fíes de que estén quietos, tendrás que detener a los cuatro",
	"Ratón: Me falta una manivela del taller izquierdo y una piedra de afilar que dejé en la galería de abajo",
	"Ratón: Tráeme las dos. Prepararé la cerradura de la puerta real y reforzaré el filo de tu espada",
	"Ratón: El camino al rey pasa por las cámaras de abajo. Tendrás que ir con cuidado",
	"Ratón: Después tendrás que vencer a los cuatro. Mientras sigan en pie, la puerta real seguirá sellada",
	"Elizabeth: Buscaré las herramientas. Volveré en cuanto las tenga"
]
@export var guardian_explanation_index: int = 6
@export var player_introduction_index: int = 3
@export_multiline var delivery: Array[String] = [
	"Elizabeth: Encontré las herramientas. Aquí están",
	"Ratón: Gracias. A tu espada le vendrá bien un poco de trabajo antes de seguir",
	"Ratón: Ya está. El filo aguantará mejor y la cerradura de la puerta real está preparada",
	"Ratón: Pero ten cuidado: no todos son estatuas inofensivas. Los cuatro guardias te atacarán en cuanto te vean",
	"Ratón: La puerta real seguirá sellada hasta que los hayas vencido. Ojalá encuentres al rey, Elizabeth"
]
@export_multiline var missing_crank: String = "Ratón: Ya tienes la piedra. Falta la manivela del taller izquierdo. Con las dos podré preparar el paso y mejorar tu espada"
@export_multiline var missing_stone: String = "Ratón: Traes la manivela. Aún necesito la piedra de afilar del taller bajo mi casa para terminar el trabajo"
@export_multiline var missing_both: String = "Ratón: Busca la manivela en el taller izquierdo y la piedra de afilar debajo de mi casa. Tráeme las dos antes de enfrentarte a los guardianes"
@export_multiline var helped_reminder: String = "Ratón: La cerradura está preparada. Quedan %d guardianes antes de que puedas pasar. Cuídate, Elizabeth"
@export_multiline var passage_ready: String = "Ratón: El paso al palacio está abierto. Ojalá encuentres al rey, Elizabeth"
@export_group("Rey liberado")
@export_multiline var king_messages: Array[String] = [
	"Rey: No sé qué me pasó. No sé cuánto tiempo he estado así",
	"Elizabeth: Me llamo Elizabeth. Busco la Manzana Sagrada. Dicen que puede curar la oscuridad que se está extendiendo por el reino",
	"Rey: Conozco el camino. Tendrás que continuar por las cantera de los topos hasta llegar a la iglesia donde conseguirás más información.",
	"Elizabeth: ¿Hay algún peligro en las canteras?",
	"Rey: Los Blemios se han apoderado de ellas. Desde que comenzó la oscuridad aprovecharon el caos para conquistar las tierras vecinas.",
	"Elizabeth: ¿Por qué atacaron a los topos?",
	"Rey: No lo sé con certeza. Lo último que supe antes de que la Oscuridad me dominara fue que habían saqueado sus reservas y cerrado el paso hacia la iglesia",
	"Elizabeth: Tendré que ir. No puedo volver sin una cura",
	"Rey: Entonces ten mucho cuidado. Los Blemios no dejarán que atravieses sus territorios fácilmente",
	"Rey: Llévate este don. Podrás saltar una vez más cuando estés en el aire"
]

@onready var galleries: Node2D = $"../RoyalGallery"
@onready var mouse_house: Node2D = $"../MouseHouse"
@onready var room: Node2D = $"../RoyalArenaRoom"
@onready var arena: RabbitKingArena = $"../RoyalArenaRoom/Arena"
@onready var mouse: BurrowRabbit = $"../MouseHouse/Mouse"
@onready var note: LorePaper = $"../MouseHouse/Note"
@onready var door: BurrowGate = $"../RoyalGallery/RoyalDoor"
@onready var guardian_access: StaticBody2D = $"../RoyalGallery/GuardianAccess"
@onready var exit_gate: BurrowGate = $"../RoyalArenaRoom/ExitGate"
@onready var level_exit: LevelExit = $"../RoyalArenaRoom/LevelExit"
@onready var reader: LoreReader = $"../LoreReader"
@onready var hint: Node2D = $InteractionHint
var king: LiberatedRabbitKing
var busy: bool = false
var _level: Node2D
var _player: Elizabeth
var _hud: ForestHUD
var _quest: BurrowQuest
var _dialogue_kind: StringName = &""
var _king_reward_dialogue: bool = false
var _guardian_checkpoint: bool = false

func setup(level: Node2D) -> void:
	_level = level
	_player = level.elizabeth
	_hud = level.hud
	_quest = level.quest
	mouse.conversation_completed.connect(_on_mouse_dialogue_completed)
	mouse.message_shown.connect(_on_mouse_message)
	for item: QuestTool in galleries.get_node("Tools").get_children(): item.collected.connect(_on_tool_collected)
	for i: int in 4:
		galleries.get_node("Guardians/Guardian%d" % (i+1)).connect("died", _on_guardian_defeated.bind(i+1))
		galleries.get_node("Guardians/Guardian%d" % (i+1)).connect("engaged", _on_guardian_discovered)
	arena.encounter_finished.connect(_on_liberation_finished)
	arena.entry_finished.connect(_on_entry_finished)
	exit_gate.locked = true
	level_exit.destination_scene_path = SaveManager.BLEMIOS_LEVEL
	level_exit.departure_started.connect(_on_departure_started)
	level_exit.departure_failed.connect(func(): busy = false; _hud.suppressed = false)
	note.hide()
	reader.closed.connect(func(): _level._interaction_armed = false)

func restore(saved: Dictionary) -> void:
	for i: int in 4:
		if _flag("guardian_%d" % (i+1)):
			var guardian: Node = galleries.get_node("Guardians/Guardian%d" % (i+1))
			galleries.get_node("Guardians").remove_child(guardian)
			guardian.queue_free()
	if _flag("sword_upgrade"): _player.grant_sword_upgrade()
	if _flag("double_jump"):
		_player.grant_double_jump()
		_hud.show_lesson(&"double_jump")
	_refresh_tools_and_mouse()
	door.set_open_state((guardians_defeated() == 4 and route() == "helped") or _flag("king_defeated"))
	exit_gate.set_open_state(_flag("level_completed"))
	exit_gate.locked = not _flag("level_completed")
	level_exit.enabled = _flag("level_completed") and _flag("double_jump")
	if _flag("king_defeated"):
		arena.started = true
		arena.completed = true
		_spawn_restored_king()
	var id: StringName = StringName(saved.get("checkpoint", ""))
	var marker: Marker2D
	match id:
		&"royal_entry": marker = galleries.get_node("Arrival")
		&"mouse_house", &"mouse_reward": marker = mouse_house.get_node("Arrival")
		&"guardian_entry": marker = galleries.get_node("GuardianRespawn")
		&"king_entry": marker = room.get_node("Arrival")
		&"king_defeated", &"burrow_completed": marker = room.get_node("VictoryRespawn")
	if marker != null:
		# Older saves may precede the mandatory delivery for the royal door.
		if id in [&"guardian_entry", &"king_entry"] and not _guardian_access_open():
			marker = galleries.get_node("BeforeGuardians")
		_quest.set_sector(&"mouse_house" if id in [&"mouse_house", &"mouse_reward"] else &"royal")
		_player.respawn_at(marker.global_position, saved.hearts, saved.charges)
		_level.camera.reset_smoothing()
		_level.camera.force_update_scroll()
	var point_rank: int = SaveManager.CHECKPOINTS.find(id)
	_guardian_checkpoint = _guardian_access_open() and point_rank >= SaveManager.CHECKPOINTS.find(&"guardian_entry")
	if _quest.sector in [&"royal", &"mouse_house"]: update_hud()

func _flag(key: String) -> bool:
	return _level.progress.get(key, false) == true

func route() -> String:
	return "helped" if _flag("sword_upgrade") else "pending"

func guardians_defeated() -> int:
	var count: int = 0
	for i: int in 4:
		if _flag("guardian_%d" % (i+1)): count += 1
	return count

func tools_collected() -> int:
	return int(_flag("tool_crank")) + int(_flag("tool_stone"))

func _guardian_access_open() -> bool:
	return route() == "helped" or _flag("king_defeated") or _flag("level_completed")

func _refresh_guardian_access() -> void:
	var opened: bool = _guardian_access_open()
	guardian_access.visible = not opened
	guardian_access.get_node("Collision").set_deferred("disabled", opened)

func _save(point: StringName) -> void:
	_quest._save(point)

func _persist() -> void:
	SaveManager.update_progress(_level.progress)

func _refresh_tools_and_mouse() -> void:
	_refresh_guardian_access()
	for item: QuestTool in galleries.get_node("Tools").get_children():
		item.set_taken(_flag(str(item.item_id)))
	mouse.show()
	note.hide()

func _physics_process(delta: float) -> void:
	if _level == null: return
	hint.hide()
	if _quest.sector not in [&"galleries", &"royal", &"mouse_house"]: return
	if _quest.sector in [&"galleries", &"royal"]:
		var next_sector: StringName = &"royal" if _player.global_position.x >= galleries.global_position.x else &"galleries"
		if _quest.sector != next_sector:
			_quest.set_sector(next_sector)
			if next_sector == &"royal": update_hud()
			else: _quest.update_hud()
		if next_sector == &"royal" and not _flag("royal_entered"):
			_level.progress[&"royal_entered"] = true
			_save(&"royal_entry")
	if _quest.sector == &"galleries": return
	_hud.suppressed = busy or mouse.talking or (is_instance_valid(king) and king.talking)
	if busy or _player.dead or not _player.controls_enabled: return
	if _quest.sector == &"royal":
		var local: Vector2 = galleries.to_local(_player.global_position)
		if not _guardian_checkpoint and local.y >= galleries.get_node("GuardianRespawn").position.y - 8 and local.x < galleries.get_node("GuardianRespawn").position.x + 100 and _player.is_on_floor():
			_guardian_checkpoint = true
			_save(&"guardian_entry")
		if _player.global_position.x >= room.get_node("EntryTrigger").global_position.x and _player.is_on_floor() and not _flag("king_defeated") and not arena.started:
			_start_encounter()
	_hud.hint = _ladder_instruction(delta)
	var target: Node2D = _target()
	if target != null:
		hint.global_position = target.get_node("HintAnchor").global_position
		hint.show()

func _ladder_instruction(delta: float) -> String:
	if _quest.sector != &"royal": return ""
	for ladder: LadderZone in galleries.get_node("Connections").get_children():
		var limits: Vector2 = ladder.climbing_limits(_player.standing_collision.get_rect().size.y)
		if absf(_player.global_position.x-ladder.global_position.x) <= 96 and _player.global_position.y >= limits.x-8 and _player.global_position.y <= limits.y+8:
			return _quest.ladder_lesson(true,delta)
	return _quest.ladder_lesson(false,delta)

func _target() -> Node2D:
	if busy or not _quest.can_interact() or _player.active_ladder != null: return null
	var candidates: Array[Node2D] = []
	if _quest.sector == &"mouse_house":
		if mouse.talking: return mouse
		candidates = [mouse if mouse.visible else note, mouse_house.get_node("ExitDoor")]
	elif _quest.sector == &"royal":
		if is_instance_valid(king) and king.talking: return king
		candidates.append(galleries.get_node("HouseDoor"))
		if not door.is_open and not door.opening and not arena.active: candidates.append(door)
		for paper: Node2D in galleries.get_node("Papers").get_children(): candidates.append(paper)
		if is_instance_valid(king) and king.ready_to_talk: candidates.append(king)
	var nearest: Node2D
	var distance: float = interaction_distance
	for candidate: Node2D in candidates:
		if not is_instance_valid(candidate) or not candidate.is_visible_in_tree(): continue
		var current: float = candidate.global_position.distance_to(_player.global_position)
		if current <= distance:
			nearest = candidate
			distance = current
	return nearest

func interact() -> void:
	var target: Node2D = _target()
	if target == null: return
	if target is LorePaper:
		var paper: LorePaper = target as LorePaper
		_level.progress[paper.reading_id] = true
		_persist()
		_hud.hint = ""
		reader.open(paper.title, paper.text)
	elif target == mouse:
		if not mouse.talking: _prepare_mouse_dialogue()
		mouse.interact(_player)
	elif target == king:
		_king_reward_dialogue = not _flag("double_jump")
		king.interact(_player)
	elif target == door:
		_check_royal_door()
	else:
		_change_house.call_deferred(_quest.sector != &"mouse_house")

func _change_house(entering: bool) -> void:
	if busy: return
	GameAudio.play_effect(&"door_open" if entering else &"door_close")
	busy = true
	_player.controls_enabled = false
	mouse.cancel_dialogue()
	await _quest._fade_to(1.0)
	_quest.set_sector(&"mouse_house" if entering else &"royal")
	_quest._relocate(mouse_house.get_node("Arrival") if entering else galleries.get_node("HouseExit"))
	if entering: _save(&"mouse_house")
	await _quest._fade_to(0.0)
	busy = false
	_player.controls_enabled = true
	update_hud()

func _prepare_mouse_dialogue() -> void:
	if not _flag("mouse_accepted"):
		_dialogue_kind = &"introduction"
		mouse.messages = introduction.duplicate()
		_level.progress[&"mouse_met"] = true
		_persist()
	elif route() == "helped":
		_dialogue_kind = &"reminder"
		mouse.messages = [passage_ready if guardians_defeated() == 4 else helped_reminder % (4 - guardians_defeated())]
	elif tools_collected() == 2:
		_dialogue_kind = &"delivery"
		mouse.messages = delivery.duplicate()
	else:
		_dialogue_kind = &"reminder"
		mouse.messages = [missing_crank if _flag("tool_stone") else (missing_stone if _flag("tool_crank") else missing_both)]

func _on_mouse_message(index: int) -> void:
	if _dialogue_kind == &"introduction" and index == player_introduction_index:
		_level.progress[&"mouse_introduced"] = true
		_persist()
	if _dialogue_kind == &"introduction" and index == guardian_explanation_index:
		_on_guardian_discovered()

func _on_guardian_discovered() -> void:
	if _flag("guardians_known"): return
	_level.progress[&"guardians_known"] = true
	_persist()
	update_hud()

func _on_mouse_dialogue_completed() -> void:
	if _dialogue_kind == &"introduction":
		_level.progress[&"mouse_accepted"] = true
		_persist()
	elif _dialogue_kind == &"delivery" and route() == "pending":
		_level.progress["mouse_route"] = "helped"
		_level.progress[&"sword_upgrade"] = true
		_refresh_guardian_access()
		_player.grant_sword_upgrade()
		_save(&"mouse_reward")
		# A later checkpoint must still retain the delivery, without replacing
		# that checkpoint's recorded hearts or healing charges.
		_persist()
		_hud.show_lesson(&"sword_upgrade")
		_try_helped_opening()
	_dialogue_kind = &""
	update_hud()

func _on_tool_collected(id: StringName) -> void:
	_level.progress[id] = true
	_persist()
	_hud.queue_thought(str(id), "Manivela encontrada" if id == &"tool_crank" else "Piedra de afilar encontrada")
	update_hud()

func _on_guardian_defeated(index: int) -> void:
	_level.progress["guardian_%d" % index] = true
	_level.progress[&"guardians_known"] = true
	_persist()
	_try_helped_opening()
	update_hud()

func _try_helped_opening() -> void:
	if route() == "helped" and guardians_defeated() == 4 and not door.is_open:
		door.locked = false
		door.open()

func _check_royal_door() -> void:
	if route() != "helped":
		var thought: String = "La cerradura no cede. Necesito encontrar al cerrajero del palacio"
		if _flag("mouse_accepted"):
			thought = "Tengo las herramientas. Debo llevárselas al ratón" if tools_collected() == 2 else "El ratón necesita la manivela y la piedra para preparar el paso"
		_hud.queue_thought("mouse_gate", thought)
		return
	if guardians_defeated() != 4:
		_hud.queue_thought("guardians_gate", "La puerta sigue bloqueada. Aún quedan guardianes en pie")
		return
	door.open()
	update_hud()

func _start_encounter() -> void:
	busy = true
	_player.stop_for_presentation()
	_hud.clear_messages()
	_hud.set_objective("")
	_save(&"king_entry")
	door.close()
	door.locked = true
	if arena.start(_player, true, not _flag("king_intro_seen"), door):
		arena.boss.external_npc_interaction = true
		arena.boss.died.connect(_on_king_defeated)
	else:
		busy = false
		_player.controls_enabled = true

func _on_entry_finished() -> void:
	_level.progress[&"king_intro_seen"] = true
	_persist()
	_level._interaction_armed = false
	await get_tree().process_frame
	_player.controls_enabled = true
	busy = false
	arena.begin_combat()
	update_hud()

func _on_king_defeated() -> void:
	_level.progress[&"king_defeated"] = true
	_save(&"king_defeated")
	door.locked = false
	door.open()
	update_hud()

func _on_liberation_finished() -> void:
	if arena.released.get_child_count() > 0:
		_configure_king(arena.released.get_child(0) as LiberatedRabbitKing)
	update_hud()

func _spawn_restored_king() -> void:
	if is_instance_valid(king): return
	var npc := released_king_scene.instantiate() as LiberatedRabbitKing
	npc.player = _player
	npc.external_interaction = true
	npc.skip_appearance = true
	arena.released.add_child(npc)
	npc.global_position = room.get_node("KingPosition").global_position
	_configure_king(npc)

func _configure_king(npc: LiberatedRabbitKing) -> void:
	king = npc
	if not king.ready_to_talk and not king.appeared.is_connected(update_hud): king.appeared.connect(update_hud,CONNECT_ONE_SHOT)
	king.external_interaction = true
	king.messages.assign(king_messages if not _flag("double_jump") else ["Rey: El paso está abierto. Cruza la cantera y sigue hasta la iglesia, Elizabeth"])
	if not king.dialogue_finished.is_connected(_on_king_dialogue_completed): king.dialogue_finished.connect(_on_king_dialogue_completed)

func _on_king_dialogue_completed() -> void:
	if not _king_reward_dialogue or _flag("double_jump"): return
	_level.progress[&"double_jump"] = true
	_level.progress[&"level_completed"] = true
	_player.grant_double_jump()
	_player.grant_heart_upgrade()
	exit_gate.locked = false
	exit_gate.open()
	_save(&"burrow_completed")
	level_exit.enabled = true
	_hud.show_lesson(&"double_jump")
	_king_reward_dialogue = false
	_configure_king(king)
	update_hud()

func _on_departure_started() -> void:
	busy = true
	_hud.suppressed = true
	SaveManager.mark_level_completed(&"burrow")
	SaveManager.prepare_level_transfer(SaveManager.BLEMIOS_LEVEL,_player)

func stop_risks() -> void:
	galleries.get_node("Enemies").process_mode = Node.PROCESS_MODE_DISABLED
	galleries.get_node("Guardians").process_mode = Node.PROCESS_MODE_DISABLED
	if arena.started: arena._on_player_defeated()

func update_hud() -> void:
	var objective: String = "Busca al Rey Conejo"
	if _flag("level_completed"): objective = "Continúa por la salida"
	elif _flag("king_defeated"): objective = "Habla con el Rey Conejo" if is_instance_valid(king) and king.ready_to_talk else ""
	elif arena.active: objective = "Defiéndete del Rey Conejo"
	elif door.is_open or door.opening: objective = "Entra en los aposentos del rey"
	elif route() == "helped": objective = "Vence a las estatuas de conejo\nGuardianes: %d/4" % guardians_defeated()
	elif _flag("mouse_accepted"):
		if tools_collected() == 2:
			objective = "Entrega las herramientas al ratón"
		else:
			var tasks: Array[String] = []
			if not _flag("tool_crank"): tasks.append("Busca la manivela")
			if not _flag("tool_stone"): tasks.append("Busca la piedra de afilar")
			objective = "\n".join(tasks)
	elif _flag("guardians_known"):
		objective = "Habla con el cerrajero"
	_hud.set_objective(objective)
