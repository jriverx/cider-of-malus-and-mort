class_name SpectralSpiderArena
extends Node2D

signal encounter_finished

@export var boss_scene: PackedScene
@export var silk_scene: PackedScene
@export var minion_scenes: Array[PackedScene] = []
@export var minimum_spawn_distance: float = 192.0
@export var combat_width: float = 2304.0
@export var exit_corridor_width: float = 512.0
@export_range(1, 12, 0.5) var camera_follow_speed: float = 5.0
@export_file("*.tscn") var exit_destination: String = "res://scenes/ui/main_menu.tscn"
@export var exit_objective: String = "Continúa hasta la salida"
@onready var camera: Camera2D = $Camera2D
@onready var enemies: Node2D = $Enemies
@onready var projectiles: Node2D = $Projectiles
@onready var title: Label = $Title/Text
var boss: SpectralSpider
var player: Elizabeth
var active: bool = false
var completed: bool = false
var _generation: int = 0
var _records: Array[Dictionary] = []
var _pending: Array[PackedScene] = []
var _retry: float = 0
var _shake: float = 0
var _clock: float = 0


func start(hero: Elizabeth) -> void:
	player = hero
	active = true
	camera.limit_left = int(global_position.x)
	camera.limit_right = int(global_position.x + combat_width)
	camera.limit_top = int(global_position.y)
	camera.limit_bottom = int(global_position.y + 720)
	camera.enabled = true
	camera.make_current()
	player.respawn_at($Arrival.global_position, player.current_hearts, player.current_healing_charges)
	player.stop_for_presentation()
	boss = boss_scene.instantiate() as SpectralSpider
	boss.position = $BossSpawn.position
	boss.horizontal_limits = Vector2(448, combat_width - 448)
	add_child(boss)
	boss.silk_requested.connect(_on_silk)
	boss.summon_requested.connect(_on_summon)
	boss.landed.connect(_on_landing)
	boss.combat_started.connect(_on_combat_started)
	boss.died.connect(_on_boss_died)
	boss.defeat_finished.connect(_on_finished)
	boss.begin(player)
	$Exit.enabled = false
	$Exit.destination_scene_path = exit_destination
	$Dust.hide()
	title.hide()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(player): return
	_update_camera(delta)
	_clock += delta
	_shake = maxf(0, _shake - delta)
	camera.offset = Vector2(sin(_clock * 83), cos(_clock * 71)) * 4 * _shake / 0.25
	if player.dead:
		if active: stop()
		return
	if active and is_instance_valid(boss):
		if boss.state == &"transform":
			title.show()
			title.modulate.a = clampf(boss._elapsed / maxf(boss.transformation_duration, 0.01), 0, 1)
		elif boss.state == &"recover" and boss._elapsed < 0.55 and title.visible:
			title.modulate.a = maxf(0, 1 - boss._elapsed / 0.55)
		else: title.hide()
		var present: int = enemies.get_child_count()
		boss.minions_present = present + _pending.size()
		_retry -= delta
		if not _pending.is_empty() and _retry <= 0:
			_retry = 0.20
			_fill_wave.call_deferred(_generation)
		for record: Dictionary in _records:
			if record.defeated: continue
			var enemy: Node2D = record.reference.get_ref()
			if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
				if not record.replacing:
					record.replacing = true
					_replace_minion.call_deferred(record, _generation)
			elif not Rect2(global_position, Vector2(combat_width, 900)).has_point(enemy.global_position):
				enemy.global_position = record.spawn
				enemy.velocity = Vector2.ZERO
	if player.global_position.y > global_position.y + 1050:
		player.respawn_at($Arrival.global_position, player.current_hearts, player.current_healing_charges)


func _on_combat_started() -> void:
	player.controls_enabled = true


func _update_camera(delta: float) -> void:
	var width: float = combat_width + (exit_corridor_width if completed else 0.0)
	var target_x: float = to_local(player.global_position).x
	if active and is_instance_valid(boss):
		# Look toward the opponent while leaving room behind Elizabeth to evade.
		target_x += clampf((boss.global_position.x - player.global_position.x) * 0.65, -384.0, 384.0)
	target_x = clampf(target_x, 640.0, width - 640.0)
	camera.position.x = lerpf(camera.position.x, target_x, 1.0 - exp(-camera_follow_speed * delta))


func is_departing() -> bool:
	return $Exit.transitioning


func _on_silk(origin: Vector2, aim: Vector2, targets: Dictionary) -> void:
	if not active or boss.dead or player.dead: return
	var direction: Vector2 = (aim - origin).normalized()
	for degrees: float in [-12.0, 0.0, 12.0]:
		var shot: SpectralSilk = silk_scene.instantiate() as SpectralSilk
		shot.level_bounds = Rect2(global_position - Vector2(64, 100), Vector2(combat_width + 128, 900))
		shot.configure(boss, player, origin, aim)
		shot.velocity = direction.rotated(deg_to_rad(degrees)) * 380.0
		shot.hit_registry = targets
		shot.spawn_in.call_deferred(projectiles)


func _on_summon() -> void:
	if not active or boss.dead or player.dead or enemies.get_child_count() > 0 or not _pending.is_empty(): return
	_generation += 1
	_records.clear()
	_pending.assign(minion_scenes.slice(0, 3))
	_fill_wave.call_deferred(_generation)


func _free_point(point: Vector2, chosen: PackedScene) -> bool:
	if absf(player.global_position.x - point.x) < minimum_spawn_distance: return false
	# Match the whole drawing of the widest existing minion.
	var shape := RectangleShape2D.new()
	shape.size = Vector2(224, 124)
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0, point + Vector2(0, -63))
	query.collision_mask = 1 | 2 | 8
	# The giant is permeable. Its receiving silhouette does not block summons.
	var excluded: Array[RID] = []
	for part: Area2D in boss.get_node("Facing/Parts").get_children(): excluded.append(part.get_rid())
	query.exclude = excluded
	if chosen == null or not get_world_2d().direct_space_state.intersect_shape(query, 16).is_empty(): return false
	var rectangle := Rect2(point - Vector2(112, 124), Vector2(224, 124))
	for enemy: OchreArachnid in enemies.get_children():
		if rectangle.intersects(enemy.occupied_rect()): return false
	return true


func _fill_wave(ticket: int) -> void:
	if ticket != _generation or not active or boss.dead or player.dead or is_queued_for_deletion(): return
	var points: Array[Node] = $SpawnPoints.get_children()
	points.sort_custom(func(a: Node2D, b: Node2D) -> bool: return absf(a.global_position.x - player.global_position.x) < absf(b.global_position.x - player.global_position.x))
	for marker: Marker2D in points:
		if _pending.is_empty() or enemies.get_child_count() >= 3: break
		var selected: PackedScene = _pending[0]
		if _free_point(marker.global_position, selected):
			_pending.pop_front()
			var record := {"scene": selected, "spawn": marker.global_position, "defeated": false, "replacing": false}
			_records.append(record)
			_create_minion(record)


func _create_minion(record: Dictionary) -> void:
	var enemy: OchreArachnid = record.scene.instantiate() as OchreArachnid
	enemy.position = enemies.to_local(record.spawn)
	enemy.movement_bounds = Rect2(global_position + Vector2(128, 0), Vector2(combat_width - 256, 640))
	enemy.cleanup_y = global_position.y + 1050
	enemy.initial_direction = -1 if record.spawn.x > player.global_position.x else 1
	# Each defeated summon supplies one healing charge; ordinary spiders keep their loot rate.
	(enemy.get_node("HealingDrop") as HealingDrop).probability = 1.0
	enemies.add_child(enemy)
	enemy.begin_emergence()
	# Summoned spiders join the encounter even when the enlarged arena separates them.
	enemy.lose_distance = combat_width
	enemy._player = player
	record.reference = weakref(enemy)
	record.replacing = false
	enemy.died.connect(func(): record.defeated = true)


func _replace_minion(record: Dictionary, ticket: int) -> void:
	if ticket != _generation or not active or boss.dead or player.dead or record.defeated: return
	_create_minion(record)


func _on_landing() -> void:
	_shake = 0.25
	$Dust.global_position = boss.global_position
	$Dust.show()
	$Dust.play(&"dust")


func _clear_risks() -> void:
	_generation += 1
	_pending.clear()
	_records.clear()
	for shot: Node in projectiles.get_children(): shot.cancel()
	for enemy: OchreArachnid in enemies.get_children():
		enemy.suspend_attacks()
		enemy.collision_layer = 0
		enemy.queue_free()


func _on_boss_died() -> void:
	_clear_risks()
	title.hide()


func _on_finished() -> void:
	active = false
	completed = true
	$Terrain/RightWall/Collision.set_deferred("disabled", true)
	camera.limit_right = int(global_position.x + combat_width + exit_corridor_width)
	$Exit.enabled = true
	title.hide()
	encounter_finished.emit()


func stop() -> void:
	active = false
	if is_instance_valid(boss): boss.cancel_attacks()
	_clear_risks()
	_shake = 0
	camera.offset = Vector2.ZERO
	title.hide()
	$Exit.enabled = false
