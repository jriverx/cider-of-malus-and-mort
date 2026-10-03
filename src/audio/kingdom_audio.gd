extends "res://src/audio/game_audio.gd"
const MUSIC_ROOT := "res://assets/audio/music/"
const AMBIENCE_ROOT := "res://assets/audio/ambience/"
const SFX_ROOT := "res://assets/audio/sfx/kingdom/"
const PROFILES := ["forest","burrow","village","subboss","houses","secret","statues","king"]
const EXTRA_CUES := ["heal","collect","chest","upgrade","blocked","hit_stone","hit_root","hit_fur","dash","crawl","stomp","roll","fall","transition"]
var profile := ""
var old_music: AudioStreamPlayer
var old_ambience: AudioStreamPlayer
var blend := 1.0

func setup(a: float,b: float,c: float) -> void:
	super.setup(a,b,c)
	if old_music == null:
		old_music = _make_player("Music")
		old_ambience = _make_player("Ambience")

func set_profile(value: String) -> void:
	if value == profile: return
	if not PROFILES.has(value): value = "burrow"
	profile = value
	old_music.stream = music.stream
	old_ambience.stream = ambience.stream
	if music.playing: old_music.play(music.get_playback_position())
	if ambience.playing: old_ambience.play(ambience.get_playback_position())
	music.stop()
	ambience.stop()
	music.stream = loop_wav(MUSIC_ROOT+value+".wav")
	ambience.stream = loop_wav(AMBIENCE_ROOT+"amb_"+value+".wav")
	music.volume_db = -60
	ambience.volume_db = -60
	blend = 0
	music.play()
	ambience.play()
	set_underground(value != "forest")

func loop_wav(path: String) -> AudioStreamWAV:
	var stream := (load(path) as AudioStreamWAV).duplicate() as AudioStreamWAV
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = int(stream.get_length()*stream.mix_rate)
	return stream

func _process(delta: float) -> void:
	super._process(delta)
	if old_music == null: return
	blend = minf(1,blend+delta/1.5)
	music.volume_db = -17-_pause_mix*8+linear_to_db(maxf(0.001,blend))
	ambience.volume_db = -30+linear_to_db(maxf(0.001,blend))
	old_music.volume_db = -17+linear_to_db(maxf(0.001,1-blend))
	old_ambience.volume_db = -30+linear_to_db(maxf(0.001,1-blend))
	old_ambience.stream_paused = get_tree().paused
	if blend >= 1:
		old_music.stop()
		old_ambience.stop()

func play_cue(cue_name: String) -> void:
	if not EXTRA_CUES.has(cue_name):
		super.play_cue("talk" if cue_name == "interact" else cue_name)
		return
	if get_tree().paused or not _ready_audio: return
	play_extra(cue_name)

func play_extra(cue: String) -> void:
	if _clock-float(_last_cue.get(cue,-100)) < 0.08: return
	for voice in voices:
		if not voice.playing:
			if not _streams.has(cue): _streams[cue] = load(SFX_ROOT+cue+".wav")
			voice.stream = _streams[cue]
			voice.set_meta("cue",cue)
			voice.volume_db = -12 if cue in ["heal","collect","upgrade"] else -9
			voice.pitch_scale = 1
			voice.stream_paused = false
			voice.play()
			_last_cue[cue] = _clock
			return

func play_transition() -> void:
	play_extra("transition")

func _sync_pause() -> void:
	var paused := get_tree().paused
	ambience.stream_paused = paused
	for voice in voices:
		voice.stream_paused = paused and voice.get_meta("cue","") != "transition"

func stop_music() -> void:
	super.stop_music()
	if old_music != null: old_music.stop()
	if old_ambience != null: old_ambience.stop()
