extends Node

signal settings_changed

const SETTINGS_PATH: String = "user://settings.cfg"
const WINDOW_SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080)]

var music_volume: float = 1.0
var game_volume: float = 1.0
var fullscreen: bool = false
var resolution_index: int = 0
var controller_style: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK:
		music_volume = _volume(config.get_value("audio", "music", 1.0))
		game_volume = _volume(config.get_value("audio", "game", 1.0))
		fullscreen = config.get_value("video", "fullscreen", false) == true
		var saved_index: Variant = config.get_value("video", "resolution", 0)
		if saved_index is int:
			resolution_index = clampi(saved_index, 0, WINDOW_SIZES.size() - 1)
		controller_style = clampi(int(config.get_value("controls", "icons", 0)), 0, 3)
	_apply_audio()
	_apply_video()


func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	_apply_audio()
	_save()


func set_game_volume(value: float) -> void:
	game_volume = clampf(value, 0.0, 1.0)
	_apply_audio()
	_save()

func set_controller_style(value: int) -> void:
	controller_style = clampi(value, 0, 3)
	_save()


func set_fullscreen(enabled: bool) -> void:
	fullscreen = enabled
	_apply_video()
	_save()


func set_resolution(index: int) -> void:
	resolution_index = clampi(index, 0, WINDOW_SIZES.size() - 1)
	_apply_video()
	_save()


func _volume(value: Variant) -> float:
	if value is float or value is int:
		return clampf(float(value), 0.0, 1.0)
	return 1.0


func _apply_audio() -> void:
	for entry: Array in [[&"Music", music_volume], [&"Game", game_volume]]:
		var index: int = AudioServer.get_bus_index(entry[0])
		if index < 0:
			continue
		AudioServer.set_bus_mute(index, entry[1] <= 0.0)
		AudioServer.set_bus_volume_linear(index, entry[1])


func _apply_video() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var window: Window = get_window()
	if fullscreen:
		window.mode = Window.MODE_FULLSCREEN
	else:
		window.mode = Window.MODE_WINDOWED
		window.borderless = false
		window.size = WINDOW_SIZES[resolution_index]
		var usable: Rect2i = DisplayServer.screen_get_usable_rect(window.current_screen)
		window.position = usable.position + (usable.size - window.size) / 2


func _save() -> void:
	var config := ConfigFile.new()
	config.set_value("audio", "music", music_volume)
	config.set_value("audio", "game", game_volume)
	config.set_value("video", "fullscreen", fullscreen)
	config.set_value("video", "resolution", resolution_index)
	config.set_value("controls", "icons", controller_style)
	var error: Error = config.save(SETTINGS_PATH)
	if error != OK:
		push_warning("No se pudieron guardar las opciones: %s" % error_string(error))
	settings_changed.emit()
