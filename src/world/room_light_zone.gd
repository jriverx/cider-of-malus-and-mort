@tool
class_name RoomLightZone
extends Node2D
## A room circuit, independent of the player and of the boss arena.
signal light_changed(lit: bool)

@export var room_size := Vector2(1280, 720):
	set(value):
		room_size = Vector2(maxf(96, value.x), maxf(96, value.y))
		if is_node_ready():
			_update_darkness()
			queue_redraw()
@export var starts_lit: bool = false
@export var enabled: bool = true
@export_range(0.05, 2, 0.05) var transition_duration: float = 0.45
@export_range(0, 0.9, 0.01) var darkness_opacity: float = 0.70
@export_node_path("Node2D") var enemies_path := NodePath("../Enemies")
@export var seal_position := Vector2(640, 164):
	set(value):
		seal_position = value
		queue_redraw()
var lit: bool = false
var _brightness: float = 0
var _clock: float = 0
var _members: Array[OchreArachnid] = []
@onready var darkness: Polygon2D = $Darkness

func _ready() -> void:
	process_physics_priority = -50
	lit = starts_lit
	_brightness = 1 if lit else 0
	_update_darkness()
	queue_redraw()

func contains_actor(actor: Node2D) -> bool:
	return enabled and is_visible_in_tree() and Rect2(Vector2.ZERO, room_size).has_point(to_local(actor.global_position))

func toggle() -> bool:
	if not enabled or not is_visible_in_tree(): return false
	lit = not lit
	refresh_enemies()
	light_changed.emit(lit)
	return true

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint(): return
	refresh_enemies()
	_clock += delta
	_brightness = move_toward(_brightness, 1.0 if lit else 0.0, delta / maxf(0.01, transition_duration))
	_update_darkness()
	queue_redraw()

func refresh_enemies() -> void:
	var next: Array[OchreArachnid] = []
	var container := get_node_or_null(enemies_path)
	if container != null:
		for child: Node in container.get_children():
			if child is OchreArachnid and contains_actor(child):
				next.append(child)
				child.set_room_light_state(self, lit)
	for member: OchreArachnid in _members:
		if is_instance_valid(member) and not member in next: member.release_room_light(self)
	_members = next

func _exit_tree() -> void:
	for member: OchreArachnid in _members:
		if is_instance_valid(member): member.release_room_light(self)

func _update_darkness() -> void:
	if darkness == null: return
	darkness.polygon = PackedVector2Array([Vector2.ZERO, Vector2(room_size.x, 0), room_size, Vector2(0, room_size.y)])
	darkness.color = Color(0.025, 0.035, 0.075, darkness_opacity * (1.0 - _brightness) if enabled else 0)

func _draw() -> void:
	if not enabled: return
	# Wall-bound, paired crescent sigils identify compatible rooms without text.
	var amount: float = float(starts_lit) if Engine.is_editor_hint() else _brightness
	var silver := Color(0.53, 0.58, 0.70).lerp(Color(1.0, 0.86, 0.49), amount)
	var point := seal_position
	draw_line(Vector2(point.x, 0), point - Vector2(0, 42), Color(0.26, 0.28, 0.32), 3, true)
	for radius: float in [38.0, 29.0]: draw_arc(point, radius, 0, TAU, 48, silver, 1.5, true)
	draw_arc(point + Vector2(-7, 0), 17, -PI * 0.65, PI * 0.65, 24, silver, 3, true)
	draw_circle(point + Vector2(9, 0), 5, silver)
	for i: int in 8:
		var direction := Vector2.from_angle(i * TAU / 8)
		draw_line(point + direction * 44, point + direction * 50, silver, 2, true)
	if amount > 0:
		for i: int in range(4, 0, -1):
			draw_circle(point, 32 + i * 18, Color(1, 0.78, 0.35, amount * 0.025))
	# Small fixed sconces: the entire room circuit changes, never a player cone.
	for x: float in [96.0, room_size.x - 96.0]:
		draw_line(Vector2(x, 206), Vector2(x, 246), silver, 3, true)
		draw_arc(Vector2(x, 214), 13, 0, PI, 16, silver, 3, true)
		draw_circle(Vector2(x, 206), 5, silver)
