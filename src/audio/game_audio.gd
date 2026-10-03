extends Node
## Shared audio buses and effects; campaign profiles assign music and ambience.
## Los volúmenes públicos son lineales (0..1), independientes del balance interno.

const FX_ROOT := "res://assets/audio/sfx/kenney/"
const VOICE_COUNT := 8
const CUES := {
	"step": {"files": ["footstep00", "footstep01", "footstep02"], "db": -19.0, "pitch": 1.0, "gap": 0.18},
	"jump": {"files": ["cloth1", "cloth2"], "db": -13.0, "pitch": 1.15, "gap": 0.15},
	"land": {"files": ["footstep01"], "db": -12.0, "pitch": 0.8, "gap": 0.12},
	"sword": {"files": ["knifeSlice", "knifeSlice2"], "db": -9.0, "pitch": 1.0, "gap": 0.12},
	"hit": {"files": ["chop"], "db": -10.0, "pitch": 1.15, "gap": 0.08},
	"hurt": {"files": ["chop"], "db": -7.0, "pitch": 0.72, "gap": 0.3},
	"door": {"files": ["doorOpen_1"], "db": -15.0, "pitch": 1.0, "gap": 0.4},
	"talk": {"files": ["bookOpen"], "db": -19.0, "pitch": 1.15, "gap": 0.2},
	"warning": {"files": ["creak1"], "db": -16.0, "pitch": 0.8, "gap": 0.5},
	"scream": {"files": ["creak3"], "db": -10.0, "pitch": 1.3, "gap": 1.0},
	"death": {"files": ["dropLeather"], "db": -8.0, "pitch": 0.75, "gap": 0.2},
}
const ALIASES := {
	"enemy_hurt": "hit", "enemy_defeat": "death", "rabbit_jump": "jump",
	"mandrake_warning": "warning", "mandrake_scream": "scream",
}

var music: AudioStreamPlayer
var ambience: AudioStreamPlayer
var voices: Array[AudioStreamPlayer] = []
var underground := false
var _filter: AudioEffectLowPassFilter
var _streams: Dictionary = {}
var _last_cue: Dictionary = {}
var _clock := 0.0
var _depth := 0.0
var _pause_mix := 0.0
var _ready_audio := false
var _random := RandomNumberGenerator.new()


func setup(music_volume: float, ambience_volume: float, effects_volume: float) -> void:
	if not _ready_audio:
		process_mode = Node.PROCESS_MODE_ALWAYS
		_random.randomize()
		for bus_name in ["Music", "Ambience", "Effects"]:
			if AudioServer.get_bus_index(bus_name) == -1:
				AudioServer.add_bus()
				AudioServer.set_bus_name(AudioServer.bus_count - 1, bus_name)
		var ambience_index := AudioServer.get_bus_index("Ambience")
		for effect_index in AudioServer.get_bus_effect_count(ambience_index):
			var effect := AudioServer.get_bus_effect(ambience_index, effect_index)
			if effect is AudioEffectLowPassFilter:
				_filter = effect
				break
		if _filter == null:
			_filter = AudioEffectLowPassFilter.new()
			_filter.resonance = 0.5
			AudioServer.add_bus_effect(ambience_index, _filter)
		_filter.cutoff_hz = 18000.0
		music = _make_player("Music")
		music.volume_db = -13.0
		ambience = _make_player("Ambience")
		ambience.volume_db = -36.0
		for index in VOICE_COUNT:
			voices.append(_make_player("Effects"))
		_ready_audio = true
	set_volumes(music_volume, ambience_volume, effects_volume)


func set_volumes(music_volume: float, ambience_volume: float, effects_volume: float) -> void:
	var values := [music_volume, ambience_volume, effects_volume]
	var names := ["Music", "Ambience", "Effects"]
	for index in names.size():
		var bus_index := AudioServer.get_bus_index(names[index])
		if bus_index == -1:
			continue
		var amount := clampf(float(values[index]), 0.0, 1.0)
		AudioServer.set_bus_mute(bus_index, amount <= 0.0)
		AudioServer.set_bus_volume_db(bus_index, linear_to_db(maxf(amount, 0.0001)))


func set_underground(value: bool) -> void:
	underground = value


func stop_music() -> void:
	if not _ready_audio:
		return
	music.stop()
	ambience.stop()
	stop_effects()


func stop_effects() -> void:
	for voice in voices:
		voice.stop()
	_last_cue.clear()


func play_cue(cue_name: String) -> void:
	if not _ready_audio or not is_inside_tree() or get_tree().paused:
		return
	var cue := String(ALIASES.get(cue_name, cue_name))
	if not CUES.has(cue):
		return
	var config: Dictionary = CUES[cue]
	if _clock - float(_last_cue.get(cue, -100.0)) < float(config.gap):
		return
	var selected: AudioStreamPlayer
	for voice in voices:
		if not voice.playing:
			selected = voice
			break
	# Nunca cortar un impacto o una señal de peligro para añadir otro paso.
	if selected == null:
		if cue == "step" or cue == "jump":
			return
		for voice in voices:
			if voice.get_meta("cue", "") == "step":
				selected = voice
				break
	if selected == null:
		return
	var choices: Array = config.files
	var file_name := String(choices[_random.randi_range(0, choices.size() - 1)])
	if not _streams.has(file_name):
		_streams[file_name] = load(FX_ROOT + file_name + ".ogg")
	selected.stream = _streams[file_name]
	selected.volume_db = float(config.db)
	selected.pitch_scale = float(config.pitch) * _random.randf_range(0.96, 1.04)
	selected.set_meta("cue", cue)
	selected.stream_paused = false
	selected.play()
	_last_cue[cue] = _clock


func _process(delta: float) -> void:
	if not _ready_audio:
		return
	_sync_pause()
	var paused := get_tree().paused
	if not paused:
		_clock += delta
		_depth = move_toward(_depth, 1.0 if underground else 0.0, delta / 2.4)
	_pause_mix = move_toward(_pause_mix, 1.0 if paused else 0.0, delta * 4.0)
	# Solo el ambiente pasa por el filtro: espada, daño y avisos siguen claros.
	_filter.cutoff_hz = lerpf(18000.0, 3400.0, _depth)
	ambience.volume_db = lerpf(-36.0, -17.0, _depth)
	music.volume_db = -13.0 - _pause_mix * 8.0


func _sync_pause() -> void:
	var paused := get_tree().paused
	ambience.stream_paused = paused
	for voice in voices:
		voice.stream_paused = paused


func _make_player(bus_name: String) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = bus_name
	# La música continúa atenuada; las demás voces se pausan explícitamente.
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(player)
	return player


func _exit_tree() -> void:
	stop_music()
	if _ready_audio:
		music.stream = null
		ambience.stream = null
		for voice in voices:
			voice.stream = null
	_streams.clear()
