extends "res://src/audio/level_soundscape.gd"
## The trial owns its music voice; exploration shares the delivered church loop.

@export_range(-40, 0, 0.5) var cave_volume_db: float = -3.0
@export_range(0.1, 2.0, 0.1) var cave_fade_duration: float = 0.4
@onready var _cave: AudioStreamPlayer = $CatacombAmbience
var _cave_active: bool = false
var _cave_fade: Tween

func _process(_delta: float) -> void:
	var level: Node = get_parent()
	var in_catacombs: bool = not level._flag("house_arrived") and (level.get("_crypt_fall_active") == true or level._flag("sword_lost"))
	_set_cave_ambience(in_catacombs)
	var desired: AudioStream = exploration_music
	if level._flag("house_arrived"):
		desired = underground_music
	elif level.get("_crypt_fall_active") == true or level._flag("sword_lost"):
		desired = underground_music
	var trial: Node = level.get("trial")
	if is_instance_valid(trial) and trial.active: desired = null
	var arena: Node = level.get("arena")
	if is_instance_valid(arena) and arena.active and not arena.completed:
		desired = battle_music
	if desired != _selected: _crossfade(desired)

func _set_cave_ambience(enabled: bool) -> void:
	if enabled == _cave_active: return
	_cave_active = enabled
	if is_instance_valid(_cave_fade): _cave_fade.kill()
	_cave_fade = create_tween()
	if enabled:
		if not _cave.playing:
			_cave.volume_linear = 0.0
			_cave.play()
		_cave_fade.tween_property(_cave, "volume_linear", db_to_linear(cave_volume_db), cave_fade_duration)
	else:
		_cave_fade.tween_property(_cave, "volume_linear", 0.0, cave_fade_duration)
		_cave_fade.tween_callback(_cave.stop)
