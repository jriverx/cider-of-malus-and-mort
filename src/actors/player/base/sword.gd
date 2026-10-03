extends Node2D
## One click attacks along the player's facing, identically in every level.
@export var reach := 70.0
@export var arc_degrees := 90.0
@export var cooldown_seconds := 0.35
@export var swing_seconds := 0.22
var cooldown := 0.0
var swing_remaining := 0.0
var aim := Vector2.UP
var swing_direction := Vector2.UP
var swings := 0
@onready var player: CharacterBody2D = get_parent()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		try_attack()
		get_viewport().set_input_as_handled()

func _physics_process(delta: float) -> void:
	cooldown = maxf(0, cooldown - delta)
	swing_remaining = maxf(0, swing_remaining - delta)
	if is_instance_valid(player):
		aim = player.facing
		position.y = player.visual.position.y
	queue_redraw()

func sector_intersects(offset: Vector2, radius: float) -> bool:
	# Exact disk/sector test, including the two radial edges.
	if offset.length() <= radius:
		return true
	var half := deg_to_rad(arc_degrees * 0.5)
	if absf(swing_direction.angle_to(offset)) <= half and offset.length() <= reach + radius:
		return true
	for edge in [-half, half]:
		var end := swing_direction.rotated(edge) * reach
		if Geometry2D.get_closest_point_to_segment(offset, Vector2.ZERO, end).distance_to(offset) <= radius:
			return true
	return false

func reset() -> void:
	cooldown = 0
	swing_remaining = 0
	swings = 0
	aim = player.facing
	swing_direction = aim
	queue_redraw()



func try_attack() -> bool:
	# The campaign checks inventory, height and damage before swinging.
	return false
