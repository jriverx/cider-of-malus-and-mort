extends RefCounted

var path := "user://settings.cfg"
var fullscreen := false
var show_minimap := true


func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(path) == OK:
		fullscreen = bool(config.get_value("display", "fullscreen", false))
		show_minimap = bool(config.get_value("display", "minimap", true))


func save_settings() -> Error:
	var config := ConfigFile.new()
	config.set_value("display", "fullscreen", fullscreen)
	config.set_value("display", "minimap", show_minimap)
	return config.save(path)


func apply_display() -> void:
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
