class_name ChurchSpiderTrial
extends Node2D

signal enemy_defeated(total: int)
signal completed
@export var wave_scenes: Array[PackedScene] = []
@export var wave_count: int = 3
@export var encounter_bounds := Rect2(128, 0, 1664, 1568)
@export var minimum_spawn_distance: float = 192.0
@export var release_interval: float = 0.9
const TRIAL_MOVEMENT = preload("res://src/world/church_trial_spider.gd")
var active: bool = false
var defeated: int = 0
var _hero: Elizabeth
var _wave: int = 0
var _ticket: int = 0
var _retry: float = 0
var _records: Array[Dictionary] = []

func start(hero: Elizabeth) -> void:
	if active: return
	_hero = hero
	active = true
	defeated = 0
	_wave = 0
	_next_wave()
	$BattleMusic.play()

func _next_wave() -> void:
	_wave += 1
	_records.clear()
	for scene: PackedScene in wave_scenes:
		_records.append({"scene":scene, "reference":null, "defeated":false, "pending":false})

func _physics_process(delta: float) -> void:
	if not active: return
	if not is_instance_valid(_hero) or _hero.dead:
		stop()
		return
	var all_dead: bool = true
	for record: Dictionary in _records:
		if record.defeated: continue
		all_dead = false
		var enemy: OchreArachnid = record.reference.get_ref() if record.reference != null else null
		if is_instance_valid(enemy):
			if not Rect2(to_global(encounter_bounds.position), encounter_bounds.size).grow(48).has_point(enemy.global_position):
				enemy.global_position = record.spawn
				enemy.velocity = Vector2.ZERO
				enemy._home = record.spawn
				enemy.set("dropping", true)
				enemy.set("drop_direction", record.get("direction", 1))
	if all_dead:
		if _wave >= wave_count:
			active = false
			$BattleMusic.stop()
			completed.emit()
			return
		_next_wave()
	_retry -= delta
	if _retry <= 0:
		_retry = 0.2
		_fill.call_deferred(_ticket)

func _fill(ticket: int) -> void:
	if ticket != _ticket or not active or _hero.dead: return
	for record: Dictionary in _records:
		if $Enemies.get_child_count() >= 4: return
		if record.defeated or record.pending: continue
		if record.reference != null and is_instance_valid(record.reference.get_ref()): continue
		for marker: Marker2D in $SpawnPoints.get_children():
			if marker.global_position.distance_to(_hero.global_position) < minimum_spawn_distance: continue
			var shape := RectangleShape2D.new()
			shape.size = Vector2(224, 124)
			var query := PhysicsShapeQueryParameters2D.new()
			query.shape = shape
			query.transform = Transform2D(0, marker.global_position + Vector2(0,-63))
			query.collision_mask = 1 | 2 | 8
			if not get_world_2d().direct_space_state.intersect_shape(query).is_empty(): continue
			record.pending = true
			record.spawn = marker.global_position
			var enemy: OchreArachnid = record.scene.instantiate() as OchreArachnid
			var tuning: Dictionary = {}
			for property: Dictionary in enemy.get_property_list():
				if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and property.usage & PROPERTY_USAGE_STORAGE:
					tuning[property.name] = enemy.get(property.name)
			enemy.set_script(TRIAL_MOVEMENT)
			for key: String in tuning: enemy.set(key, tuning[key])
			enemy.position = $Enemies.to_local(marker.global_position)
			enemy.movement_bounds = Rect2(to_global(encounter_bounds.position), encounter_bounds.size)
			enemy.cleanup_y = encounter_bounds.end.y + global_position.y + 512
			enemy.lose_distance = encounter_bounds.size.x
			enemy.set("drop_direction", marker.get_meta("drop_direction", 1))
			record.direction = marker.get_meta("drop_direction", 1)
			$Enemies.add_child(enemy)
			enemy._player = _hero
			record.reference = weakref(enemy)
			record.pending = false
			enemy.died.connect(_on_defeated.bind(record), CONNECT_ONE_SHOT)
			_retry = release_interval
			return

func _on_defeated(record: Dictionary) -> void:
	if not active or record.defeated: return
	record.defeated = true
	defeated += 1
	enemy_defeated.emit(defeated)

func stop() -> void:
	active = false
	_ticket += 1
	$BattleMusic.stop()
	for enemy: OchreArachnid in $Enemies.get_children(): enemy.suspend_attacks()
