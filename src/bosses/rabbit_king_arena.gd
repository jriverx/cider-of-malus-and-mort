class_name RabbitKingArena
extends Node2D

signal encounter_started
signal encounter_finished
signal entry_finished
@export var boss_scene: PackedScene
@export var insect_scene: PackedScene
@export var enemy_cleanup_y: float = 5000.0
@export var boss_title: String = "Rey Conejo Oscuro"
@export_multiline var entry_thought: String = "¿No hay nadie? ¿Dónde estará el rey?"
@onready var camera: Camera2D = $Camera2D
@onready var insects: Node2D = $Insects
@onready var released: Node2D = $Released
var player: Elizabeth
var boss: DeliveryBoss
var started: bool = false
var active: bool = false
var completed: bool = false
var presenting: bool = false
var _entry_elapsed: float = 0.0
var _entry_pause: float = 1.2
var _entry_landing_left: float = 0.0
var _entry_falling: bool = false
var _player_camera: Camera2D
var _shake_left: float = 0.0

func start(hero: Elizabeth, with_entry: bool = false, full_entry: bool = true, _entrance: BurrowGate = null) -> bool:
	if started or boss_scene == null or hero == null or hero.dead: return false
	started = true
	player = hero
	_player_camera = player.get_node_or_null("Camera2D") as Camera2D
	if _player_camera != null: _player_camera.enabled = false
	camera.enabled = true
	camera.global_position.x = player.global_position.x
	camera.make_current()
	camera.reset_smoothing()
	boss = boss_scene.instantiate() as DeliveryBoss
	boss.position = $KingSpawn.position + (Vector2(0, -790) if with_entry else Vector2.ZERO)
	add_child(boss)
	boss.player = player
	boss._face_player()
	boss.died.connect(func(): $Entry/Title.hide())
	boss.defeat_finished.connect(_release_king)
	boss.ground_impact.connect(func(_point: Vector2): _shake_left = 0.3)
	player.died.connect(_on_player_defeated)
	presenting = with_entry
	_entry_pause = 1.2 if full_entry else 0.16
	_entry_elapsed = 0.0
	_entry_falling = false
	_entry_landing_left = 0.0
	$Entry/Thought/Text.text = entry_thought
	$Entry/Title.text = boss_title
	if not with_entry: begin_combat()
	return true

func _physics_process(delta: float) -> void:
	if not presenting: return
	_entry_elapsed += delta
	$Entry/Thought.visible = _entry_pause > 1.0 and _entry_elapsed < _entry_pause
	if _entry_landing_left > 0.0:
		_entry_landing_left = maxf(0.0, _entry_landing_left - delta)
		if _entry_landing_left > 0.0: return
		presenting = false
		$Entry/Title.hide()
		entry_finished.emit()
		return
	if _entry_elapsed < _entry_pause: return
	if not _entry_falling:
		_entry_falling = true
		boss.play_clip(&"fall", 1.05)
	camera.global_position.x = lerpf(camera.global_position.x, boss.global_position.x - 150, 1.0 - exp(-delta * 4))
	boss.velocity.y += boss.gravity * delta
	boss.move_and_slide()
	if boss.is_on_floor():
		_entry_landing_left = 0.75
		boss.play_clip(&"land", 0.55)
		_shake_left = 0.22
		$Entry/Title.show()

func begin_combat() -> void:
	if active or not is_instance_valid(boss) or boss.dead: return
	active = true
	boss.begin(player)
	encounter_started.emit()

func _process(delta: float) -> void:
	if not active and not presenting: return
	if active and is_instance_valid(player):
		camera.global_position.x = lerpf(camera.global_position.x, player.global_position.x, 1.0 - exp(-delta * 4))
	_shake_left = maxf(0, _shake_left - delta)
	camera.offset = Vector2(sin(_shake_left * 90),cos(_shake_left * 75)) * _shake_left * 12

func _release_king() -> void:
	if not is_instance_valid(player) or player.dead: return
	var npc := preload("res://scenes/npcs/rabbit_king.tscn").instantiate() as LiberatedRabbitKing
	npc.player = player
	npc.external_interaction = boss.external_npc_interaction
	released.add_child(npc)
	npc.global_position = boss.global_position
	boss.hide()
	active = false
	completed = true
	camera.enabled = false
	if is_instance_valid(_player_camera):
		_player_camera.enabled = true
		_player_camera.make_current()
		_player_camera.reset_smoothing()
	encounter_finished.emit()

func _on_player_defeated() -> void:
	active = false
	presenting = false
	$Entry/Thought.hide()
	$Entry/Title.hide()
	camera.offset = Vector2.ZERO
	if is_instance_valid(boss): boss.cancel_attacks()
