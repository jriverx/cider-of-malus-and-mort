class_name EnemyHitResponse
extends Node

## Damage always applies. Only the physical interruption has a recovery window.
@export_range(0.25, 8.0, 0.05) var stagger_resistance: float = 2.4
@export var flash_enabled: bool = true
@export_range(0.02, 0.3, 0.01) var flash_duration: float = 0.07
var resistance_left: float = 0.0
var _flash_left: float = 0.0
var _art: AnimatedSprite2D
var _color := Color.WHITE

func try_stagger() -> bool:
	if resistance_left > 0.0: return false
	resistance_left = stagger_resistance
	return true

func flash() -> void:
	if not flash_enabled: return
	_art = get_parent().get("art") as AnimatedSprite2D
	if not is_instance_valid(_art): return
	if _flash_left <= 0.0: _color = _art.self_modulate
	_flash_left = flash_duration
	_art.self_modulate = Color(1.7, 1.7, 1.7, _color.a)

func _physics_process(delta: float) -> void:
	resistance_left = maxf(0.0, resistance_left - delta)
	if _flash_left <= 0.0: return
	_flash_left = maxf(0.0, _flash_left - delta)
	if _flash_left <= 0.0 and is_instance_valid(_art): _art.self_modulate = _color
