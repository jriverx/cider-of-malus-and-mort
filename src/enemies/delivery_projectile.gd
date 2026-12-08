class_name DeliveryProjectile
extends CharacterBody2D
## Shared swept projectile for the supplied fish, eye and hand-energy attacks.
@export_enum("fish", "eye", "energy") var appearance: String = "energy"
@export var lifetime: float = 3.0
@export var damage: int = 1
@export var acceleration_y: float = 0.0
var dead: bool = false
var _elapsed: float = 0.0
var _source: WeakRef
var _target: WeakRef
var _spawn := Vector2.ZERO
const FISH_FRAME: Texture2D = preload("res://assets/delivery/characters/fish_man/attack/04.png")
const EYE_BOLT: Texture2D = preload("res://assets/delivery/characters/eye_flower/projectile.png")
const DARK_BOLT: Texture2D = preload("res://assets/delivery/characters/dark_lord/projectile.png")

func configure(source: Node2D, target: Elizabeth, origin: Vector2, aim: Vector2, speed: float) -> void:
	_source = weakref(source)
	_target = weakref(target)
	_spawn = origin
	velocity = origin.direction_to(aim) * speed
	if velocity.is_zero_approx(): velocity = Vector2.LEFT * speed

func spawn_in(container: Node) -> void:
	if not is_instance_valid(container) or not _owners_alive():
		queue_free()
		return
	container.add_child(self)
	global_position = _spawn

func _ready() -> void:
	collision_layer = 8
	collision_mask = 3
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 9.0 if appearance == "fish" else 7.0
	shape.shape = circle
	add_child(shape)
	queue_redraw()

func _owners_alive() -> bool:
	var source: Node = _source.get_ref() if _source != null else null
	var target: Elizabeth = _target.get_ref() as Elizabeth if _target != null else null
	return is_instance_valid(source) and source.get("dead") != true and is_instance_valid(target) and not target.dead and not EncounterLimit.is_protected(target)

func _physics_process(delta: float) -> void:
	if dead: return
	_elapsed += delta
	if _elapsed >= lifetime or not _owners_alive():
		cancel()
		return
	var movement := velocity * delta + Vector2(0, acceleration_y * delta * delta * 0.5)
	if EncounterLimit.is_path_protected(self, global_position, global_position + movement):
		cancel()
		return
	velocity.y += acceleration_y * delta
	rotation = atan2(velocity.y, velocity.x) if velocity.x >= 0 else atan2(-velocity.y, -velocity.x)
	scale.x = -1.0 if velocity.x >= 0 else 1.0
	var collision := move_and_collide(movement)
	if collision != null:
		var receiver := collision.get_collider() as Elizabeth
		if receiver != null: receiver.receive_hit(global_position, damage)
		cancel()

func receive_hit(_origin: Vector2 = Vector2.INF, _damage: int = 1) -> bool:
	if dead: return false
	cancel()
	return true

func cancel() -> void:
	dead = true
	set_physics_process(false)
	queue_free()

func _draw() -> void:
	if appearance == "fish":
		# The detached fish is an isolated region of the supplied release pose.
		draw_texture_rect_region(FISH_FRAME, Rect2(-18,-13,36,26), Rect2(12,116,72,52))
	else:
		var art := EYE_BOLT if appearance == "eye" else DARK_BOLT
		var size := art.get_size() * (0.42 if appearance == "eye" else 0.54)
		draw_texture_rect(art, Rect2(Vector2(-size.x * 0.3, -size.y * 0.5), size), false)
