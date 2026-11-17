extends EdenEnemy

@export_group("Bite")
@export var bite_distance: float = 196.0
@export var preparation_duration: float = 0.5
@export var bite_duration: float = 0.25
@export var retract_duration: float = 0.5
@export var rest_duration: float = 2.0

func _tick_species(_delta: float) -> void:
	velocity.x = 0.0
	match state:
		&"idle":
			if _target() and absf(_player.global_position.x - global_position.x) <= bite_distance and absf(_player.global_position.y - global_position.y) < 160.0:
				_set_facing(int(signf(_player.global_position.x - global_position.x)))
				_enter(&"prepare")
				_play(&"prepare", preparation_duration)
		&"prepare":
			# Small evasions do not cancel the attack or change its side.
			if state_elapsed >= preparation_duration:
				_enter(&"bite")
				_play(&"bite", bite_duration)
				_pose(&"bite", bite_duration)
				_begin_attack()
		&"bite":
			if state_elapsed >= bite_duration:
				_enter(&"retract")
				_play(&"retract", retract_duration)
				_pose(&"retract", retract_duration)
		&"retract":
			if state_elapsed >= retract_duration:
				_enter(&"rest")
		&"rest":
			if state_elapsed >= rest_duration: _enter(&"idle")

func _committed() -> bool:
	return state == &"bite" or state == &"retract"
