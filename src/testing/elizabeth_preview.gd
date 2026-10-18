extends Node2D
## Controles de diagnóstico exclusivos de esta pantalla técnica.

@export var enemy_scene: PackedScene

@onready var elizabeth: Elizabeth = $Elizabeth
@onready var status: Label = $Interface/Status
@onready var hearts: HeartHUD = $Interface/HeartHUD
@onready var enemies: Node2D = $Enemies
@onready var spawn_points: Node2D = $EnemySpawnPoints

var _spawn_notice: String = ""


func _ready() -> void:
	elizabeth.hearts_changed.connect(hearts.set_hearts)
	hearts.set_hearts(elizabeth.current_hearts, elizabeth.maximum_hearts)

func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("preview_reset") or elizabeth.position.y > 1100:
		get_tree().reload_current_scene()
		return
	if Input.is_action_just_pressed("preview_damage"):
		elizabeth.receive_hit()
	if Input.is_action_just_pressed("preview_spawn_enemy"):
		spawn_enemy()
	status.text = "Estado: %s    ·    Dash aéreo: %d / %d    ·    Conejos: %d%s" % [elizabeth.art.animation, elizabeth.air_dashes_used, elizabeth.maximum_air_dashes, enemies.get_child_count(), _spawn_notice]


func spawn_enemy() -> Node2D:
	if enemy_scene == null:
		_spawn_notice = "    ·    Asigna una escena de enemigo en el Inspector"
		return null
	for point: Marker2D in spawn_points.get_children():
		var clearance: ShapeCast2D = point.get_node("Clearance")
		clearance.force_shapecast_update()
		if clearance.is_colliding():
			continue
		var occupied: bool = false
		for enemy: Node2D in enemies.get_children():
			var local_foot: Vector2 = clearance.to_local(enemy.global_position)
			if clearance.shape.get_rect().grow(2).has_point(local_foot):
				occupied = true
				break
		if occupied:
			continue
		var created: Node = enemy_scene.instantiate()
		if not created is Node2D:
			created.free()
			_spawn_notice = "    ·    El enemigo debe ser una escena 2D"
			return null
		var instance: Node2D = created as Node2D
		enemies.add_child(instance)
		instance.global_position = point.global_position
		_spawn_notice = ""
		return instance
	_spawn_notice = "    ·    Sin espacio para otro conejo"
	return null
