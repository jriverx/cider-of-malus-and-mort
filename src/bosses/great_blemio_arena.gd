class_name GreatBlemioArena
extends Node2D

signal return_requested
signal encounter_finished
signal combat_started
@export var boss_scene: PackedScene
@export var minion_scene: PackedScene
@export var minion_scenes: Array[PackedScene] = []
@export var rock_scene: PackedScene
@export var minimum_spawn_distance: float = 192.0
@export var exit_distance: float = 96.0
@export var room_size := Vector2(1280, 720)
@export var embedded: bool = false
@onready var camera: Camera2D = $Camera2D
@onready var enemies: Node2D = $Enemies
@onready var pickups: Node2D = $Pickups
@onready var projectiles: Node2D = $Projectiles
@onready var title: Label = $Title/Text
@onready var exit_hint: Node2D = $Exit/Hint
var boss: GreatBlemio
var player: Elizabeth
var active: bool = false
var completed: bool = false
var _minion_rng := RandomNumberGenerator.new()
var _generation: int = 0
var _records: Dictionary = {}
var _rocks: Array[WeakRef] = []
var _replacements: Dictionary = {}
var _intro_finished: bool = false
var _armed: bool = false
var _shake_left: float = 0
var _shake_time: float = 0

func _ready() -> void:
	if embedded:
		$Background.hide()
		$Terrain/LeftWall/Collision.disabled = true
		$Exit.hide()

func start(hero: Elizabeth) -> void:
	player = hero
	active = true
	camera.limit_left = int(global_position.x)
	camera.limit_right = int(global_position.x+room_size.x)
	camera.limit_top = int(global_position.y)
	camera.limit_bottom = int(global_position.y+room_size.y)
	camera.enabled = true
	camera.make_current()
	camera.reset_smoothing()
	if not embedded: player.respawn_at($Arrival.global_position, 4, 2)
	if embedded:
		$Terrain/LeftWall/Collision.set_deferred("disabled",false)
	player.stop_for_presentation()
	boss = boss_scene.instantiate()
	boss.position = $BossSpawn.position
	add_child(boss)
	if boss.random_seed == 0: _minion_rng.randomize()
	else: _minion_rng.seed = boss.random_seed
	boss.rock_requested.connect(_on_rock)
	boss.summon_requested.connect(_on_summon)
	boss.cancel_projectiles_requested.connect(_clear_rocks)
	boss.ground_impact.connect(_on_impact)
	boss.died.connect(_on_boss_died)
	boss.defeat_finished.connect(_on_finished)
	boss.begin(player)
	$Exit/Art.hide()
	exit_hint.hide()

func world_bounds() -> Rect2:
	return Rect2(global_position-Vector2(0,400), room_size+Vector2(0,800))

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player): return
	if not Input.is_action_pressed("interact"): _armed = true
	if is_instance_valid(boss) and active and not player.dead:
		if boss.state == &"intro":
			var fraction: float = boss._elapsed/maxf(boss.intro_duration,0.001)
			title.visible = fraction > 0.4
			title.modulate.a = clampf(minf((fraction-0.4)*5,(1-fraction)*7),0,1)
		elif not _intro_finished:
			_intro_finished = true
			title.hide()
			player.controls_enabled = true
			combat_started.emit()
		for id: int in _records.keys():
			var record: Dictionary = _records[id]
			if record.defeated: continue
			var enemy: Node2D = record.reference.get_ref()
			if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
				if not _replacements.has(id):
					_replacements[id] = true
					_replace_add.call_deferred(id, _generation)
			elif not Rect2(global_position, Vector2(1280,900)).has_point(enemy.global_position):
				enemy.global_position = record.spawn
				enemy.velocity = Vector2.ZERO
		if boss.state != &"waiting" and _records.size() < 2:
			var living := false
			for record: Dictionary in _records.values():
				if not record.defeated: living = true
			if not living: boss.minions_cleared()
	_shake_left = maxf(0, _shake_left-delta)
	_shake_time += delta
	camera.offset = Vector2(sin(_shake_time*97),cos(_shake_time*73))*4*_shake_left/0.25 if _shake_left > 0 else Vector2.ZERO
	var can_exit: bool = completed and not player.dead and player.controls_enabled and player.is_on_floor() and player.action == &"" and not player.is_stunned()
	exit_hint.visible = not embedded and can_exit and player.global_position.distance_to($Exit.global_position) < exit_distance

func _unhandled_input(event: InputEvent) -> void:
	if embedded: return
	if get_tree().paused or not completed or not _armed or not exit_hint.visible: return
	if event.is_action_pressed("interact") and not event.is_echo():
		_armed = false
		get_viewport().set_input_as_handled()
		return_requested.emit()

func _on_rock(origin: Vector2, aim: Vector2) -> void:
	if not active or not boss.can_attack(): return
	var rock: GreatBlemioRock = rock_scene.instantiate()
	rock.level_bounds = world_bounds()
	rock.configure(boss, player, origin, aim)
	_rocks.append(weakref(rock))
	rock.spawn_in.call_deferred(projectiles)

func _clear_rocks() -> void:
	for reference: WeakRef in _rocks:
		var rock: Node = reference.get_ref()
		if is_instance_valid(rock): rock.cancel()
	_rocks.clear()

func _on_summon() -> void:
	if not active or boss.dead or player.dead: return
	if boss.minions_present: return
	boss.minions_present = true
	_generation += 1
	_records.clear()
	_replacements.clear()
	_create_adds.call_deferred(_generation)

func _spawn_free(point: Vector2) -> bool:
	if player.global_position.distance_to(point) < minimum_spawn_distance: return false
	var shape := RectangleShape2D.new()
	shape.size = Vector2(144,248)
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0,point+Vector2(0,-126))
	query.collision_mask = 1|2|8
	return get_world_2d().direct_space_state.intersect_shape(query,16).is_empty()

func _create_adds(ticket: int) -> void:
	if is_queued_for_deletion() or ticket != _generation or not active or boss.dead or player.dead or boss.state != &"waiting": return
	var points: Array[Node] = $SpawnPoints.get_children()
	points.sort_custom(func(a: Node2D,b: Node2D): return absf(a.global_position.x-player.global_position.x)>absf(b.global_position.x-player.global_position.x))
	for marker: Marker2D in points:
		if _records.size() == 2: break
		if _spawn_free(marker.global_position): _add(_records.size(),marker.global_position,ticket)
	# No waiting state is allowed to become stuck after an occupied spawn.
	if _records.size() < 2: _retry_missing(ticket)

func _retry_missing(ticket: int) -> void:
	await get_tree().create_timer(0.2,false).timeout
	if not is_queued_for_deletion() and ticket == _generation and active and not boss.dead and not player.dead and boss.state == &"waiting":
		_fill_missing.call_deferred(ticket)

func _fill_missing(ticket: int) -> void:
	if is_queued_for_deletion() or ticket != _generation or not active or boss.dead or player.dead or boss.state != &"waiting": return
	for marker: Marker2D in $SpawnPoints.get_children():
		if _records.size() == 2: return
		if _spawn_free(marker.global_position): _add(_records.size(),marker.global_position,ticket)
	if _records.size() < 2: _retry_missing(ticket)

func _add(id: int, point: Vector2, ticket: int, chosen: PackedScene = null) -> void:
	if chosen == null:
		chosen = minion_scene if minion_scenes.is_empty() else minion_scenes[_minion_rng.randi_range(0,minion_scenes.size()-1)]
	var enemy: CharacterBody2D = chosen.instantiate()
	enemy.position = enemies.to_local(point)
	enemy.set("cleanup_y", global_position.y+1800)
	enemy.set("initial_direction", 1 if player.global_position.x > point.x else -1)
	enemies.add_child(enemy)
	if enemy.has_method("cancel_projectiles"):
		enemy.set("projectiles_path", enemy.get_path_to(projectiles))
		enemy.set("projectile_bounds", world_bounds())
	_records[id] = {"reference":weakref(enemy),"spawn":point,"defeated":false,"scene":chosen}
	enemy.connect("died", _add_died.bind(id,ticket))


func _replace_add(id: int, ticket: int) -> void:
	_replacements.erase(id)
	if ticket != _generation or not active or boss.dead or player.dead or not _records.has(id) or _records[id].defeated: return
	_add(id,_records[id].spawn,ticket,_records[id].scene)

func _add_died(id: int, ticket: int) -> void:
	if ticket != _generation or not active or not _records.has(id): return
	_records[id].defeated = true
	if _records.size() < 2 and boss.state == &"waiting": return
	for record: Dictionary in _records.values():
		if not record.defeated: return
	boss.minions_cleared()

func _on_impact(_point: Vector2) -> void:
	_shake_left = 0.25

func _clear_adds() -> void:
	_generation += 1
	_records.clear()
	_replacements.clear()
	for enemy: Node in enemies.get_children():
		enemy.get_node("Contact").active = false
		if enemy.has_method("suspend_attacks"): enemy.call("suspend_attacks")
		var punch := enemy.get_node_or_null("PunchFacing/Punch")
		if punch != null: punch.active = false
		enemy.collision_layer = 0
		enemy.set_physics_process(false)
		enemy.queue_free()

func _on_boss_died() -> void:
	_clear_rocks()
	_clear_adds()
	title.hide()

func _on_finished() -> void:
	active = false
	completed = true
	if embedded:
		open_passage()
		var fade := create_tween()
		fade.tween_property(boss,"modulate:a",0.0,0.35)
	else: $Exit/Art.show()
	encounter_finished.emit()

func open_passage() -> void:
	$Terrain/LeftWall/Collision.set_deferred("disabled",true)
	$Terrain/RightWall/Collision.set_deferred("disabled",true)

func restore_completed(hero: Elizabeth) -> void:
	player = hero
	completed = true
	active = false
	_intro_finished = true
	open_passage()
	$Exit.hide()

func focus_completed(hero: Elizabeth) -> void:
	player = hero
	camera.limit_left = int(global_position.x)
	camera.limit_right = int(global_position.x+room_size.x)
	camera.limit_top = int(global_position.y)
	camera.limit_bottom = int(global_position.y+room_size.y)
	camera.enabled = true
	camera.make_current()
	camera.reset_smoothing()

func stop() -> void:
	active = false
	completed = false
	if is_instance_valid(boss): boss.cancel_attacks()
	_clear_rocks()
	_clear_adds()
	for item: Node in pickups.get_children(): item.queue_free()
	exit_hint.hide()
	title.hide()
	camera.offset = Vector2.ZERO
