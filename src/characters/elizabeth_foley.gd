extends Node

## Fuentes CC0: Fantozzi (OpenGameArt fantozzis-footsteps-grasssand-stone);
## MentalSanityOff (OpenGameArt jump-landing-sound);
## Peludo (opengameart.org/content/water-splash-and-sand-footsteps).
@export var grass_steps: Array[AudioStream] = []
@export var jump_sound: AudioStream
@export var landing_sound: AudioStream
@export var splash_sound: AudioStream
@export var stroke_sound: AudioStream
@onready var hero: Elizabeth = get_parent() as Elizabeth
@onready var steps: AudioStreamPlayer2D = $Steps
@onready var actions: AudioStreamPlayer2D = $Actions
var _step: int = 0
var _grounded: bool = true

func _ready() -> void:
	await hero.ready
	hero.art.frame_changed.connect(_on_frame)
	hero.state_changed.connect(_on_state)
	hero.water_entered.connect(func(): _play(actions, splash_sound, -12.0))
	hero.water_left.connect(func(): _play(actions, splash_sound, -17.0))

func _physics_process(_delta: float) -> void:
	var grounded: bool = hero.is_on_floor()
	if grounded and not _grounded and not hero.is_swimming() and hero.controls_enabled:
		_play(actions, landing_sound, -13.0)
	_grounded = grounded

func _on_state(state: StringName) -> void:
	if state == &"jump_start" or state == &"water_exit": _play(actions, jump_sound, -15.0)

func _on_frame() -> void:
	if hero.dead or not hero.controls_enabled: return
	var frame: int = hero.art.frame
	if hero.art.animation in [&"run", &"crawl"] and frame in [0, 4] and hero.is_on_floor() and absf(hero.actual_motion.x) > 5 and not grass_steps.is_empty():
		_play(steps, grass_steps[_step % grass_steps.size()], -13.0 if hero.art.animation == &"run" else -20.0)
		_step += 1
	elif hero.art.animation == &"swim" and frame in [0, 4] and hero.is_swimming() and absf(hero.actual_motion.x) > 5:
		_play(steps, stroke_sound, -21.0)

func _play(output: AudioStreamPlayer2D, stream: AudioStream, volume: float) -> void:
	if stream == null or not output.is_inside_tree(): return
	output.stream = stream
	output.volume_db = volume
	output.play()
