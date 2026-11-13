class_name ChurchSpiderPopulation
extends Node
## Authored spawn markers; terrain and puzzle geometry are never generated here.
signal population_restored
signal spider_spawned(spider: OchreArachnid, restored: bool)
@export_node_path("Node2D") var house_path := NodePath("../Geometry/House")
@export_node_path("Node2D") var enemies_path := NodePath("../Enemies")
@export_node_path("CharacterBody2D") var player_path := NodePath("../Elizabeth")
@export var spider_scenes: Array[PackedScene] = []
@export_range(10, 90, 1) var minimum_interval: float = 24.0
@export_range(10, 90, 1) var maximum_interval: float = 42.0
@export_range(1, 6, 1) var maximum_extras: int = 3
@export_range(8, 16, 1) var maximum_alive: int = 11
@export var minimum_player_distance: float = 320.0
@export var random_seed: int = 0
var _rng := RandomNumberGenerator.new()
var _templates: Dictionary = {}
var _restore_pending: Array[StringName] = []
var _remaining: float = 0
var _queued: bool = false
var _refresh_requested: bool = false
var _restore_retry: float = 0
var _level: Node
@onready var _house: ChurchPuzzles = get_node(house_path)
@onready var _enemies: Node2D = get_node(enemies_path)
@onready var _hero: Elizabeth = get_node(player_path)

func _ready() -> void:
	_level = get_parent()
	if random_seed == 0: _rng.randomize()
	else: _rng.seed = random_seed
	_remaining = _rng.randf_range(minimum_interval, maximum_interval)
	for actor: Node in _enemies.get_children():
		if not actor is OchreArachnid: continue
		var id := StringName(actor.name)
		actor.set_meta(&"church_spawn_id", id)
		_templates[id] = {"scene": load(actor.scene_file_path), "position": actor.global_position,
			"bounds": actor.movement_bounds, "patrol": actor.patrol_distance}

func restore() -> void:
	if _house.flag("light_owned") and not _house.flag("crystal_population_restored"):
		crystal_obtained()

func crystal_obtained() -> void:
	if _house.flag("crystal_population_restored") or _refresh_requested: return
	_refresh_requested = true
	_remaining = _rng.randf_range(minimum_interval, maximum_interval)
	for id: StringName in _templates:
		var actor := _actor_for(id)
		if actor == null or actor.dead: _restore_pending.append(id)
	_finish_refresh_if_ready()

func _actor_for(id: StringName) -> OchreArachnid:
	for actor: Node in _enemies.get_children():
		if actor is OchreArachnid and actor.get_meta(&"church_spawn_id", &"") == id and not actor.dead:
			return actor
	return null

func _eligible() -> bool:
	return not get_tree().paused and not PlayerGuide.opened and is_instance_valid(_hero) and not _hero.dead and _level.get("_started") == true and _level.get("_busy") != true and _hero.controls_enabled and _house.flag("garden_gate_examined") and not _house.flag("door_courtyard_exit") and not _house.flag("boss_defeated")

func _physics_process(delta: float) -> void:
	if not _eligible(): return
	_remaining -= delta
	_restore_retry = maxf(0, _restore_retry - delta)
	if _queued: return
	if not _restore_pending.is_empty() and _restore_retry > 0: return
	if not _restore_pending.is_empty() or _remaining <= 0:
		_queued = true
		_spawn_next.call_deferred()

func _room_at(point: Vector2) -> ChurchRoom:
	for child: Node in _house.get_children():
		if child is ChurchRoom and Rect2(child.global_position, child.room_size - Vector2(0, 64)).has_point(point + Vector2(0, -64)):
			return child
	return null

func _spawn_next() -> void:
	_queued = false
	if not is_inside_tree() or not _eligible(): return
	for id: StringName in _restore_pending.duplicate():
		var data: Dictionary = _templates[id]
		if _actor_for(id) != null:
			_restore_pending.erase(id)
			continue
		for offset: float in [0.0, 192.0, -192.0, 384.0, -384.0]:
			if _try_spawn(data.scene, data.position + Vector2(offset, 0), id, data.bounds, data.patrol, true):
				_restore_pending.erase(id)
				_finish_refresh_if_ready()
				return
	_finish_refresh_if_ready()
	if not _restore_pending.is_empty(): _restore_retry = 0.5
	if _remaining > 0: return
	var alive := 0
	var extras := 0
	for actor: Node in _enemies.get_children():
		if actor is OchreArachnid and not actor.dead:
			alive += 1
			if actor.get_meta(&"church_extra", false): extras += 1
	if alive >= maximum_alive or extras >= maximum_extras:
		_remaining = 3.0
		return
	var markers := _house.get_node("PopulationSpawns").get_children()
	# Fisher-Yates uses the encounter RNG, so QA seeds reproduce every choice.
	for i: int in range(markers.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var other: Node = markers[j]
		markers[j] = markers[i]; markers[i] = other
	var index := _rng.randi_range(0, spider_scenes.size() - 1)
	for marker: Marker2D in markers:
		var room := _room_at(marker.global_position)
		if room == null: continue
		if _try_spawn(spider_scenes[index], marker.global_position, &"", Rect2(), 128.0, false):
			_remaining = _rng.randf_range(minimum_interval, maximum_interval)
			return
	_remaining = 3.0

func _try_spawn(scene: PackedScene, point: Vector2, id: StringName, bounds: Rect2, patrol: float, restored: bool) -> bool:
	if scene == null or _hero.global_position.distance_to(point) < minimum_player_distance: return false
	if bounds.has_area() and not bounds.has_point(point): return false
	var actor := scene.instantiate() as OchreArachnid
	if actor == null: return false
	var room := _room_at(point)
	if room == null or not _space_free(actor, point):
		actor.free()
		return false
	actor.position = _enemies.to_local(point)
	actor.movement_bounds = bounds if bounds.has_area() else _bounds_for(room, actor.body_size.x * 0.5 + 24)
	if not actor.movement_bounds.has_point(point):
		actor.free()
		return false
	actor.patrol_distance = patrol
	actor.cleanup_y = 2304
	actor.set_meta(&"church_spawn_id", id)
	actor.set_meta(&"church_extra", not restored)
	_enemies.add_child(actor)
	actor.begin_emergence()
	actor.set_room_light_state(room, room.lit)
	spider_spawned.emit(actor, restored)
	return true

func _bounds_for(room: ChurchRoom, inset: float) -> Rect2:
	var left := room.global_position.x + inset
	var right := room.global_position.x + room.room_size.x - inset
	# Door lintels split the two stair landings from the rooms.
	if room.name == &"Sacristy": left = maxf(left, 8256 + inset)
	if room.name == &"Mechanism": right = minf(right, 11216 - inset)
	var floor_y := room.global_position.y + room.room_size.y - 64
	return Rect2(left, floor_y - 400, right - left, 424)

func _space_free(actor: OchreArachnid, point: Vector2) -> bool:
	var occupied := Rect2(point - Vector2(actor.footprint.x * 0.5, actor.footprint.y), actor.footprint).grow(24)
	for existing: Node in _enemies.get_children():
		if existing.has_method("occupied_rect") and occupied.intersects(existing.occupied_rect()): return false
	var space := _house.get_world_2d().direct_space_state
	var shape := RectangleShape2D.new()
	shape.size = actor.body_size + Vector2(16, -4)
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0, point - Vector2(0, actor.body_size.y * 0.5 + 2))
	query.collision_mask = 1 | 2 | 8
	if not space.intersect_shape(query, 1).is_empty(): return false
	for x: float in [-actor.body_size.x * 0.5, 0.0, actor.body_size.x * 0.5]:
		var floor_query := PhysicsRayQueryParameters2D.create(point + Vector2(x, -8), point + Vector2(x, 12), 1)
		var ground := space.intersect_ray(floor_query)
		if ground.is_empty() or ground.normal.y > -0.8: return false
	return true

func _finish_refresh_if_ready() -> void:
	if not _refresh_requested or not _restore_pending.is_empty(): return
	_refresh_requested = false
	_house.progress["crystal_population_restored"] = true
	population_restored.emit()
