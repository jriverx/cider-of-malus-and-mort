class_name ChurchCreatureAudio
extends Node2D
## Fly: KevinHilt, CC0, https://freesound.org/s/381572/
## Flap: AntumDeluge, CC0, https://opengameart.org/content/large-wings-flap
## Footsteps/impacts and spectral boss cues reuse the project's licensed Foley.
signal cue_played(cue: StringName)
@export_enum("Devil fly", "Moth", "Small spider", "Medium spider", "Large spider", "Spider boss") var profile: int = 0
@export var loop_stream: AudioStream
@export var action_stream: AudioStream
@export var step_streams: Array[AudioStream] = []
@export var landing_stream: AudioStream
@export_group("Spectral boss")
@export var transformation_stream: AudioStream
@export var web_stream: AudioStream
@export var summon_stream: AudioStream
@export var collapse_stream: AudioStream
@export_group("Mix")
@export_range(-40, 6, 0.5) var loop_volume_db: float = -4.0
@export_range(-40, 6, 0.5) var action_volume_db: float = -2.0
@export_range(-40, 6, 0.5) var step_volume_db: float = -5.0
@export_range(256, 1600, 16) var audible_distance: float = 1024.0
@onready var actor: CharacterBody2D = get_parent() as CharacterBody2D
@onready var wings: AudioStreamPlayer2D = $Wings
@onready var action: AudioStreamPlayer2D = $Action
@onready var feet: Array[AudioStreamPlayer2D] = [$StepA, $StepB]
var _previous: StringName
var _fired: bool = false
var _last_position := Vector2.ZERO
var _distance: float = 0.0
var _step_index: int = 0

func _ready() -> void:
	_last_position = actor.global_position
	actor.died.connect(stop_all)
	if loop_stream is AudioStreamWAV:
		var loop := loop_stream.duplicate() as AudioStreamWAV
		loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
		loop.loop_begin = 0
		loop.loop_end = int(loop.get_length() * loop.mix_rate)
		wings.stream = loop
	else: wings.stream = loop_stream
	wings.volume_db = loop_volume_db
	action.stream = action_stream
	action.volume_db = action_volume_db
	for voice: AudioStreamPlayer2D in [wings, action, feet[0], feet[1]]:
		voice.max_distance = audible_distance
	if profile == 1: actor.ready.connect(_connect_animation, CONNECT_ONE_SHOT)

func _connect_animation() -> void:
	actor.art.frame_changed.connect(_moth_frame)

func _can_be_heard() -> bool:
	if not actor.is_visible_in_tree() or actor.get("_suspended") == true or actor.get("_cancelled") == true: return false
	var hero := get_tree().get_first_node_in_group("player") as Elizabeth
	return is_instance_valid(hero) and not hero.dead and hero.global_position.distance_to(actor.global_position) <= audible_distance

func _available() -> bool:
	return not actor.dead and actor.get("light_sleeping") != true and _can_be_heard()

func _paralyzed() -> bool:
	var poison: Node = actor.get_node_or_null("PoisonStatus")
	if poison != null: return poison.is_paralyzed()
	if profile == 5: return float(actor.get("_stun_left")) > 0
	return false

func _physics_process(_delta: float) -> void:
	var moved: float = absf(actor.global_position.x - _last_position.x)
	_last_position = actor.global_position
	if profile == 5 and actor.dead and _can_be_heard():
		# An aerial defeat waits for the actual collapse on the floor.
		if _previous != actor.state:
			_previous = actor.state
			if actor.state == &"defeat": _event(collapse_stream, &"collapse")
		return
	if not _available():
		stop_all()
		return
	var frozen: bool = _paralyzed()
	for voice: AudioStreamPlayer2D in [wings, action, feet[0], feet[1]]: voice.stream_paused = frozen
	if frozen: return
	if profile == 0 and wings.stream != null and not wings.playing:
		wings.play()
		cue_played.emit(&"wings")
	var state: StringName = actor.state
	if state != _previous:
		_previous = state
		_fired = false
		if profile in [2, 3, 4]:
			if state == &"jump": _step(&"jump", -5)
			elif state == &"land": _step(&"landing", 0, landing_stream)
		elif profile == 5:
			if state == &"depart": _event(action_stream, &"ghost_depart", actor.departure_duration)
			elif state == &"transform": _event(transformation_stream, &"transformation", actor.transformation_duration)
			elif state == &"jump": _step(&"takeoff", -5)
			elif state == &"land": _step(&"landing", 1, landing_stream)
	if profile == 0 and state == &"sting" and actor.sting.active and not _fired:
		_fired = true
		action.play()
		cue_played.emit(&"sting")
	elif profile in [2, 3, 4] and state == &"walk" and actor.is_on_floor():
		# Use real displacement, so blocked feet and airborne legs stay silent.
		_distance += minf(moved, 16.0)
		var spacing: float = actor.walk_cycle_distance / 4.0
		if _distance >= spacing:
			_distance = fmod(_distance, spacing)
			_step(&"step")
	elif profile == 5 and not _fired:
		if state == &"leg_strike" and actor._elapsed >= actor._duration * 0.5:
			_fired = true
			_step(&"leg_impact", 1, landing_stream)
		elif state == &"summon" and actor._elapsed >= actor._duration * 0.6:
			_fired = true
			_step(&"summon_steps", -2)
			_event(summon_stream, &"summon")
		elif state == &"web" and actor._event_issued:
			_fired = true
			_event(web_stream, &"silk_release")

func _event(stream: AudioStream, cue: StringName, duration: float = 0.0) -> void:
	if stream == null: return
	action.stream = stream
	action.stream_paused = false
	action.pitch_scale = clampf(stream.get_length() / duration, 0.75, 1.35) if duration > 0.0 else 1.0
	action.play()
	cue_played.emit(cue)

func _moth_frame() -> void:
	if not _available() or _paralyzed() or actor.state != &"fly": return
	var count: int = actor.art.sprite_frames.get_frame_count(&"fly")
	if actor.art.frame == 0 or actor.art.frame == count / 2:
		action.play()
		cue_played.emit(&"flap")

func _step(cue: StringName, gain: float = 0, special: AudioStream = null) -> void:
	if step_streams.is_empty() and special == null: return
	var voice: AudioStreamPlayer2D = feet[_step_index % feet.size()]
	voice.stream = special if special != null else step_streams[_step_index % step_streams.size()]
	_step_index += 1
	voice.volume_db = step_volume_db + gain
	voice.play()
	cue_played.emit(cue)

func stop_all() -> void:
	wings.stop()
	action.stop()
	for voice: AudioStreamPlayer2D in feet: voice.stop()
	_distance = 0
