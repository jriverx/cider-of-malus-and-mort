class_name StatueShockwave
extends Area2D

@export_range(1, 1500, 1) var speed: float = 320.0
@export_range(1, 3000, 1) var maximum_distance: float = 200.0
@export_range(0, 1, 0.01) var fade_time: float = 0.08

@onready var art: AnimatedSprite2D = $Art
@onready var collision: CollisionShape2D = $Collision
@onready var ground_probe: RayCast2D = $GroundProbe
@onready var wall_probe: RayCast2D = $WallProbe

var active: bool = false
var travelled: float = 0.0
var direction: int = 1
var _source: Node2D
var _hit_players: Dictionary = {}


func _ready() -> void:
	# Screams retain precedence; direct body contact runs afterwards.
	process_physics_priority = 5


func launch(source: Node2D, heading: int, hit_players: Dictionary) -> void:
	_source = source
	direction = -1 if heading < 0 else 1
	_hit_players = hit_players
	active = true
	art.flip_h = direction < 0
	art.play(&"waves")


func _physics_process(delta: float) -> void:
	if not active: return
	if not is_instance_valid(_source) or _source.get("dead") == true or _source.is_queued_for_deletion():
		_finish()
		return
	var distance: float = minf(speed * delta, maximum_distance - travelled)
	var half_width: float = collision.shape.get_rect().size.x * 0.5
	wall_probe.target_position = Vector2(direction * (half_width + distance + 1), 0)
	wall_probe.force_raycast_update()
	ground_probe.position.x = direction * (half_width + distance)
	ground_probe.force_raycast_update()
	if wall_probe.is_colliding() or not ground_probe.is_colliding() or ground_probe.get_collision_normal().y > -0.5:
		_finish()
		return
	var ground_y: float = ground_probe.get_collision_point().y
	if absf(ground_y - global_position.y) > 6.0:
		_finish()
		return
	global_position += Vector2(direction * distance, ground_y - global_position.y)
	travelled += distance
	_apply_hits()
	if travelled >= maximum_distance: _finish()


func _apply_hits() -> void:
	if not active or not is_instance_valid(_source) or _source.get("dead") == true: return
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = collision.shape
	query.transform = collision.global_transform
	query.collision_mask = collision_mask
	for result: Dictionary in get_world_2d().direct_space_state.intersect_shape(query, 16):
		var player: Node2D = result.collider
		if player is Elizabeth and not EncounterLimit.is_protected(player) and not _hit_players.has(player.get_instance_id()):
			if player.receive_hit(global_position): _hit_players[player.get_instance_id()] = true


func _finish() -> void:
	active = false
	set_physics_process(false)
	var fade: Tween = create_tween()
	fade.tween_property(self, "modulate:a", 0.0, fade_time)
	fade.tween_callback(queue_free)
