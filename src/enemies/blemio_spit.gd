class_name BlemioSpit
extends CharacterBody2D

@export_range(1, 2000, 1) var speed: float = 420.0
@export_range(1, 2000, 1) var maximum_distance: float = 520.0
@export_range(0.1, 5, 0.05) var lifetime: float = 1.5
@export_range(1, 3, 1) var heart_damage: int = 2
@export_range(0, 5, 0.05) var paralysis_duration: float = 1.0
@export var level_bounds := Rect2(-4096, -4096, 32768, 32768)

@onready var art: Sprite2D = $Art
@onready var impact: AnimatedSprite2D = $Impact

var dead: bool = false
var _elapsed: float = 0.0
var _travelled: float = 0.0
var _source: WeakRef
var _target: WeakRef
var _start: Vector2
var _hit_players: Dictionary = {}

func configure(source: Node2D, target: Elizabeth, start: Vector2, direction: Vector2, hit_players: Dictionary) -> void:
	_source = weakref(source)
	_target = weakref(target)
	_start = start
	velocity = direction.normalized() * speed
	# All drops of one burst share this exact dictionary, never a copy.
	_hit_players = hit_players

func spawn_in(container: Node2D) -> void:
	if dead or not is_instance_valid(container) or container.is_queued_for_deletion() or not _owners_alive():
		queue_free()
		return
	container.add_child(self)
	global_position = _start
	rotation = velocity.angle()

func _ready() -> void:
	process_physics_priority = 5
	impact.animation_finished.connect(queue_free)

func _owners_alive() -> bool:
	var source: Node2D = _source.get_ref() if _source != null else null
	var target: Elizabeth = _target.get_ref() if _target != null else null
	return is_instance_valid(source) and not source.get("dead") and is_instance_valid(target) and not target.dead and not EncounterLimit.is_protected(target)

func _physics_process(delta: float) -> void:
	if dead: return
	if not _owners_alive() or EncounterLimit.is_point_protected(self,global_position):
		cancel()
		return
	_elapsed += delta
	if _elapsed >= lifetime or not level_bounds.has_point(global_position):
		cancel()
		return
	var distance: float = minf(velocity.length() * delta, maxf(0, maximum_distance - _travelled))
	if EncounterLimit.is_path_protected(self,global_position,global_position+velocity.normalized()*distance):
		cancel()
		return
	var before: Vector2 = global_position
	var collision: KinematicCollision2D = move_and_collide(velocity.normalized() * distance)
	_travelled += before.distance_to(global_position)
	if collision != null:
		var other: Object = collision.get_collider()
		if other is Elizabeth:
			var id: int = other.get_instance_id()
			if not _hit_players.has(id) and other.receive_hit(global_position, heart_damage):
				_hit_players[id] = true
				if not other.dead: other.apply_stun(paralysis_duration)
		_finish(true)
	elif _travelled >= maximum_distance - 0.001 or not level_bounds.has_point(global_position): cancel()

func cancel() -> void:
	if dead:
		if is_inside_tree(): queue_free()
		return
	_finish(false)

func _finish(show_impact: bool) -> void:
	if dead: return
	dead = true
	collision_layer = 0
	collision_mask = 0
	velocity = Vector2.ZERO
	if not is_inside_tree(): return
	art.hide()
	if show_impact:
		rotation = 0
		impact.show()
		impact.play(&"impact")
	else: queue_free()
