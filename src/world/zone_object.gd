@tool
extends Node2D
## The root is the ground/feet position. Art and collision footprints are independent.
@export var object_id := ""
@export_enum("landmark", "portal", "hole", "refuge", "chest", "fragment", "npc", "tunnel", "shortcut", "shortcut_return", "apple") var kind := "landmark"
@export var destination := ""
@export var entry := "door"
@export var condition := ""
@export_multiline var text := ""
@export var attempt_only := false
@export var sort_bias := 0:
	set(value):
		sort_bias = value
		_refresh_projection()
@export var elevation := 0.0:
	set(value):
		elevation = value
		_refresh_projection()
@export var tunnel_region := Rect2()
@export var shortcut_target := Vector2.ZERO
@export var target_marker: NodePath
@export var tunnel_marker: NodePath
var opened := false:
	set(value):
		opened = value
		var fallback := get_node_or_null("Presentation/Fallback")
		if fallback != null: fallback.set("opened", value)
		var sprite := get_node_or_null("Presentation/Art")
		if sprite != null: sprite.play_state("open" if value else "closed")

func _ready() -> void:
	_refresh_projection()

func _refresh_projection() -> void:
	var presentation := get_node_or_null("Presentation")
	if presentation != null: presentation.position.y = -elevation
	z_index = int(elevation / 32.0) * 4 + 2 + sort_bias

func describe() -> Dictionary:
	var target := get_node_or_null(target_marker) if not target_marker.is_empty() else null
	var tunnel := get_node_or_null(tunnel_marker) if not tunnel_marker.is_empty() else null
	return {"id": object_id, "kind": kind, "point": global_position, "node": self,
		"destination": destination, "entry": entry, "condition": condition, "text": text,
		"attempt_only": attempt_only,
		"target": target.global_position if target != null else shortcut_target,
		"rect": tunnel.world_rect() if tunnel != null else Rect2(global_position + tunnel_region.position, tunnel_region.size)}
