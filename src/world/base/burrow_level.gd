extends Node2D
signal conversation_requested(title: String, lines: Array[String], id: String)
signal restart_requested
signal player_defeated

const DECOR = preload("res://src/presentation/environment/burrow_decor.gd")
const CELL_SIZE := 96.0
const NO_FLOOR := -10000.0

var audio: Node
var player: CharacterBody2D
var hud: CanvasLayer
var surfaces: Array[Node] = []
var enemies: Array[Node] = []
var explored: Dictionary = {}
var obstacles: Array[Dictionary] = []
var outside: Node2D
var actors: Node2D
var hearts := 3
var invulnerability := 0.0
var elapsed := 0.0
var defeated := false
var defeat_delay := 0.0
var seen_tips: Dictionary = {}
var current_tip := ""
var current_tip_id := ""
var tip_remaining := 0.0
var last_reveal := Vector2.INF

func surface_at(point: Vector2) -> Node:
	# Ramps override the two adjacent terraces, never an overlapping floor.
	for surface in surfaces:
		if surface.ramp_end >= 0 and surface.contains(point):
			return surface
	for surface in surfaces:
		if surface.contains(point):
			return surface
	return null

func get_surface_height(point: Vector2) -> float:
	var surface := surface_at(point)
	return surface.height_at(point) if surface else NO_FLOOR

func has_ground(point: Vector2, margin: float = 0) -> bool:
	for offset in [Vector2.ZERO,Vector2(margin,0),Vector2(-margin,0),Vector2(0,margin),Vector2(0,-margin)]:
		if get_surface_height(point+offset) < -9000:
			return false
	return true

func same_height(a: float,b: float) -> bool:
	return absf(a-b) <= 8.0

func _blocked(point: Vector2, radius: float) -> bool:
	for item in obstacles:
		if item.rect.grow(radius).has_point(point):
			return true
	return false

func can_move_at(point: Vector2, elevation: float, radius: float) -> bool:
	if _blocked(point,radius):
		return false
	for offset in [Vector2.ZERO,Vector2(radius,0),Vector2(-radius,0),Vector2(0,radius),Vector2(0,-radius)]:
		if not same_height(get_surface_height(point+offset),elevation):
			return false
	return true

func on_sword_swung() -> void:
	audio.play_cue("sword")
	complete_tip("sword")

func damage_player(allow_air := false) -> bool:
	if defeated or get_tree().paused or invulnerability > 0:
		return false
	if player.state != player.State.GROUNDED and not (allow_air and player.state == player.State.AIRBORNE):
		return false
	invulnerability = 1.0
	_lose_heart()
	return true

func _lose_heart() -> void:
	hearts = maxi(0,hearts-1)
	audio.play_cue("hurt")
	if hearts == 0:
		defeated = true
		defeat_delay = 0.65
		player.finish()
		audio.play_cue("death")
		for enemy in enemies:
			enemy.process_mode = Node.PROCESS_MODE_DISABLED

func is_safe_checkpoint(point: Vector2) -> bool:
	if _blocked(point,30):
		return false
	for enemy in enemies:
		if enemy.health > 0 and point.distance_to(enemy.home) < 200:
			return false
	return true

func _unhandled_input(event: InputEvent) -> void:
	if defeated or event.is_echo():
		return
	if event.is_action_pressed("interact"):
		interact()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("restart"):
		restart_requested.emit()
		get_viewport().set_input_as_handled()

func reveal_near_player() -> void:
	if player.global_position.distance_to(last_reveal) < 20:
		return
	last_reveal = player.global_position
	var cell := Vector2i(last_reveal / CELL_SIZE)
	for y in range(cell.y-4,cell.y+5):
		for x in range(cell.x-4,cell.x+5):
			if (Vector2(x,y)+Vector2.ONE*0.5).distance_to(last_reveal/CELL_SIZE) < 3.6:
				explored[Vector2i(x,y)] = true

func is_discovered(point: Vector2) -> bool:
	return explored.has(Vector2i(point/CELL_SIZE))

func offer_tip(id: String,text: String) -> void:
	if seen_tips.has(id) or tip_remaining > 0:
		return
	seen_tips[id] = true
	current_tip_id = id
	current_tip = text
	tip_remaining = 6

func complete_tip(id: String) -> void:
	if current_tip_id == id:
		current_tip = ""
		tip_remaining = 0
	seen_tips[id] = true



func interact() -> void:
	# Interaction is supplied by the campaign zone.
	pass
