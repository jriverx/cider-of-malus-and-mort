extends Node2D

@export var recovery_bounds := Rect2(-256, -800, 4352, 2200)
@export var blemio_scene: PackedScene = preload("res://scenes/enemies/blemio_basic.tscn")
@export var spawn_clearance: Shape2D
@export var thrower_scene: PackedScene = preload("res://scenes/enemies/blemio_thrower.tscn")
@export var thrower_spawn_clearance: Shape2D
@export var thrower_clearance_offset := Vector2(24, -70)
@export var spitter_scene: PackedScene = preload("res://scenes/enemies/blemio_spitter.tscn")
@export var spitter_spawn_clearance: Shape2D
@export var warrior_scene: PackedScene = preload("res://scenes/enemies/blemio_warrior.tscn")
@export var warrior_spawn_clearance: Shape2D
@export var warrior_clearance_offset := Vector2(0, -154)
@export_range(96, 800, 1) var minimum_spawn_distance: float = 192.0
@onready var elizabeth: Elizabeth = $Elizabeth
@onready var camera: Camera2D = $Elizabeth/Camera2D
@onready var spawn: Marker2D = $Spawn
@onready var hearts: HeartHUD = $Interface/Status/HeartHUD
@onready var healing_count: Label = $Interface/Status/Healing/Count
@onready var enemies: Node2D = $Enemies
@onready var pickups: Node2D = $Pickups
@onready var projectiles: Node2D = $Projectiles
@onready var spawn_points: Node2D = $SpawnPoints
var _instances: Dictionary = {}
var _used_markers: Array[NodePath] = []
var _marker_kinds: Dictionary = {}
var _spawn_pending: bool = false
var _restarting: bool = false

func _ready() -> void:
	elizabeth.hearts_changed.connect(hearts.set_hearts)
	elizabeth.healing_charges_changed.connect(_update_healing_charges)
	elizabeth.died.connect(_on_player_died)
	hearts.set_hearts(elizabeth.current_hearts, elizabeth.maximum_hearts)
	_update_healing_charges(elizabeth.current_healing_charges, elizabeth.maximum_healing_charges)

func _update_healing_charges(current: int, _maximum: int) -> void:
	healing_count.text = "× %d" % current

func _physics_process(_delta: float) -> void:
	if _restarting or elizabeth.dead: return
	if not recovery_bounds.has_point(elizabeth.global_position):
		elizabeth.respawn_at(spawn.global_position, elizabeth.current_hearts, elizabeth.current_healing_charges)
		camera.reset_smoothing()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	if event.ctrl_pressed or event.alt_pressed or event.meta_pressed: return
	var codes: Array[int] = [event.keycode, event.physical_keycode]
	var kind: StringName
	if KEY_1 in codes or KEY_KP_1 in codes: kind = &"basic"
	elif KEY_2 in codes or KEY_KP_2 in codes: kind = &"thrower"
	elif KEY_3 in codes or KEY_KP_3 in codes: kind = &"spitter"
	elif KEY_4 in codes or KEY_KP_4 in codes: kind = &"warrior"
	else: return
	get_viewport().set_input_as_handled()
	if _spawn_pending or _restarting or get_tree().paused or elizabeth.dead or not elizabeth.controls_enabled: return
	_spawn_pending = true
	_spawn_requested.call_deferred(kind)

func _spawn_requested(kind: StringName = &"basic") -> void:
	_spawn_pending = false
	if _restarting or get_tree().paused or elizabeth.dead or not elizabeth.controls_enabled: return
	var size: Vector2 = get_viewport_rect().size / camera.zoom
	var visible_area := Rect2(camera.get_screen_center_position()-size/2, size)
	var candidates: Array[Marker2D] = []
	for marker: Marker2D in spawn_points.get_children():
		var relative: NodePath = get_path_to(marker)
		var previous: WeakRef = _instances.get(relative) as WeakRef
		if previous != null and is_instance_valid(previous.get_ref()): continue
		if absf(marker.global_position.x-elizabeth.global_position.x) < minimum_spawn_distance: continue
		if not visible_area.encloses(_spawn_rect(marker.global_position, kind)): continue
		if _space_free(marker.global_position, kind): candidates.append(marker)
	candidates.sort_custom(func(a: Marker2D, b: Marker2D):
		var a_front: bool = (a.global_position.x-elizabeth.global_position.x)*elizabeth.facing > 0
		var b_front: bool = (b.global_position.x-elizabeth.global_position.x)*elizabeth.facing > 0
		if a_front != b_front: return a_front
		return absf(a.global_position.x-elizabeth.global_position.x) < absf(b.global_position.x-elizabeth.global_position.x))
	if not candidates.is_empty(): _instantiate_blemio(candidates[0], kind)

func _spawn_rect(point: Vector2, kind: StringName = &"basic") -> Rect2:
	if kind == &"warrior" and warrior_spawn_clearance != null:
		var bounds: Rect2 = warrior_spawn_clearance.get_rect()
		return Rect2(point + warrior_clearance_offset + bounds.position, bounds.size)
	if kind == &"spitter" and spitter_spawn_clearance != null:
		var bounds: Rect2 = spitter_spawn_clearance.get_rect()
		return Rect2(point + Vector2(0, -88) + bounds.position, bounds.size)
	if kind == &"thrower":
		var direction: float = 1 if elizabeth.global_position.x > point.x else -1
		var center := Vector2(-direction * thrower_clearance_offset.x, thrower_clearance_offset.y)
		var shape := thrower_spawn_clearance as RectangleShape2D
		if shape != null: return Rect2(point + center - shape.size / 2, shape.size)
	return Rect2(point+Vector2(-33,-172), Vector2(66,172))

func _space_free(point: Vector2, kind: StringName = &"basic") -> bool:
	var shape: Shape2D = thrower_spawn_clearance if kind == &"thrower" else spawn_clearance
	if kind == &"spitter": shape = spitter_spawn_clearance
	if kind == &"warrior": shape = warrior_spawn_clearance
	if shape == null: return false
	var rectangle: Rect2 = _spawn_rect(point, kind)
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0, rectangle.get_center() if kind in [&"thrower", &"warrior"] else point+Vector2(0,-88))
	query.collision_mask = 1 | 2 | 8
	var excluded: Array[RID] = []
	for projectile: Node in projectiles.get_children():
		if projectile is CollisionObject2D: excluded.append(projectile.get_rid())
	query.exclude = excluded
	if not get_world_2d().direct_space_state.intersect_shape(query, 16).is_empty(): return false
	for enemy: Node2D in enemies.get_children():
		if enemy.has_method("occupied_rect") and enemy.occupied_rect().intersects(rectangle): return false
	return true

func _instantiate_blemio(marker: Marker2D, kind: StringName = &"basic") -> void:
	var scene: PackedScene = thrower_scene if kind == &"thrower" else blemio_scene
	if kind == &"spitter": scene = spitter_scene
	if kind == &"warrior": scene = warrior_scene
	if scene == null: return
	var created: Node = scene.instantiate()
	if not created is Node2D or not created.has_method("receive_hit"):
		created.free()
		return
	var instance := created as Node2D
	instance.position = enemies.to_local(marker.global_position)
	instance.initial_direction = 1 if elizabeth.global_position.x > marker.global_position.x else -1
	instance.cleanup_y = recovery_bounds.end.y+128
	if instance is BlemioThrower or instance is BlemioSpitter: instance.projectile_bounds = recovery_bounds
	enemies.add_child(instance)
	var relative: NodePath = get_path_to(marker)
	_instances[relative] = weakref(instance)
	_marker_kinds[relative] = kind
	if relative not in _used_markers: _used_markers.append(relative)

func _on_player_died() -> void:
	if _restarting: return
	_restarting = true
	_spawn_pending = false
	for projectile: Node in projectiles.get_children():
		if projectile.has_method("cancel"): projectile.cancel()
	enemies.process_mode = Node.PROCESS_MODE_DISABLED
	pickups.process_mode = Node.PROCESS_MODE_DISABLED
	projectiles.process_mode = Node.PROCESS_MODE_DISABLED
	await elizabeth.art.animation_finished
	_restore_encounter.call_deferred()

func _restore_encounter() -> void:
	for container: Node2D in [enemies, projectiles, pickups]:
		for item: Node in container.get_children():
			container.remove_child(item)
			item.queue_free()
	_instances.clear()
	elizabeth.respawn_at(spawn.global_position, elizabeth.maximum_hearts, mini(elizabeth.initial_healing_charges, elizabeth.maximum_healing_charges))
	elizabeth.controls_enabled = true
	for path: NodePath in _used_markers.duplicate():
		var marker := get_node_or_null(path) as Marker2D
		if marker != null: _instantiate_blemio(marker, _marker_kinds.get(path, &"basic"))
	enemies.process_mode = Node.PROCESS_MODE_INHERIT
	pickups.process_mode = Node.PROCESS_MODE_INHERIT
	projectiles.process_mode = Node.PROCESS_MODE_INHERIT
	camera.reset_smoothing()
	camera.force_update_scroll()
	_restarting = false
