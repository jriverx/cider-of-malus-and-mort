extends AudioStreamPlayer
## Supplied TomMusic forest recordings. Ambience follows the Game volume bus.
@export var storm_stream: AudioStream
@export var calm_stream: AudioStream
@export_range(-20, 12, 0.1) var storm_trim_db: float = 0.0
@export_range(-20, 12, 0.1) var calm_trim_db: float = 0.0
@export_range(-40, 0, 0.1) var ambience_volume_db: float = -4.0

func _ready() -> void:
	bus = &"Game"
	SaveManager.completion_changed.connect(_select_ambience)
	_select_ambience(SaveManager.is_game_completed())

func _select_ambience(completed: bool) -> void:
	var desired: AudioStream = calm_stream if completed else storm_stream
	if stream == desired and playing: return
	stop()
	stream = desired
	volume_db = ambience_volume_db + (calm_trim_db if completed else storm_trim_db)
	if stream != null: play()
