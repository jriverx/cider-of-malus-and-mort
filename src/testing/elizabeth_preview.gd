extends Node2D
## Controles de diagnóstico exclusivos de esta pantalla técnica.

@export var enemy_scene: PackedScene
@export var mandrake_scene: PackedScene
@export var aggressive_mandrake_scene: PackedScene
@export var pillbug_scene: PackedScene
@export var statue_scene: PackedScene

@onready var elizabeth: Elizabeth = $Elizabeth
@onready var status: Label = $Interface/Status
@onready var hearts: HeartHUD = $Interface/HeartHUD
@onready var enemies: Node2D = $Enemies
@onready var spawn_points: Node2D = $EnemySpawnPoints
@onready var camera: Camera2D = $Elizabeth/Camera2D
@onready var arena: RabbitKingArena = $RabbitKingArena
@onready var title: Label = $Interface/Title
@onready var controls: Label = $Interface/Controls
@onready var healing_status: HBoxContainer = $Interface/HealingStatus
@onready var healing_count: Label = $Interface/HealingStatus/Count

var _spawn_notice: String = ""


func _ready() -> void:
	elizabeth.hearts_changed.connect(hearts.set_hearts)
	hearts.set_hearts(elizabeth.current_hearts, elizabeth.maximum_hearts)
	elizabeth.healing_charges_changed.connect(_update_healing_status)
	_update_healing_status(elizabeth.current_healing_charges, elizabeth.maximum_healing_charges)
	arena.encounter_started.connect(_compact_interface)
	arena.encounter_finished.connect(_restore_interface)

func _process(_delta: float) -> void:
	healing_status.position.y = hearts.position.y
	if Input.is_action_just_pressed("preview_reset") or elizabeth.position.y > 1100:
		get_tree().reload_current_scene()
		return
	if Input.is_action_just_pressed("preview_damage"):
		elizabeth.receive_hit()
	if Input.is_action_just_pressed("preview_start_king"):
		if arena.start(elizabeth, enemies): _spawn_notice = ""
	if Input.is_action_just_pressed("preview_spawn_enemy"):
		spawn_enemy()
	if Input.is_action_just_pressed("preview_spawn_mandrake"):
		if mandrake_scene == null:
			_spawn_notice = "    ·    Asigna la mandrágora en el Inspector"
		else:
			spawn_enemy(mandrake_scene)
	if Input.is_action_just_pressed("preview_spawn_aggressive_mandrake"):
		if aggressive_mandrake_scene == null:
			_spawn_notice = "    ·    Asigna la mandrágora amenazante en el Inspector"
		else:
			spawn_enemy(aggressive_mandrake_scene)
	if Input.is_action_just_pressed("preview_spawn_pillbug"):
		if pillbug_scene == null:
			_spawn_notice = "    ·    Asigna el insecto en el Inspector"
		else:
			spawn_enemy(pillbug_scene)
	if Input.is_action_just_pressed("preview_spawn_statue"):
		if statue_scene == null:
			_spawn_notice = "    ·    Asigna la estatua en el Inspector"
		else:
			spawn_enemy(statue_scene)
	var rabbits: int = 0
	var mandrakes: int = 0
	var pillbugs: int = 0
	var statues: int = 0
	for enemy: Node in enemies.get_children():
		rabbits += int(enemy is RabbitEnemy)
		mandrakes += int(enemy is MandrakeEnemy or enemy is AggressiveMandrakeEnemy)
		pillbugs += int(enemy is PillbugEnemy)
		statues += int(enemy is RabbitStatueEnemy)
	if arena.active:
		status.text = "Rey Conejo · Fase %d · Insectos: %d · R reiniciar" % [arena.boss.phase, arena.insects.get_child_count()]
		if elizabeth.dead: status.text = "Elizabeth ha caído · R reiniciar"
		elif arena.boss.dead: status.text = "La corrupción se desvanece…"
		return
	status.text = "Estado: %s%s    ·    Dash aéreo: %d / %d    ·    Conejos: %d · Mandrágoras: %d · Insectos: %d · Estatuas: %d%s" % [elizabeth.art.animation, " (aturdida)" if elizabeth.is_stunned() else "", elizabeth.air_dashes_used, elizabeth.maximum_air_dashes, rabbits, mandrakes, pillbugs, statues, _spawn_notice]


func spawn_enemy(scene: PackedScene = null) -> Node2D:
	if arena.active:
		return null
	var chosen: PackedScene = scene if scene != null else enemy_scene
	if chosen == null:
		_spawn_notice = "    ·    Asigna una escena de enemigo en el Inspector"
		return null
	var created: Node = chosen.instantiate()
	if not created is Node2D:
		created.free()
		_spawn_notice = "    ·    El enemigo debe ser una escena 2D"
		return null
	var instance: Node2D = created as Node2D
	var custom: ShapeCast2D = instance.get_node_or_null("SpawnClearance") as ShapeCast2D
	for point: Marker2D in spawn_points.get_children():
		var clearance: ShapeCast2D = point.get_node_or_null("Clearance") as ShapeCast2D
		var transform: Transform2D
		if custom != null:
			clearance = custom
			var scene_transform: Transform2D = instance.transform
			scene_transform.origin = Vector2.ZERO
			transform = point.global_transform * scene_transform * custom.transform
		elif clearance != null:
			transform = clearance.global_transform
		if clearance == null or clearance.shape == null:
			continue
		if not _spawn_point_visible(clearance, transform):
			continue
		var query := PhysicsShapeQueryParameters2D.new()
		query.shape = clearance.shape
		query.transform = transform
		query.collision_mask = clearance.collision_mask
		query.collide_with_areas = true
		if not get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty():
			continue
		var occupied: bool = false
		var spawn_rect: Rect2 = transform * clearance.shape.get_rect().grow(2)
		for enemy: Node2D in enemies.get_children():
			if _enemy_overlaps(enemy, spawn_rect):
				occupied = true
				break
		if occupied:
			continue
		instance.position = enemies.to_local(point.global_position)
		enemies.add_child(instance)
		_spawn_notice = ""
		return instance
	instance.free()
	_spawn_notice = "    ·    Sin espacio libre en esta zona"
	return null


func _spawn_point_visible(clearance: ShapeCast2D, transform: Transform2D) -> bool:
	var current_camera: Camera2D = get_viewport().get_camera_2d()
	if current_camera == null: return false
	var half_width: float = get_viewport_rect().size.x / (2.0 * current_camera.zoom.x)
	var center_x: float = current_camera.get_screen_center_position().x
	var bounds: Rect2 = transform * clearance.shape.get_rect()
	return bounds.position.x >= center_x - half_width and bounds.end.x <= center_x + half_width


func _enemy_overlaps(enemy: Node2D, rect: Rect2) -> bool:
	# Keep a dying enemy's full body reserved even after its target layer is disabled.
	if rect.has_point(enemy.global_position):
		return true
	for node_name in ["Body", "BallBody", "BuriedBody", "ExposedBody"]:
		var body: CollisionShape2D = enemy.get_node_or_null(NodePath(node_name)) as CollisionShape2D
		if body != null and body.shape != null:
			var bounds: Rect2 = body.global_transform * body.shape.get_rect()
			if rect.intersects(bounds):
				return true
	return false


func _compact_interface() -> void:
	title.text = "Rey Conejo"
	controls.text = "A/D · Espacio · Shift · J    |    F curar · R reiniciar"
	controls.add_theme_font_size_override("font_size", 15)
	hearts.position.y = 92


func _restore_interface() -> void:
	title.text = "Rey Conejo liberado"
	controls.text = "E conversar cerca del rey · R reiniciar · N/M/B/I/T añadir enemigos"
	controls.add_theme_font_size_override("font_size", 17)
	hearts.position.y = 128


func _update_healing_status(current: int, _maximum: int) -> void:
	healing_count.text = "× %d" % current
