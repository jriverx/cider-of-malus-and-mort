class_name BreakableGround
extends StaticBody2D

signal broken
@export_range(0.01, 1, 0.01) var disappear_duration: float = 0.15
var destroyed: bool = false

func receive_ground_pound(_origin: Vector2, _damage: int = 2) -> bool:
	if destroyed: return false
	destroyed = true
	$Collision.set_deferred("disabled",true)
	broken.emit()
	var tween := create_tween()
	tween.tween_property($Art,"modulate:a",0.0,disappear_duration)
	tween.tween_callback(queue_free)
	return true
