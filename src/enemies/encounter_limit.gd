class_name EncounterLimit
extends Node

## Relative to the initial feet position. Empty leaves library behavior intact.
@export var bounds := Rect2()
@export var target_margin := Vector2.ZERO
@export_range(0, 1024, 16) var pursuit_margin: float = 256.0
@export_range(0, 512, 16) var chase_extension: float = 192.0
## Stable identifier used by a level checkpoint, independent of the drawing.
@export var persistence_id: StringName = &""
@export var reset_method: StringName = &""
@export var reset_arguments: Array = []
## Bounds constrain new movements, never an attack already in flight.
## A fallen enemy may recover only out of view and clear of players.
@export var recover_offscreen: bool = true
@export_range(96, 512, 16) var recovery_clearance: float = 256.0
@export_range(192, 768, 16) var recovery_view_margin: float = 384.0
signal recovered
var home: Vector2
var _source: Node2D
var recovering: bool = false
var _collision_layer: int = 0
var _contact_active: bool = true
var _contact: EnemyContactDamage

func _ready() -> void:
	_source = get_parent() as Node2D
	home = _source.global_position

func allows_target(target: Node2D) -> bool:
	if is_protected(target): return false
	if not bounds.has_area(): return true
	return Rect2(home+bounds.position,bounds.size).grow_individual(target_margin.x,target_margin.y,target_margin.x,target_margin.y).has_point(target.global_position)

func allows_point(point: Vector2) -> bool:
	if is_point_protected(self,point): return false
	if not bounds.has_area(): return true
	var movement: Rect2 = movement_bounds()
	if _source.global_position.y <= movement.end.y and not movement.has_point(_source.global_position):
		# Walk back into resting bounds after losing the player, never snap.
		var x: float = _source.global_position.x
		if x < movement.position.x: return point.x > x and point.y >= movement.position.y
		if x >= movement.end.x: return point.x < x and point.y >= movement.position.y
	return movement.has_point(point)

func movement_bounds() -> Rect2:
	var movement: Rect2 = Rect2(home+bounds.position,bounds.size)
	if is_instance_valid(_source):
		var target: Node2D = _source.get("_player") as Node2D
		if target == null: target = _source.get("_tracked_player") as Node2D
		var distance: Variant = _source.get("lose_distance")
		if is_instance_valid(target) and target.get("dead") != true and allows_detection(target, float(distance) if distance != null else 640.0) and _source.global_position.distance_to(target.global_position) <= (float(distance) if distance != null else 640.0):
			movement = movement.grow_individual(chase_extension,0,chase_extension,0)
	return movement

func clamp_destination_x(x: float, margin: float = 0.0) -> float:
	if not bounds.has_area(): return x
	var movement: Rect2 = movement_bounds()
	var inset: float = minf(maxf(margin, 0.0), movement.size.x * 0.5)
	return clampf(x, movement.position.x + inset, movement.end.x - inset)

func return_direction(margin: float = 0.0) -> int:
	if not bounds.has_area(): return 0
	var inset: float = minf(maxf(margin, 0.0), bounds.size.x * 0.5)
	var x: float = _source.global_position.x
	var safe_x: float = clampf(x, home.x + bounds.position.x + inset, home.x + bounds.end.x - inset)
	return int(signf(safe_x - x))

func allows_tracking(target: Node2D) -> bool:
	if is_protected(target): return false
	if not bounds.has_area(): return true
	var horizontal: float = maxf(target_margin.x, pursuit_margin)
	return Rect2(home+bounds.position,bounds.size).grow_individual(horizontal,target_margin.y,horizontal,target_margin.y).has_point(target.global_position)

## Movement bounds keep an enemy on its platform. Perception can reach beyond
## that platform without allowing movement into a gap or a safe room.
func allows_detection(target: Node2D, distance: float) -> bool:
	if is_protected(target): return false
	if not bounds.has_area(): return true
	var horizontal: float = maxf(target_margin.x, distance)
	return Rect2(home + bounds.position, bounds.size).grow_individual(horizontal, target_margin.y, horizontal, target_margin.y).has_point(target.global_position)

func step_recovery(delta: float) -> bool:
	if not recover_offscreen or not bounds.has_area() or _source.get("dead") == true or _source.get("arena_exiting") == true: return false
	var body := _source as CharacterBody2D
	if body == null: return false
	if not recovering and body.global_position.y > home.y + bounds.end.y:
		recovering = true
		_collision_layer = body.collision_layer
		body.collision_layer = 0
		_contact = body.get("contact") as EnemyContactDamage
		if _contact == null: _contact = body.get_node_or_null("Contact") as EnemyContactDamage
		if _contact != null:
			_contact_active = _contact.active
			_contact.active = false
		if body.get("_player") != null: body.set("_player", null)
		if body.get("_tracked_player") != null: body.set("_tracked_player", null)
		if body.has_method("_begin_encounter_recovery"):
			body.call("_begin_encounter_recovery")
		else:
			body.call("_enter", &"fall" if body.get("art").sprite_frames.has_animation(&"fall") else &"idle")
		if body.has_method("cancel_projectiles"): body.call("cancel_projectiles")
		if body.has_method("_cancel_waves"): body.call("_cancel_waves")
		var poison: Node = body.get_node_or_null("PoisonStatus")
		if poison != null: poison.call("clear")
	if not recovering: return false
	# Let the fall finish visibly. During recovery there is no contact, attack,
	# sword target or loot, and no healing of the damage already dealt.
	body.velocity.x = move_toward(body.velocity.x, 0, 650.0 * delta)
	var maximum_speed: Variant = body.get("maximum_fall_speed")
	body.velocity.y = minf(body.velocity.y + float(body.get("gravity")) * delta, float(maximum_speed) if maximum_speed != null else 950.0)
	body.move_and_slide()
	if _outside_view(body.global_position) and _outside_view(home) and _home_is_clear(body):
		body.global_position = home
		body.velocity = Vector2.ZERO
		body.collision_layer = _collision_layer
		if reset_method != &"": body.callv(reset_method, reset_arguments)
		if _contact != null: _contact.active = _contact_active
		recovering = false
		recovered.emit()
	return true

func _outside_view(point: Vector2) -> bool:
	var screen: Vector2 = _source.get_canvas_transform() * point
	# Include the warrior's entire 768px canvas, not just its feet position.
	return not _source.get_viewport_rect().grow(recovery_view_margin).has_point(screen)

func _home_is_clear(body: CharacterBody2D) -> bool:
	for player: Node in get_tree().get_nodes_in_group("player"):
		if player is Node2D and home.distance_to(player.global_position) < recovery_clearance: return false
	var query := PhysicsShapeQueryParameters2D.new()
	query.collision_mask = 1 | 2 | 8
	query.exclude = [body.get_rid()]
	# Include open/closed and buried/exposed physical forms in the clearance.
	for child: Node in body.get_children():
		if not child is CollisionShape2D or child.shape == null: continue
		query.shape = child.shape
		query.transform = child.global_transform
		query.transform.origin += home - body.global_position + Vector2(0, -2)
		if not body.get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty(): return false
	return true

static func is_recovering_host(host: Node) -> bool:
	var limit := host.get_node_or_null("EncounterLimit") as EncounterLimit
	return limit != null and limit.recovering

static func is_protected(target: Node2D) -> bool:
	return is_instance_valid(target) and is_point_protected(target,target.global_position)

static func is_point_protected(context: Node, point: Vector2) -> bool:
	if not is_instance_valid(context) or not context.is_inside_tree(): return false
	for zone: Node in context.get_tree().get_nodes_in_group("peace_zones"):
		if zone.has_method("contains_point") and zone.call("contains_point",point): return true
	return false

static func is_path_protected(context: Node, from: Vector2, to: Vector2) -> bool:
	if not is_instance_valid(context) or not context.is_inside_tree(): return false
	for zone: Node in context.get_tree().get_nodes_in_group("peace_zones"):
		if zone.has_method("intersects_path") and zone.call("intersects_path",from,to): return true
	return false
