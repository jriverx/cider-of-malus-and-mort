@tool
class_name ChurchPuzzleControl
extends ChurchInteractable

@export_enum("read", "symbol", "switch", "crank", "repair", "ring", "release_stair") var operation: String = "read"
@export var puzzle_id: int = 0
@export var symbol: StringName
@export_range(0, 2) var switch_index: int = 0
@export var inactive_texture: Texture2D
@export var active_texture: Texture2D
var _base := Color(0.88, 0.85, 0.78)
var _flash: Tween

func is_available() -> bool:
	return super.is_available() and has_light()

func set_engaged(value: bool) -> void:
	_base = Color(1.2, 1.08, 0.78) if value else Color(0.88, 0.85, 0.78)
	if has_node("Art/Glyph"): $Art/Glyph.modulate = _base
	if operation in ["switch", "release_stair", "repair"]:
		var state_texture := active_texture if value else inactive_texture
		if state_texture != null: $Art/Glyph.texture = state_texture

func flash(success: bool) -> void:
	if not has_node("Art/Glyph"): return
	if is_instance_valid(_flash): _flash.kill()
	$Art/Glyph.modulate = Color(1.4, 1.2, 0.75) if success else Color(1.0, 0.2, 0.15)
	_flash = create_tween()
	_flash.tween_property($Art/Glyph, "modulate", _base, 0.35)
