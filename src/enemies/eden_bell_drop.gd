extends Node2D

@export var fall_gravity: float = 1000.0
@export var cleanup_y: float = 1600.0
@export var drop_radius: float = 5.0
@export var puddle_size := Vector2(56, 10)
var source: Node2D
var dead: bool = false
var _velocity := Vector2(0, 35)
var _puddle: bool = false
var _remaining: float = 3.0
var _splash_left: float = 0.0
var _drop_shape := CircleShape2D.new()
var _puddle_shape := RectangleShape2D.new()
@onready var art: AnimatedSprite2D = $Art

func _ready() -> void:
	_drop_shape.radius = drop_radius
	_puddle_shape.size = puddle_size
	art.play(&"drop")

func _physics_process(delta: float) -> void:
	if dead: return
	var player := get_tree().get_first_node_in_group("player") as Elizabeth
	if not is_instance_valid(source) or source.get("dead") == true or source.get("_suspended") == true or (is_instance_valid(player) and player.dead):
		cancel()
		return
	_remaining -= delta
	if _remaining <= 0.0 or global_position.y > cleanup_y:
		cancel()
		return
	if _puddle:
		_splash_left = maxf(0.0, _splash_left - delta)
		if _splash_left <= 0.0 and art.animation != &"puddle": art.play(&"puddle")
		var query := PhysicsShapeQueryParameters2D.new()
		query.shape = _puddle_shape
		query.transform = Transform2D(0.0, global_position + Vector2(0, -4))
		query.collision_mask = 2
		for hit: Dictionary in get_world_2d().direct_space_state.intersect_shape(query, 4):
			var touched := hit.collider as Elizabeth
			if touched != null: touched.receive_hit(global_position)
		return
	_velocity.y += fall_gravity * delta
	var motion := _velocity * delta
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _drop_shape
	query.transform = Transform2D(0.0, global_position)
	query.motion = motion
	query.collision_mask = 3
	var fraction := get_world_2d().direct_space_state.cast_motion(query)
	if fraction[0] >= 1.0:
		global_position += motion
		return
	global_position += motion * minf(1.0, fraction[1] + 0.002)
	query.transform.origin = global_position
	query.motion = Vector2.ZERO
	query.margin = 1.0
	for hit: Dictionary in get_world_2d().direct_space_state.intersect_shape(query, 8):
		var touched := hit.collider as Elizabeth
		if touched != null:
			touched.receive_hit(global_position)
			cancel()
			return
	var ray := PhysicsRayQueryParameters2D.create(global_position - Vector2(0, 12), global_position + Vector2(0, 16), 1)
	var floor_hit := get_world_2d().direct_space_state.intersect_ray(ray)
	if not floor_hit.is_empty() and floor_hit.normal.y < -0.5:
		source.call("settle_drop", floor_hit.position)
	cancel()

func become_puddle(duration: float) -> void:
	_puddle = true
	_remaining = duration
	_splash_left = 0.1875
	art.play(&"splash")

func refresh(duration: float) -> void:
	_remaining = duration
	_splash_left = 0.1875
	art.play(&"splash")

func cancel() -> void:
	if dead: return
	dead = true
	hide()
	queue_free()
