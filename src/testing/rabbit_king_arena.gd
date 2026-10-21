class_name RabbitKingArena
extends Node2D

signal encounter_started
signal encounter_finished

@export var boss_scene: PackedScene
@export var insect_scene: PackedScene
@export_range(0, 16, 1) var maximum_insects: int = 4
@export_range(0, 8, 1) var insects_per_exit: int = 2
@export_range(0, 300, 1) var player_drop_clearance: float = 96.0
@export_range(0.05, 2, 0.05) var shake_duration: float = 0.35
@export_range(0, 30, 0.5) var shake_amount: float = 5.0

@onready var camera: Camera2D = $Camera2D
@onready var insects: Node2D = $Insects
@onready var released: Node2D = $Released
var player: Elizabeth
var boss: RabbitKing
var started: bool = false
var active: bool = false
var completed: bool = false
var _drop_index: int = 0
var _shake_left: float = 0.0
var _shake_elapsed: float = 0.0
var _player_camera: Camera2D

func start(hero: Elizabeth, manual_enemies: Node2D) -> bool:
	if started or boss_scene == null or hero == null: return false
	started = true
	active = true
	player = hero
	for pickup: Node in get_tree().get_nodes_in_group("healing_pickups"):
		pickup.queue_free()
	for enemy: Node in manual_enemies.get_children():
		_disable_contact(enemy)
		manual_enemies.remove_child(enemy)
		enemy.queue_free()
	player.reset_to_spawn()
	player.global_position = $PlayerSpawn.global_position
	player._set_facing(1)
	_player_camera = player.get_node_or_null("Camera2D") as Camera2D
	if _player_camera != null: _player_camera.enabled = false
	camera.enabled = true
	camera.make_current()
	camera.reset_smoothing()
	_set_walls(true)
	boss = boss_scene.instantiate() as RabbitKing
	boss.player = player
	boss.liberation_parent = released
	add_child(boss)
	boss.global_position = $KingSpawn.global_position
	boss.ceiling_exit.connect(_on_ceiling_exit)
	boss.heavy_landing.connect(_on_heavy_landing)
	boss.died.connect(_on_boss_defeated)
	boss.liberation_finished.connect(_on_liberation_finished)
	player.died.connect(_on_player_defeated)
	encounter_started.emit()
	return true

func _process(delta: float) -> void:
	_shake_left = maxf(0.0, _shake_left - delta)
	if _shake_left > 0:
		_shake_elapsed += delta
		var strength: float = shake_amount * _shake_left / shake_duration
		camera.offset = Vector2(sin(_shake_elapsed * 97), cos(_shake_elapsed * 73)) * strength
	else:
		camera.offset = Vector2.ZERO

func _set_walls(enabled: bool) -> void:
	$LeftWall/Collision.set_deferred("disabled", not enabled)
	$RightWall/Collision.set_deferred("disabled", not enabled)

func _on_ceiling_exit() -> void:
	if not active or player.dead or boss.dead: return
	_drop_insects()


func _on_heavy_landing() -> void:
	if not active or player.dead or boss.dead: return
	_shake_left = shake_duration
	_shake_elapsed = 0.0
	for insect: PillbugEnemy in insects.get_children():
		insect.begin_arena_fall()

func _drop_insects() -> void:
	if insect_scene == null: return
	var points: Array[Node] = $CeilingPoints.get_children()
	var available: int = maxi(0, maximum_insects - insects.get_child_count())
	for _i: int in range(mini(insects_per_exit, available)):
		for _attempt: int in range(points.size()):
			var point: Marker2D = points[_drop_index % points.size()] as Marker2D
			_drop_index += 1
			if absf(point.global_position.x - player.global_position.x) < player_drop_clearance: continue
			var occupied: bool = false
			for other: Node2D in insects.get_children():
				if other.global_position.distance_to(point.global_position) < 80.0: occupied = true
			if occupied: continue
			var insect: Node2D = insect_scene.instantiate() as Node2D
			insects.add_child(insect)
			insect.global_position = point.global_position
			insect.call("begin_ceiling_drop")
			break

func _disable_contact(enemy: Node) -> void:
	var contact: Node = enemy.get_node_or_null("Contact")
	if contact != null: contact.set("active", false)
	enemy.set_physics_process(false)

func _clear_insects() -> void:
	for insect: Node in insects.get_children():
		_disable_contact(insect)
		insect.queue_free()
	_shake_left = 0.0
	camera.offset = Vector2.ZERO

func _on_boss_defeated() -> void:
	_clear_insects()

func _on_player_defeated() -> void:
	_clear_insects()
	if is_instance_valid(boss): boss.cancel_attacks()

func _on_liberation_finished(_npc: Node2D) -> void:
	active = false
	completed = true
	_set_walls(false)
	camera.enabled = false
	if is_instance_valid(_player_camera):
		_player_camera.enabled = true
		_player_camera.make_current()
		_player_camera.reset_smoothing()
	encounter_finished.emit()
