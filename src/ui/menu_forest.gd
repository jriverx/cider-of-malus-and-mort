extends Control
## The same completion profile drives both the forest and its ambient sound.
@export_range(0.1, 4.0, 0.1) var transition_duration: float = 1.2
@export_range(0.0, 0.15, 0.01) var lightning_strength: float = 0.06
@onready var clear_forest: TextureRect = $Clear
@onready var rain: CPUParticles2D = $Rain
@onready var flash: ColorRect = $Flash
var completed: bool = false
var _blend: float = 0.0
var _lightning_time: float = 11.0
var _flash: float = 0.0
var _random := RandomNumberGenerator.new()

func _ready() -> void:
	_random.randomize()
	completed = SaveManager.is_game_completed()
	_blend = 1.0 if completed else 0.0
	SaveManager.completion_changed.connect(_completion_changed)
	resized.connect(_resize_rain)
	_resize_rain()
	_present()

func _completion_changed(value: bool) -> void:
	completed = value
	rain.emitting = not completed

func _resize_rain() -> void:
	rain.position = Vector2(size.x * 0.45, -36.0)
	rain.emission_rect_extents = Vector2(size.x * 0.66, 12.0)

func _present() -> void:
	clear_forest.modulate.a = _blend
	rain.visible = _blend < 0.999
	rain.modulate.a = (1.0 - _blend) * 0.85
	rain.emitting = not completed
	flash.color.a = _flash * (1.0 - _blend)

func _process(delta: float) -> void:
	_blend = move_toward(_blend, 1.0 if completed else 0.0, delta / transition_duration)
	_flash = move_toward(_flash, 0.0, delta * 0.3)
	if not completed:
		_lightning_time -= delta
		if _lightning_time <= 0.0:
			_flash = lightning_strength
			_lightning_time = _random.randf_range(10.0, 18.0)
	_present()
