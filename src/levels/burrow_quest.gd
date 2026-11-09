class_name BurrowQuest
extends Node2D

@export_group("Sectores")
@export var gallery_bounds := Rect2(0, 0, 4096, 1792)
@export_range(1, 300, 1) var interaction_distance: float = 96.0
@export_range(0.05, 1, 0.05) var fade_duration: float = 0.25
@export_range(1, 5, 0.1) var gate_view_duration: float = 2.0
@export var armed_frames: SpriteFrames
@export var forest_nodes: Array[NodePath] = [^"Background", ^"Terrain", ^"Roots", ^"Ponds", ^"Scenery", ^"Hazards", ^"Ending", ^"Checkpoints", ^"Messages"]
@export_group("Conversación inicial")
@export_multiline var introduction: Array[String] = [
	"Elizabeth: Disculpe. Los conejos del túnel han intentado atacarme",
	"Conejo: Habla bajo. Aquí estás a salvo, pero ellos siguen ahí fuera",
	"Elizabeth: Me llamo Elizabeth. Estoy buscando al rey",
	"Conejo: Al rey… Hace semanas que no sabemos nada de él. Desde que llegó la Oscuridad, esto ya no es un lugar seguro",
	"Elizabeth: En mi pueblo también hay enfermos. Un registro antiguo habla de la Manzana Sagrada y dice que el rey conoce el camino hasta ella",
	"Conejo: Yo cerré el portón cuando empezaron los ataques. No sabía qué otra cosa hacer",
	"Conejo: Y un derrumbe me dejó la pierna así. Apenas puedo salir de esta casa",
	"Elizabeth: Necesito seguir. ¿Hay algo que pueda hacer por usted?",
	"Conejo: Usa mi espada para despejar las galerías. En el refugio de abajo queda una reserva de zanahorias que sigue sana. Tráemela",
	"Conejo: Ataca y apártate; otro golpe no siempre los detendrá. Si vuelves con el camino despejado y la comida, te abriré el paso",
	"Elizabeth: De acuerdo. Volveré en cuanto pueda"
]
@export var food_request_index: int = 8
@export_group("Conversación de entrega")
@export_multiline var conclusion: Array[String] = [
	"Elizabeth: Ya he despejado las galerías. Aquí tienes las zanahorias",
	"Conejo: Gracias. Con esto podré aguantar unos días",
	"Conejo: Más allá vive un antiguo cerrajero del palacio. Tiene una casa entre las galerías. Quizá sepa cómo llegar hasta el rey",
	"Conejo: Ten cuidado. Si la Oscuridad ha llegado hasta aquí, puede que también lo haya alcanzado"
]
@export_group("Pensamientos e instrucciones")
@export_multiline var encounter_thought: String = "¿Por qué me atacan? Algo no va bien aquí"
@export_multiline var attack_hint: String = "Presiona J para atacar · También puedes atacar agachada o en el aire"
@export_multiline var heal_hint: String = "Presiona F para recuperar un corazón · Quédate quieta durante 1,25 segundos"
@export_multiline var ladder_hint: String = "W/S para trepar · Espacio + A/D para salir de la escalera"
@export_multiline var missing_food: String = "Conejo: Aún necesitamos las zanahorias sanas del refugio inferior"
@export_multiline var missing_rabbits: String = "Conejo: Todavía quedan %d conejos dominados por la Oscuridad en las galerías"
@export_multiline var missing_both: String = "Conejo: Quedan %d conejos en las galerías y falta la comida del refugio inferior"
@export_multiline var food_already_found: String = "Conejo: Esas zanahorias que traes… Son las del refugio. Guárdalas. Llévate mi espada y despeja también las galerías; entonces podré abrirte el paso"

@onready var galleries: Node2D = $"../Galleries"
@onready var house: Node2D = $"../QuestHouse"
@onready var enemies: Node2D = $"../Galleries/Enemies"
@onready var npc: BurrowRabbit = $"../QuestHouse/Rabbit"
@onready var gate: BurrowGate = $"../Galleries/WoodenGate"
@onready var food: QuestFood = $"../Galleries/Carrots"
@onready var context_hint: Node2D = $InteractionHint
@onready var fade: ColorRect = $Transition/Screen
@onready var gate_camera: Camera2D = $GateCamera

var sector: StringName = &"forest"
var busy: bool = false
var defeated_rabbits: Array[StringName] = []
var _level: Node2D
var _player: Elizabeth
var _hud: ForestHUD
var _camera: Camera2D
var _dialogue_kind: StringName = &""
var _attack_instruction: bool = false
var _attack_left: float = 0.0
var _heal_left: float = 0.0
var _heal_completed: bool = false
var _ladder_hint_left: float = 0.0

func setup(level: Node2D) -> void:
	_level = level
	_player = level.elizabeth
	_hud = level.hud
	_camera = level.camera
	npc.conversation_completed.connect(_on_conversation_completed)
	food.collected.connect(_on_food_collected)
	_player.attack_hit.connect(func(_target: Node2D): _level.progress[&"attack_lesson"] = true)
	_player.hearts_changed.connect(_on_hearts_changed)
	_player.healing_charges_changed.connect(_on_charges_changed)
	for rabbit: RabbitEnemy in enemies.get_children():
		rabbit.died.connect(_on_rabbit_died.bind(rabbit.encounter_id))
	set_sector(&"forest")

func restore(saved: Dictionary) -> void:
	defeated_rabbits.assign(saved.get("defeated_rabbits", []))
	for rabbit: RabbitEnemy in enemies.get_children():
		if rabbit.encounter_id in defeated_rabbits:
			enemies.remove_child(rabbit)
			rabbit.queue_free()
	food.set_taken(_level.progress.get("carrots", false))
	gate.set_open_state(_level.progress.get("gate_open", false))
	if _level.progress.get("sword", false):
		_player.equip_sword(armed_frames)
	var id: StringName = StringName(saved.checkpoint)
	var marker: Marker2D
	match id:
		&"burrow_arrival": marker = $"../Galleries/Arrival"
		&"rabbit_sword", &"rabbit_return": marker = $"../QuestHouse/Arrival"
		&"carrots_found": marker = $"../Galleries/FoodRespawn"
	if marker != null:
		set_sector(&"house" if id in [&"rabbit_sword", &"rabbit_return"] else &"galleries")
		_player.respawn_at(marker.global_position, saved.hearts, saved.charges)
	if sector != &"forest" and _level.progress.get("sword", false):
		_attack_instruction = not _level.progress.get("attack_lesson", false)
	update_hud()
	_camera.reset_smoothing()
	_camera.force_update_scroll()

func set_sector(value: StringName) -> void:
	sector = value
	_player.get_node("Foley").surface_material = "grass" if value == &"forest" else ("wood" if value in [&"house", &"mouse_house"] else "stone")
	for path: NodePath in forest_nodes:
		var node: CanvasItem = _level.get_node(path)
		node.visible = value == &"forest"
		node.process_mode = Node.PROCESS_MODE_INHERIT if value == &"forest" else Node.PROCESS_MODE_DISABLED
	var outdoors: bool = value in [&"galleries", &"royal"]
	galleries.visible = outdoors
	galleries.process_mode = Node.PROCESS_MODE_INHERIT if outdoors else Node.PROCESS_MODE_DISABLED
	house.visible = value == &"house"
	house.process_mode = Node.PROCESS_MODE_INHERIT if value == &"house" else Node.PROCESS_MODE_DISABLED
	for path: NodePath in [^"RoyalGallery", ^"RoyalArenaRoom", ^"MouseHouse"]:
		var node: Node2D = _level.get_node(path)
		var active: bool = (value == &"mouse_house") if path == ^"MouseHouse" else outdoors
		node.visible = active
		node.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
	_level.get_node("UndergroundBackdrop").visible = outdoors
	context_hint.hide()
	var bounds: Rect2
	if value == &"forest":
		bounds = Rect2(0, 0, 32000, 720)
		_level.recovery_bounds = Rect2(-256, -800, 32512, 2200)
	elif outdoors:
		bounds = _level.get_node("Royal").world_bounds
		_level.recovery_bounds = bounds.grow(256)
	elif value == &"mouse_house":
		bounds = Rect2(_level.get_node("MouseHouse").global_position, Vector2(1280,720))
		_level.recovery_bounds = bounds.grow(256)
	else:
		bounds = Rect2(house.global_position, Vector2(1280, 720))
		_level.recovery_bounds = bounds.grow(256)
	_camera.limit_left = int(bounds.position.x)
	_camera.limit_top = int(bounds.position.y)
	_camera.limit_right = int(bounds.end.x)
	_camera.limit_bottom = int(bounds.end.y)
	_camera.position = Vector2(0, -264)
	_camera.make_current()

func enter_burrow() -> void:
	if busy or sector != &"forest": return
	busy = true
	_player.controls_enabled = false
	_level.hint.hide()
	_hud.clear_messages()
	await _fade_to(1.0)
	set_sector(&"galleries")
	_relocate($"../Galleries/Arrival")
	_level.progress[&"completed"] = true
	_save(&"burrow_arrival")
	await _fade_to(0.0)
	busy = false
	_player.controls_enabled = true

func _relocate(marker: Marker2D) -> void:
	_player.global_position = marker.global_position
	_player.velocity = Vector2.ZERO
	_player.actual_motion = Vector2.ZERO
	_camera.reset_smoothing()
	_camera.force_update_scroll()

func can_interact() -> bool:
	return not busy and _player.controls_enabled and not _player.dead and not _player.is_stunned() and _player.is_on_floor() and _player.action == &"" and not _player.is_swimming() and _player.active_ladder == null

func _target() -> Node2D:
	if not can_interact(): return null
	if sector == &"house" and npc.talking: return npc
	var candidates: Array[Node2D] = []
	if sector == &"galleries": candidates = [$"../Galleries/HouseDoor"]
	elif sector == &"house": candidates = [npc, $"../QuestHouse/ExitDoor"]
	var nearest: Node2D
	var distance: float = INF
	for candidate: Node2D in candidates:
		var current: float = _player.global_position.distance_to(candidate.global_position)
		var reach: float = npc.interaction_distance if candidate == npc else interaction_distance
		if current <= reach and current < distance:
			nearest = candidate
			distance = current
	return nearest

func interact() -> void:
	var target: Node2D = _target()
	if target == null: return
	if target == npc:
		if not npc.talking:
			_prepare_dialogue()
		npc.interact(_player)
	else:
		_change_house.call_deferred(sector != &"house")

func _change_house(entering: bool) -> void:
	if busy: return
	GameAudio.play_effect(&"door_open" if entering else &"door_close")
	busy = true
	_player.controls_enabled = false
	npc.cancel_dialogue()
	await _fade_to(1.0)
	set_sector(&"house" if entering else &"galleries")
	_relocate($"../QuestHouse/Arrival" if entering else $"../Galleries/HouseExit")
	if not entering and _level.progress.get("sword", false):
		_attack_instruction = not _level.progress.get("attack_lesson", false)
		_attack_left = 0.0
	await _fade_to(0.0)
	busy = false
	_player.controls_enabled = true

func _prepare_dialogue() -> void:
	if not _level.progress.get("sword", false):
		_dialogue_kind = &"introduction"
		npc.messages = introduction.duplicate()
		if _level.progress.get("carrots", false) and food_request_index >= 0 and food_request_index < npc.messages.size():
			npc.messages[food_request_index] = food_already_found
	elif _level.progress.get("quest_completed", false):
		_dialogue_kind = &"reminder"
		npc.messages = [conclusion[2], conclusion[3]]
	elif objectives_complete():
		_dialogue_kind = &"conclusion"
		npc.messages = conclusion.duplicate()
	else:
		_dialogue_kind = &"reminder"
		var remaining: int = SaveManager.RABBIT_IDS.size() - defeated_rabbits.size()
		var message: String
		if remaining == 0: message = missing_food
		elif _level.progress.get("carrots", false): message = missing_rabbits % remaining
		else: message = missing_both % remaining
		npc.messages = [message]

func objectives_complete() -> bool:
	return defeated_rabbits.size() == SaveManager.RABBIT_IDS.size() and _level.progress.get("carrots", false)

func _on_conversation_completed() -> void:
	if _dialogue_kind == &"introduction":
		_level.progress[&"sword"] = true
		_level.progress[&"quest_accepted"] = true
		_player.equip_sword(armed_frames)
		_save(&"rabbit_sword")
		update_hud()
	elif _dialogue_kind == &"conclusion":
		_open_gate_sequence.call_deferred()
	_dialogue_kind = &""

func _on_food_collected() -> void:
	_level.progress[&"carrots"] = true
	_hud.queue_thought("food", "Estas zanahorias están sanas. Al menos aquí queda algo de comida")
	_save(&"carrots_found")
	update_hud()

func _on_rabbit_died(id: StringName) -> void:
	if not id in defeated_rabbits: defeated_rabbits.append(id)
	update_hud()

func _save(id: StringName) -> void:
	var saved: Dictionary = SaveManager.snapshot()
	if not saved.is_empty() and SaveManager.CHECKPOINTS.find(id) <= SaveManager.CHECKPOINTS.find(StringName(saved.checkpoint)):
		# Food can precede the sword. Upgrade flags only, preserving the later
		# checkpoint's exact resources and its defeated-enemy snapshot.
		SaveManager.update_progress(_level.progress)
	else:
		SaveManager.reach_checkpoint(id, _player, _level.progress, defeated_rabbits)

func _on_hearts_changed(current: int, maximum: int) -> void:
	if current < maximum and _level != null and _level.progress.get("sword", false):
		_heal_completed = false
		_heal_left = 0.0

func _on_charges_changed(current: int, maximum: int) -> void:
	_hud.set_healing(current, maximum)
	if _player.action == &"heal":
		_level.progress[&"heal_lesson"] = true
		_heal_completed = true

func update_hud() -> void:
	_hud.show_equipment(_level.progress.get("sword", false))
	_hud.set_healing(_player.current_healing_charges, _player.maximum_healing_charges)
	_hud.set_quest(_level.progress.get("quest_accepted", false), defeated_rabbits.size(), SaveManager.RABBIT_IDS.size(), _level.progress.get("carrots", false), _level.progress.get("quest_completed", false))

func _physics_process(delta: float) -> void:
	if _level == null or sector not in [&"galleries", &"house"]:
		context_hint.hide()
		return
	_hud.suppressed = busy or npc.talking
	context_hint.hide()
	if busy or _player.dead or not _player.controls_enabled: return
	var target: Node2D = _target()
	if target != null:
		context_hint.global_position = target.get_node("HintAnchor").global_position
		context_hint.show()
	var local: Vector2 = galleries.to_local(_player.global_position)
	if sector == &"galleries" and local.x > 1580 and local.y < 800 and not _level.progress.get("rabbits_thought", false):
		_level.progress[&"rabbits_thought"] = true
		_hud.queue_thought("rabbits", encounter_thought)
	var ladder_instruction: String = ladder_lesson(sector == &"galleries" and _near_ladder(),delta)
	if not ladder_instruction.is_empty():
		_hud.hint = ladder_instruction
		return
	var instruction: String = ""
	if sector == &"galleries" and _attack_instruction:
		_attack_left += delta
		if _player.action in [&"attack", &"attack_air", &"attack_crouch"]:
			_level.progress[&"attack_lesson"] = true
		if _attack_left >= 2.0 and _level.progress.get("attack_lesson", false): _attack_instruction = false
	var needs_healing: bool = _level.progress.get("sword", false) and _player.current_hearts < _player.maximum_hearts and _player.current_healing_charges > 0 and not _heal_completed and not _level.progress.get("heal_lesson", false)
	if needs_healing and (not _attack_instruction or _attack_left >= 2.0):
		_heal_left += delta
		instruction = heal_hint
		if _heal_left >= 8.0: _heal_completed = true
	elif sector == &"galleries" and _attack_instruction:
		instruction = attack_hint
	_hud.hint = instruction

func _near_ladder() -> bool:
	for ladder: LadderZone in $"../Galleries/Connections".get_children():
		var limits: Vector2 = ladder.climbing_limits(_player.standing_collision.get_rect().size.y)
		if absf(_player.global_position.x - ladder.global_position.x) <= interaction_distance and _player.global_position.y >= limits.x - 8 and _player.global_position.y <= limits.y + 8:
			return true
	return false

func ladder_lesson(near: bool, delta: float) -> String:
	_ladder_hint_left = maxf(0.0,_ladder_hint_left-delta)
	if not near: return ""
	if not _level.progress.get("ladder_lesson",false):
		_level.progress[&"ladder_lesson"] = true
		_ladder_hint_left = 6.0
		SaveManager.update_progress(_level.progress,SaveManager.DEFAULT_LEVEL)
	return ladder_hint if _ladder_hint_left > 0.0 else ""

func _open_gate_sequence() -> void:
	if busy or gate.is_open: return
	busy = true
	_player.controls_enabled = false
	_hud.suppressed = true
	context_hint.hide()
	await _fade_to(1.0)
	house.hide()
	galleries.show()
	galleries.process_mode = Node.PROCESS_MODE_INHERIT
	enemies.process_mode = Node.PROCESS_MODE_DISABLED
	var bounds := Rect2(galleries.global_position + gallery_bounds.position, gallery_bounds.size)
	gate_camera.limit_left = int(bounds.position.x)
	gate_camera.limit_top = int(bounds.position.y)
	gate_camera.limit_right = int(bounds.end.x)
	gate_camera.limit_bottom = int(bounds.end.y)
	gate_camera.global_position = $"../Galleries/GateView".global_position
	gate_camera.enabled = true
	gate_camera.make_current()
	await _fade_to(0.0)
	gate.open()
	var elapsed: float = 0.0
	var recorded: bool = false
	while elapsed < gate_view_duration or not gate.is_open:
		await get_tree().physics_frame
		if get_tree().paused: continue
		elapsed += get_physics_process_delta_time()
		if gate.is_open and not recorded:
			recorded = true
			_level.progress[&"quest_completed"] = true
			_level.progress[&"gate_open"] = true
			_save(&"rabbit_return")
			update_hud()
	await _fade_to(1.0)
	enemies.process_mode = Node.PROCESS_MODE_INHERIT
	set_sector(&"house")
	gate_camera.enabled = false
	_camera.reset_smoothing()
	_camera.force_update_scroll()
	await _fade_to(0.0)
	busy = false
	_player.controls_enabled = true
	_hud.suppressed = false

func _fade_to(alpha: float) -> void:
	var tween: Tween = create_tween()
	tween.tween_property(fade, "color:a", alpha, fade_duration)
	await tween.finished
