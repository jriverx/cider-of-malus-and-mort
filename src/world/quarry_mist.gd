extends Sprite2D
@export_range(0,32,0.5) var drift: float = 12.0
var _origin := Vector2.ZERO
var _clock: float = 0
func _ready() -> void: _origin = position
func _process(delta: float) -> void:
	_clock += delta
	position.x = _origin.x+sin(_clock*0.12)*drift
