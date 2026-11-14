extends Node
## Shared accepted-hit sound. The pool follows the world's pause state.
signal damage_played
signal effect_played(id: StringName)
const DAMAGE_PATH: String = "res://assets/audio/characters/elizabeth/elizabeth_damage.mp3"
var DAMAGE: AudioStream
@export_range(-40, 0, 0.5) var enemy_damage_volume_db: float = -5.5
var _voices: Array[AudioStreamPlayer] = []
var _effects: Array[AudioStreamPlayer] = []
# TomMusic, supplied local SFX pack; licensed for use in game projects.
# Shockwave: mieki256, CC0, https://opengameart.org/content/earthquake-and-open-sesame
# Short filtered quake with the supplied stone impact, edge fades and balanced gain.
# Bite: LucasDuff, CC0, https://freesound.org/people/LucasDuff/sounds/467701/
# Fall: artisticdude, CC0, https://opengameart.org/content/swishes-sound-pack
const EFFECT_FILES: Dictionary = {
	# Fantozzi, CC0: https://opengameart.org/content/fantozzis-footsteps-grasssand-stone
	# Sand recordings trimmed by their author, normalized to -24 dB RMS.
	&"sand_0": ["res://assets/audio/world/sand_step_1.wav", -8.0],
	&"sand_1": ["res://assets/audio/world/sand_step_2.wav", -8.0],
	&"sand_2": ["res://assets/audio/world/sand_step_3.wav", -8.0],
	# Calibrated against rendered playback (including mono/stereo mixing).
	# Foreground effects target -24 LUFS; footsteps target -35 in Foley.
	&"wood_gate": ["res://assets/audio/world/rabbit_gate_open.wav", 3.5],
	&"royal_gate": ["res://assets/audio/world/royal_gate_open.wav", -4.0],
	&"gate_close": ["res://assets/audio/world/gate_close.wav", -4.5],
	&"door_open": ["res://assets/audio/world/door_open.wav", 4.5],
	&"door_close": ["res://assets/audio/world/door_close.wav", 1.5],
	&"bell_crank_install": ["res://assets/audio/world/bell_crank_install.wav", -3.0],
	&"stone_break": ["res://assets/audio/world/stone_break.wav", -5.0],
	&"ground_wave": ["res://assets/audio/world/stone_shockwave.wav", -6.0],
	&"king_landing": ["res://assets/audio/world/king_landing.wav", -10.0],
	&"king_fall": ["res://assets/audio/world/king_fall.wav", -8.0],
	# Supplied TomMusic stone landing, with the original impact and cloth tail.
	&"crypt_landing": ["res://assets/audio/characters/elizabeth/elizabeth_crypt_landing.wav", -4.0],
	&"king_bite": ["res://assets/audio/world/king_monster_bite.wav", -6.5],
	&"discovery": ["res://assets/audio/world/discovery.wav", -4.0],
	&"armor": ["res://assets/audio/world/armor_rebound.wav", -3.0],
	&"swing": ["res://assets/audio/world/enemy_swing.wav", -1.0],
	# Original soft jump (MentalSanityOff, CC0, Jump Landing Sound).
	&"rabbit_jump": ["res://assets/audio/forest/jump.wav", -7.0],
	# Small object settling into grass; deliberately softer than combat effects.
	&"acorn_impact": ["res://assets/audio/forest/grass_03.ogg", -18.5],
	&"grass_0": ["res://assets/audio/forest/grass_01.ogg", -13.0],
	&"grass_1": ["res://assets/audio/forest/grass_02.ogg", -12.0],
	&"grass_2": ["res://assets/audio/forest/grass_03.ogg", -13.5],
	&"grass_3": ["res://assets/audio/forest/grass_04.ogg", -11.5],
	&"stone_0": ["res://assets/audio/world/stone_step_1.wav", 1.0],
	&"stone_1": ["res://assets/audio/world/stone_step_2.wav", 1.5],
	&"stone_2": ["res://assets/audio/world/stone_step_3.wav", 4.0],
	&"wood_0": ["res://assets/audio/world/wood_step_1.wav", 3.5],
	&"wood_1": ["res://assets/audio/world/wood_step_2.wav", 2.5],
	&"wood_2": ["res://assets/audio/world/wood_step_3.wav", -0.5]
}

var EFFECTS: Dictionary = {}

func play_effect(id: StringName, source: Node2D = null, gain: float = 0.0) -> void:
	if not EFFECTS.has(id) or get_tree().paused: return
	if is_instance_valid(source):
		if not source.is_visible_in_tree(): return
		var hero: Node = ControlScheme.player()
		if hero != null:
			var distance: float = hero.global_position.distance_to(source.global_position)
			if distance > 1200: return
			gain -= clampf(distance / 100.0 - 4.0, 0.0, 12.0)
	var voice: AudioStreamPlayer
	for candidate: AudioStreamPlayer in _effects:
		if not candidate.playing:
			voice = candidate
			break
	if voice == null:
		# Never replace an unfinished effect just to play another one.
		if _effects.size() >= 32: return
		voice = AudioStreamPlayer.new()
		voice.bus = &"Game"
		add_child(voice)
		_effects.append(voice)
	voice.stream = EFFECTS[id][0]
	voice.volume_db = float(EFFECTS[id][1]) + gain
	voice.play()
	effect_played.emit(id)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	DAMAGE = load(DAMAGE_PATH) as AudioStream
	for id: StringName in EFFECT_FILES:
		EFFECTS[id] = [load(EFFECT_FILES[id][0]) as AudioStream, EFFECT_FILES[id][1]]
	for index: int in 6:
		var voice := AudioStreamPlayer.new()
		voice.name = "Impact%d" % index
		voice.stream = DAMAGE
		voice.bus = &"Game"
		add_child(voice)
		_voices.append(voice)
	SceneFlow.loading_started.connect(func(_path: String): stop_all())

func enemy_damaged() -> void:
	if get_tree().paused or _voices.is_empty(): return
	var voice: AudioStreamPlayer
	for candidate: AudioStreamPlayer in _voices:
		if not candidate.playing:
			voice = candidate
			break
	if voice == null:
		if _voices.size() >= 24: return
		voice = AudioStreamPlayer.new()
		voice.stream = DAMAGE
		voice.bus = &"Game"
		add_child(voice)
		_voices.append(voice)
	voice.volume_db = enemy_damage_volume_db
	voice.play()
	damage_played.emit()

func stop_all() -> void:
	for voice: AudioStreamPlayer in _voices: voice.stop()
	for voice: AudioStreamPlayer in _effects: voice.stop()
