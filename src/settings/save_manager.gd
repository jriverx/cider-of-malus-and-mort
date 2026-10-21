extends Node

signal save_changed

const DEFAULT_LEVEL: String = "res://scenes/levels/rabbit_burrow.tscn"
const CHECKPOINTS: Array[StringName] = [&"house", &"key_refuge", &"statue_hall", &"king_arena"]
const PROGRESS_KEYS: Array[StringName] = [&"spoken_to_rabbit", &"has_royal_key", &"guardians_cleared"]

var storage_path: String = "user://save_game.cfg"
var _record: Dictionary = {}

func _ready() -> void:
	load_game()

func has_save() -> bool:
	return not _record.is_empty()

func snapshot() -> Dictionary:
	return _record.duplicate(true)

func level_path() -> String:
	return str(_record.get("level", DEFAULT_LEVEL))

func load_game() -> void:
	_record.clear()
	var config := ConfigFile.new()
	if config.load(storage_path) != OK:
		return
	var data: Variant = config.get_value("game", "snapshot", {})
	if not data is Dictionary or data.get("version") != 1:
		return
	if data.get("level") != DEFAULT_LEVEL or not StringName(data.get("checkpoint", "")) in CHECKPOINTS:
		return
	if not data.get("hearts") is int or data.hearts < 1 or not data.get("charges") is int or data.charges < 0:
		return
	if not data.get("progress") is Dictionary:
		return
	for key: StringName in PROGRESS_KEYS:
		if not data.progress.get(key, false) is bool:
			return
	_record = data.duplicate(true)

func reach_checkpoint(checkpoint: StringName, player: Elizabeth, progress: Dictionary) -> bool:
	if player.dead or not checkpoint in CHECKPOINTS:
		return false
	if has_save() and CHECKPOINTS.find(checkpoint) <= CHECKPOINTS.find(StringName(_record.checkpoint)):
		return false
	return _write({"version": 1, "level": DEFAULT_LEVEL, "checkpoint": str(checkpoint),
		"hearts": player.current_hearts, "charges": player.current_healing_charges,
		"progress": _merge_progress(progress)})

func update_progress(progress: Dictionary) -> void:
	if not has_save():
		return
	var next: Dictionary = snapshot()
	next.progress = _merge_progress(progress)
	if next != _record:
		_write(next)

func _merge_progress(progress: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	var previous: Dictionary = _record.get("progress", {})
	for key: StringName in PROGRESS_KEYS:
		result[key] = previous.get(key, false) == true or progress.get(key, false) == true
	return result

func _write(data: Dictionary) -> bool:
	var config := ConfigFile.new()
	config.set_value("game", "snapshot", data)
	var temporary: String = storage_path + ".tmp"
	var error: Error = config.save(temporary)
	if error == OK:
		error = DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary), ProjectSettings.globalize_path(storage_path))
	if error != OK:
		push_error("No se pudo guardar la partida: " + error_string(error))
		return false
	_record = data.duplicate(true)
	save_changed.emit()
	return true

func clear_game() -> bool:
	if FileAccess.file_exists(storage_path):
		var error: Error = DirAccess.remove_absolute(ProjectSettings.globalize_path(storage_path))
		if error != OK:
			return false
	if FileAccess.file_exists(storage_path + ".tmp"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(storage_path + ".tmp"))
	_record.clear()
	save_changed.emit()
	return true
