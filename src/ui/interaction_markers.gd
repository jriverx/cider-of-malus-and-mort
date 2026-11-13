extends Node2D
## Presentation only: the level still chooses exactly one legal E target.
@export_range(96, 640, 1) var discovery_distance: float = 360.0
@export var ring_color := Color(0.96, 0.97, 0.93)
@export_range(5, 16, 1) var ring_radius: float = 9.0
@export var action: StringName = &"interact"
@export var marker_draw_layer: int = 80
var _points: Array[Dictionary] = []
var _ready_target: Node2D
var _glyph: InputGlyph

func _ready() -> void:
	z_index = marker_draw_layer
	_glyph = InputGlyph.new()
	_glyph.input_action = action
	_glyph.glyph_height = 42
	_glyph.hide()
	add_child(_glyph)

func _process(_delta: float) -> void:
	_points.clear()
	_ready_target = null
	_glyph.hide()
	var level: Node = get_parent()
	if not level.has_method("interaction_context") or get_tree().paused: queue_redraw(); return
	var context: Dictionary = level.interaction_context()
	if context.is_empty(): queue_redraw(); return
	var hero: Node2D = context.hero
	if hero.dead or not hero.controls_enabled or hero.is_stunned() or hero.is_in_dialogue(): queue_redraw(); return
	_glyph.input_action = action
	_ready_target = context.get("target")
	var nearby: Array = context.get("candidates", [])
	var nearest: Node2D
	var nearest_distance: float = discovery_distance
	for candidate: Node2D in nearby:
		if not is_instance_valid(candidate) or not candidate.is_visible_in_tree(): continue
		var distance: float = hero.global_position.distance_to(candidate.global_position)
		if distance > discovery_distance or absf(hero.global_position.y - candidate.global_position.y) > 176: continue
		var query := PhysicsRayQueryParameters2D.create(hero.global_position + Vector2(0,-72), candidate.global_position + Vector2(0,-72), 1)
		var obstruction := get_world_2d().direct_space_state.intersect_ray(query)
		if not obstruction.is_empty() and obstruction.collider != candidate and not candidate.is_ancestor_of(obstruction.collider): continue
		var anchor := candidate.get_node_or_null("HintAnchor") as Node2D
		var point: Vector2 = to_local(anchor.global_position if anchor != null else candidate.global_position+Vector2(0,-160))
		_points.append({"point": point, "ready": candidate == _ready_target})
		if distance < nearest_distance:
			nearest = candidate
			nearest_distance = distance
		if candidate == _ready_target:
			_glyph.position = point - Vector2(_glyph.custom_minimum_size.x * 0.5, _glyph.glyph_height + 20)
			_glyph.show()
	if nearest != null and not hero.is_in_dialogue():
		var hud := level.get_node_or_null("Interface")
		if hud != null: hud.show_lesson(&"interact")
	queue_redraw()

func _draw() -> void:
	for item: Dictionary in _points:
		var point: Vector2 = item.point
		draw_circle(point, ring_radius + 4, Color(0,0,0,0.55))
		draw_arc(point, ring_radius + 1.5, 0, TAU, 48, Color(0.12,0.14,0.13,0.8), 4, true)
		draw_arc(point, ring_radius, 0, TAU, 48, ring_color, 2, true)
		if item.ready:
			draw_circle(point, 2, ring_color)
			draw_polyline(PackedVector2Array([point+Vector2(-4,-17),point+Vector2(0,-13),point+Vector2(4,-17)]),ring_color,1.5,true)
