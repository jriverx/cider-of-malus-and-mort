extends "res://src/app/base/preferences.gd"
## Existing display preferences and the three independent audio buses.
var music_volume := 0.35
var ambience_volume := 0.45
var effects_volume := 0.65


func load_settings() -> void:
	super.load_settings()
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return
	music_volume = _read_volume(config, "music", 0.35)
	ambience_volume = _read_volume(config, "ambience", 0.45)
	effects_volume = _read_volume(config, "effects", 0.65)


func _read_volume(config: ConfigFile, key: String, fallback: float) -> float:
	var value: Variant = config.get_value("audio", key, fallback)
	if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
		return fallback
	var amount := float(value)
	return clampf(amount, 0.0, 1.0) if is_finite(amount) else fallback


func save_settings() -> Error:
	var config := ConfigFile.new()
	# Preserve unrelated settings used by the earlier PC/mobile branch.
	config.load(path)
	config.set_value("display", "fullscreen", fullscreen)
	config.set_value("display", "minimap", show_minimap)
	config.set_value("audio", "music", clampf(music_volume, 0.0, 1.0))
	config.set_value("audio", "ambience", clampf(ambience_volume, 0.0, 1.0))
	config.set_value("audio", "effects", clampf(effects_volume, 0.0, 1.0))
	return config.save(path)
