@tool
extends AnimatedSprite2D
## Assign SpriteFrames, offset and scale in the scene. No texture-size physics.
@export var fallback_path: NodePath = NodePath("../Fallback")
@export var preview_state := "idle_down"
var requested_state := "idle"
var direction := Vector2.DOWN

func _ready() -> void:
	if Engine.is_editor_hint(): requested_state = preview_state
	play_state(requested_state, direction)

func _process(_delta: float) -> void:
	if Engine.is_editor_hint(): play_state(preview_state, direction)

func play_state(state: String, facing := Vector2.DOWN) -> void:
	requested_state = state
	direction = facing
	var suffix := "down" if facing.y >= 0 else "up"
	if absf(facing.x) > absf(facing.y): suffix = "right" if facing.x > 0 else "left"
	var semantic := {"dead": "death", "jump": "jump", "recover": "recover"}.get(state, state) as String
	var candidates := [semantic + "_" + suffix, semantic]
	var chosen := ""
	if sprite_frames != null:
		for candidate in candidates:
			if sprite_frames.has_animation(candidate) and sprite_frames.get_frame_count(candidate) > 0:
				chosen = candidate
				break
	visible = not chosen.is_empty()
	var fallback := get_node_or_null(fallback_path)
	if fallback != null: fallback.visible = not visible
	if visible and animation != StringName(chosen): play(chosen)
	elif visible and not is_playing(): play(chosen)
