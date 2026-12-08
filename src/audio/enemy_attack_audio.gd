extends Node2D
## Audio follows the controller's real impact/release windows, not a second timer.
signal cue_played(cue: StringName)
@export var action_state: StringName = &"punch"
@export var duration_property: StringName = &"punch_time"
@export var release_signal: StringName = &""
@export var action_stream: AudioStream
@export_range(-40, 6, 0.5) var action_gain_db: float = 0.5
@onready var actor: Node2D = get_parent()
@onready var windup: AudioStreamPlayer2D = $Windup
@onready var action: AudioStreamPlayer2D = $Action
@onready var impact: AudioStreamPlayer2D = $Impact
var _previous: StringName = &""
var _fired: bool = false

func _ready() -> void:
	if action_stream != null: action.stream = action_stream
	action.volume_db = action_gain_db
	actor.died.connect(_stop_all)
	actor.visibility_changed.connect(_stop_if_hidden)
	if release_signal != &"": actor.connect(release_signal, _on_release)
	if actor.has_signal("ground_slammed"): actor.connect("ground_slammed", _on_ground_impact)

func _physics_process(_delta: float) -> void:
	if actor.dead or actor.get("_suspended") == true or not actor.is_visible_in_tree():
		_stop_all()
		return
	var poison: Node = actor.get_node_or_null("PoisonStatus")
	var paralyzed: bool = poison != null and poison.is_paralyzed()
	for voice: AudioStreamPlayer2D in [windup, action, impact]: voice.stream_paused = paralyzed
	if paralyzed: return
	var state: StringName = actor.state
	if state != _previous:
		_previous = state
		windup.stop()
		if state == &"windup": _play(windup, float(actor.preparation_time), &"windup")
		elif state == action_state: _fired = false
		elif state != &"recover":
			action.stop()
			impact.stop()
	if state != action_state or _fired or release_signal != &"": return
	var active: bool = actor.punch.active if action_state == &"punch" else bool(actor.get("axe_active"))
	if active: _play_action()

func _on_release(_projectile: Node) -> void:
	if actor.is_visible_in_tree() and not actor.dead and actor.get("_suspended") != true and not _fired: _play_action()

func _play_action() -> void:
	_fired = true
	var elapsed: Variant = actor.get("_phase_elapsed")
	if elapsed == null: elapsed = actor.get("_elapsed")
	var remaining: float = maxf(0.05, float(actor.get(duration_property)) - float(elapsed))
	_play(action, remaining, &"action")

func _on_ground_impact(_wave: Node) -> void:
	if not actor.dead: _play(impact, impact.stream.get_length() if impact.stream != null else 0.5, &"impact")

func _play(voice: AudioStreamPlayer2D, duration: float, cue: StringName) -> void:
	if voice.stream == null: return
	voice.stream_paused = false
	voice.pitch_scale = voice.stream.get_length() / maxf(0.05, duration)
	voice.play()
	cue_played.emit(cue)

func _stop_all() -> void:
	for voice: AudioStreamPlayer2D in [windup, action, impact]: voice.stop()

func _stop_if_hidden() -> void:
	if not actor.is_visible_in_tree(): _stop_all()
