extends CharacterBody2D
## Ground position is independent from the visual jump height.
signal fell
signal respawned
signal landed

enum State { GROUNDED, AIRBORNE, FALLING, FINISHED, STUNNED }

@export_range(60.0, 400.0, 5.0) var move_speed := 155.0
@export_range(0.3, 1.5, 0.05) var jump_duration := 1.05
@export_range(12.0, 100.0, 1.0) var jump_height := 44.0
@export var fall_duration := 0.45
@export var sprint_multiplier := 1.5
@export var sprint_seconds := 2.0
@export var recovery_seconds := 3.0
@export var recovery_delay := 0.6

var state: State = State.GROUNDED
var last_safe_position := Vector2.ZERO
var fall_elapsed := 0.0
var facing := Vector2.DOWN
var walk_time := 0.0
var stamina := 100.0
var is_sprinting := false
var exhausted := false
var released_since_exhaustion := false
var recovery_elapsed := 0.0
var level: Node2D

@onready var visual: Node2D = $Visual
@onready var shadow: Node2D = $Shadow
@onready var camera: Camera2D = $Camera2D
@onready var sword = $Sword


func setup(world: Node2D, point: Vector2) -> void:
	level = world
	reset_run(point)


func start_fall() -> void:
	if state in [State.FALLING, State.FINISHED]:
		return
	state = State.FALLING
	is_sprinting = false
	fall_elapsed = 0
	velocity = Vector2.ZERO
	fell.emit()


func reset_at(point: Vector2) -> void:
	# Reposition/respawn preserves stamina, equipment and exploration.
	global_position = point
	last_safe_position = point
	state = State.GROUNDED
	is_sprinting = false
	velocity = Vector2.ZERO
	fall_elapsed = 0
	visual.position = Vector2.ZERO
	visual.scale = Vector2.ONE
	visual.modulate = Color.WHITE
	shadow.scale = Vector2.ONE
	shadow.modulate = Color.WHITE
	shadow.show()
	reset_physics_interpolation()
	camera.reset_smoothing()
	sword.reset()


func reset_run(point: Vector2) -> void:
	facing = Vector2.DOWN
	stamina = 100
	exhausted = false
	released_since_exhaustion = false
	recovery_elapsed = 0
	reset_at(point)


func finish() -> void:
	state = State.FINISHED
	is_sprinting = false
	velocity = Vector2.ZERO
	visual.position.y = 0
	visual.queue_redraw()


func _update_stamina(_direction: Vector2, _delta: float) -> void:
	# Dash and sprint share the campaign stamina controller.
	pass
