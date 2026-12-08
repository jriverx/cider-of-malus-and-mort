class_name GroundedCamera
extends Camera2D

@export var height_above_feet: float = 264.0
var _ground_y: float = NAN
var _last_feet := Vector2.INF

func _physics_process(_delta: float) -> void:
	if get_parent() is Elizabeth:
		follow(get_parent() as Elizabeth)

func follow(hero: Elizabeth) -> void:
	var feet := hero.global_position
	var relocated := not _last_feet.is_finite() or feet.distance_to(_last_feet) > 200.0
	if relocated or hero.is_on_floor() or is_instance_valid(hero.active_ladder):
		_ground_y = feet.y
	elif feet.y > _ground_y + 96.0:
		_ground_y = feet.y - 96.0
	_last_feet = feet
	global_position = Vector2(feet.x, _ground_y - height_above_feet)
	if relocated: reset_smoothing()
