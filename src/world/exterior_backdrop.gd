class_name ExteriorBackdrop
extends CanvasLayer
## Only the landscape is screen-bound; collisions and actors remain in world space.
@export_node_path("Node2D") var actor_path: NodePath
@export var original_backgrounds: Array[NodePath] = []
@export_range(0.05, 2.0, 0.05) var transition_duration: float = 0.35
var current_zone: ExteriorBackdropZone
var _actor: Node2D
var _front: Control
var _back: Control
var _elapsed: float = 0.0
var _changing: bool = false
var _initialized: bool = false

func _ready() -> void:
	_actor = get_node(actor_path) as Node2D
	_front = $LandscapeA
	_back = $LandscapeB
	_front.hide()
	_back.hide()
	_refresh(true)
	# The level restores its checkpoint after its children become ready.
	_refresh.call_deferred(true)

func _process(delta: float) -> void:
	# Sector controllers may show their authored background when returning outdoors.
	for path: NodePath in original_backgrounds:
		var original := get_node_or_null(path) as CanvasItem
		if original != null: original.hide()
	_refresh(false)
	if not _changing: return
	_elapsed = minf(_elapsed + delta, transition_duration)
	var weight := smoothstep(0.0, transition_duration, _elapsed)
	_front.modulate.a = weight if current_zone != null and current_zone.landscape != null else 0.0
	# Keep the outgoing picture opaque beneath the incoming one. Fading both
	# simultaneously exposes the clear color even when adjacent rooms share art.
	_back.modulate.a = 1.0 if _front.visible else 1.0 - weight
	if _elapsed >= transition_duration:
		_back.hide()
		_changing = false

func _refresh(immediate: bool) -> void:
	if not is_instance_valid(_actor): return
	if _changing and not immediate: return
	var selected: ExteriorBackdropZone
	var point := _actor.global_position + Vector2(0, -64)
	for child: Node in $Rooms.get_children():
		if child is ExteriorBackdropZone and child.contains(point):
			if selected == null or child.priority > selected.priority: selected = child
	if selected == current_zone and _initialized: return
	_initialized = true
	current_zone = selected
	var swap := _back
	_back = _front
	_front = swap
	move_child(_front, get_child_count() - 1)
	_front.get_node("Art").texture = selected.framed_texture() if selected != null else null
	_front.get_node("Sky").texture = selected.sky if selected != null else null
	_front.get_node("Art").self_modulate = selected.tint if selected != null else Color.WHITE
	_front.visible = selected != null and selected.landscape != null
	_front.modulate.a = 1.0 if immediate else 0.0
	_elapsed = 0.0
	_changing = not immediate
	if immediate: _back.hide()
