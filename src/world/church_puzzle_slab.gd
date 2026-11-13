class_name ChurchPuzzleSlab
extends StaticBody2D

signal struck(symbol: StringName)
@export var symbol: StringName
var latched: bool = false
var _base := Color(0.88, 0.85, 0.78)
var _flash: Tween

func receive_ground_pound(origin: Vector2, _damage: int = 2) -> bool:
	if latched: return false
	var rectangle: Rect2 = $Collision.shape.get_rect()
	if absf(to_local(origin).x) > rectangle.size.x * 0.5 + 4: return false
	struck.emit(symbol)
	return true

func set_engaged(value: bool, finished: bool = false) -> void:
	latched = finished
	_base = Color(1.3, 1.14, 0.8) if value else Color(0.88, 0.85, 0.78)
	$Art/Glyph.modulate = _base

func flash(success: bool) -> void:
	if is_instance_valid(_flash): _flash.kill()
	$Art/Glyph.modulate = Color(1.6, 1.3, 0.7) if success else Color(1, 0.16, 0.12)
	_flash = create_tween()
	_flash.tween_property($Art/Glyph, "modulate", _base, 0.4)
