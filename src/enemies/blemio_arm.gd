class_name BlemioArm
extends CharacterBody2D

@export_range(1, 3000, 1) var gravity: float = 1000.0
@export_range(0.1, 3, 0.05) var flight_time: float = 0.85
@export_range(0.1, 10, 0.1) var lifetime: float = 3.0
@export_range(1, 4, 1) var hit_damage: int = 1
@export var level_bounds := Rect2(-4096, -4096, 32768, 32768)

@onready var art: Sprite2D = $Art
@onready var dust: AnimatedSprite2D = $Dust

var dead: bool = false
var _elapsed: float = 0.0
var _source: WeakRef
var _target: WeakRef
var _start: Vector2

func configure(source: Node2D, target: Elizabeth, start: Vector2, aim: Vector2) -> void:
	_source = weakref(source)
	_target = weakref(target)
	_start = start
	var time: float = maxf(flight_time, 0.01)
	velocity = (aim - start) / time - Vector2(0, gravity * time * 0.5)

func spawn_in(container: Node2D) -> void:
	if dead or not is_instance_valid(container) or not _owners_alive():
		queue_free()
		return
	container.add_child(self)
	global_position = _start
	rotation = velocity.angle()

func _ready() -> void:
	process_physics_priority = 5
	dust.animation_finished.connect(queue_free)

func _owners_alive() -> bool:
	var owner_node: Node2D = _source.get_ref() if _source != null else null
	var target: Elizabeth = _target.get_ref() if _target != null else null
	return is_instance_valid(owner_node) and not owner_node.get("dead") and is_instance_valid(target) and not target.dead and not EncounterLimit.is_protected(target)

func _physics_process(delta: float) -> void:
	if dead: return
	if not _owners_alive() or EncounterLimit.is_point_protected(self,global_position):
		cancel()
		return
	_elapsed += delta
	if _elapsed >= lifetime or not level_bounds.has_point(global_position):
		cancel()
		return
	var movement: Vector2 = velocity * delta + Vector2(0, gravity * delta * delta * 0.5)
	if EncounterLimit.is_path_protected(self,global_position,global_position+movement):
		cancel()
		return
	velocity.y += gravity * delta
	rotation = velocity.angle()
	# A swept body movement also catches thin walls at low physics rates.
	var collision: KinematicCollision2D = move_and_collide(movement)
	if collision != null:
		var other: Object = collision.get_collider()
		if other is Elizabeth: other.receive_hit(global_position, hit_damage)
		_finish(true)

func receive_hit(_hit_origin: Vector2 = Vector2.INF, _damage: int = 1) -> bool:
	if dead: return false
	_finish(true)
	return true

func cancel() -> void:
	_finish(false)

func _finish(impact: bool) -> void:
	if dead: return
	dead = true
	collision_layer = 0
	collision_mask = 0
	velocity = Vector2.ZERO
	if not is_inside_tree(): return # A queued spawn checks this flag before entering.
	art.hide()
	if impact:
		rotation = 0
		dust.show()
		dust.play(&"dust")
	else: queue_free()
