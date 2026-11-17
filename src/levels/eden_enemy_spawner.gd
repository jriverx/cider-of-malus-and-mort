extends Node2D

## Prototype input is deliberately scoped to El Jardín del Edén.
@export var enemy_scenes: Array[PackedScene] = []
@export var spawn_shapes: Array[Shape2D] = []
@export var spawn_offsets: Array[Vector2] = []
@export var minimum_player_distance: float = 192.0
@export_node_path("Elizabeth") var player_path: NodePath = NodePath("../Elizabeth")
@export_node_path("Camera2D") var camera_path: NodePath = NodePath("../Camera2D")
@export_node_path("Node2D") var container_path: NodePath = NodePath("../Enemies")
var _assigned: Dictionary = {}
@onready var _player: Elizabeth = get_node(player_path) as Elizabeth
@onready var _camera: Camera2D = get_node(camera_path) as Camera2D
@onready var _container: Node2D = get_node(container_path) as Node2D

func _unhandled_key_input(event: InputEvent) -> void:
	if get_tree().paused or _player.dead or not (event is InputEventKey): return
	var key := event as InputEventKey
	if not key.pressed or key.echo: return
	var code: int = key.physical_keycode if key.physical_keycode != 0 else key.keycode
	var type: int = -1
	match code:
		KEY_1, KEY_KP_1: type = 0
		KEY_2, KEY_KP_2: type = 1
		KEY_3, KEY_KP_3: type = 2
		KEY_4, KEY_KP_4: type = 3
	if type < 0: return
	get_viewport().set_input_as_handled()
	spawn(type)

func spawn(type: int) -> Node2D:
	if get_tree().paused or _player.dead or type < 0 or type >= enemy_scenes.size() or enemy_scenes[type] == null: return null
	var candidates: Array[Marker2D] = []
	var viewport_size := get_viewport_rect().size / _camera.zoom
	var visible_rect := Rect2(_camera.get_screen_center_position() - viewport_size * 0.5, viewport_size).grow(-32.0)
	for node: Node in get_children():
		var marker := node as Marker2D
		if marker == null: continue
		if _assigned.has(marker) and is_instance_valid(_assigned[marker].get_ref()): continue
		if not visible_rect.has_point(marker.global_position - Vector2(0, 80)): continue
		if absf(marker.global_position.x - _player.global_position.x) < minimum_player_distance: continue
		if _free(marker.global_position, type): candidates.append(marker)
	if candidates.is_empty(): return null
	candidates.sort_custom(func(a: Marker2D, b: Marker2D) -> bool: return _score(a) < _score(b))
	var chosen := candidates[0]
	var instance := enemy_scenes[type].instantiate() as Node2D
	_container.add_child(instance)
	instance.global_position = chosen.global_position
	# Rebase patrol/flight only after the editable assembly has its world transform.
	for enemy: Node in [instance] + instance.find_children("*", "CharacterBody2D", true, false):
		if enemy is EdenEnemy:
			enemy.initialize_spawn()
			enemy.call("_set_facing", int(signf(_player.global_position.x - enemy.global_position.x)))
			if enemy != instance:
				# The temporary test ledge belongs to this flower, including its corpse.
				enemy.tree_exited.connect(instance.queue_free, CONNECT_DEFERRED)
	_assigned[chosen] = weakref(instance)
	return instance

func _score(marker: Marker2D) -> float:
	var difference: float = marker.global_position.x - _player.global_position.x
	return absf(difference) + (0.0 if difference * float(_player.facing) > 0.0 else 10000.0)

func _free(point: Vector2, type: int) -> bool:
	if type >= spawn_shapes.size() or spawn_shapes[type] == null: return false
	var offset := spawn_offsets[type] if type < spawn_offsets.size() else Vector2.ZERO
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = spawn_shapes[type]
	query.transform = Transform2D(0.0, point + offset)
	query.collision_mask = 11
	query.collide_with_areas = true
	if not get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty(): return false
	var shape := spawn_shapes[type] as RectangleShape2D
	var rectangle := Rect2(point + offset - shape.size * 0.5, shape.size).grow(4.0)
	for enemy: Node in get_tree().get_nodes_in_group("enemies"):
		if enemy.has_method("occupied_rect") and rectangle.intersects(enemy.call("occupied_rect")): return false
	return true
