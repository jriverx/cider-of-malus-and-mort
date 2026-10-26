extends Node

signal save_changed
signal save_started
signal save_finished(success: bool)

const DEFAULT_LEVEL: String = "res://scenes/levels/rabbit_burrow.tscn"
const SAVE_VERSION: int = 5
const CHECKPOINTS: Array[StringName] = [&"forest_start", &"roots_clear", &"lake_clear", &"canopy_clear", &"burrow_tree", &"burrow_arrival", &"rabbit_sword", &"carrots_found", &"rabbit_return", &"royal_entry", &"mouse_house", &"mouse_reward", &"guardian_entry", &"king_entry", &"king_defeated", &"burrow_completed"]
const PROGRESS_KEYS: Array[StringName] = [&"walk", &"crouch", &"jump", &"swim", &"dash", &"completed", &"queued_1", &"queued_2", &"queued_3", &"queued_4", &"queued_5", &"queued_6", &"seen_1", &"seen_2", &"seen_3", &"seen_4", &"seen_5", &"seen_6", &"sword", &"quest_accepted", &"carrots", &"quest_completed", &"gate_open", &"rabbits_thought", &"attack_lesson", &"heal_lesson"]
const RABBIT_IDS: Array[StringName] = [&"upper_1", &"upper_2", &"middle_1", &"middle_2", &"lower_1", &"lower_2", &"lower_3", &"lower_4"]
const ROYAL_PROGRESS_KEYS: Array[StringName] = [&"royal_entered", &"mouse_met", &"mouse_accepted", &"tool_crank", &"tool_stone", &"sword_upgrade", &"guardian_1", &"guardian_2", &"guardian_3", &"guardian_4", &"paper_1", &"paper_2", &"paper_3", &"paper_4", &"mouse_note", &"king_defeated", &"double_jump", &"level_completed", &"guardians_known", &"king_intro_seen", &"mouse_introduced"]

var storage_path: String = "user://save_game.cfg"
var _record: Dictionary = {}
var notice_shown: bool = false

func begin_level_visit() -> void:
	notice_shown = false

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
	if not data is Dictionary or data.get("version") not in [2, 3, 4, SAVE_VERSION]:
		return
	if data.get("level") != DEFAULT_LEVEL or not StringName(data.get("checkpoint", "")) in CHECKPOINTS:
		return
	if not data.get("hearts") is int or data.hearts < 1 or not data.get("charges") is int or data.charges < 0:
		return
	if not data.get("progress") is Dictionary:
		return
	for key: StringName in PROGRESS_KEYS + ROYAL_PROGRESS_KEYS:
		if not data.progress.get(key, false) is bool:
			return
	if data.progress.get("mouse_route", "pending") not in ["pending", "helped", "abandoned"]:
		return
	var defeated: Variant = data.get("defeated_rabbits", [])
	if not defeated is Array:
		return
	for id: Variant in defeated:
		if not id is String and not id is StringName:
			return
		if not StringName(id) in RABBIT_IDS:
			return
	# Forest and rabbit-quest snapshots retain their exact resources and point.
	if data.version < 5:
		data.progress[&"guardians_known"] = data.progress.get("mouse_accepted", false) or CHECKPOINTS.find(StringName(data.checkpoint)) >= CHECKPOINTS.find(&"guardian_entry")
		for index: int in 4:
			if data.progress.get("guardian_%d" % (index + 1), false): data.progress[&"guardians_known"] = true
		data.progress[&"king_intro_seen"] = CHECKPOINTS.find(StringName(data.checkpoint)) >= CHECKPOINTS.find(&"king_entry")
	data.version = SAVE_VERSION
	data.defeated_rabbits = defeated.duplicate()
	_record = data.duplicate(true)

func reach_checkpoint(checkpoint: StringName, player: Elizabeth, progress: Dictionary, defeated_rabbits: Array[StringName] = []) -> bool:
	if player.dead or not checkpoint in CHECKPOINTS:
		return false
	if has_save() and CHECKPOINTS.find(checkpoint) <= CHECKPOINTS.find(StringName(_record.checkpoint)):
		return false
	return _write({"version": SAVE_VERSION, "level": DEFAULT_LEVEL, "checkpoint": str(checkpoint),
		"hearts": player.current_hearts, "charges": player.current_healing_charges,
		"progress": _merge_progress(progress), "defeated_rabbits": defeated_rabbits.duplicate()})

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
	for key: StringName in PROGRESS_KEYS + ROYAL_PROGRESS_KEYS:
		result[key] = previous.get(key, false) == true or progress.get(key, false) == true
	var route: String = str(previous.get("mouse_route", "pending"))
	var requested: String = str(progress.get("mouse_route", "pending"))
	result["mouse_route"] = route if route != "pending" else (requested if requested in ["helped", "abandoned"] else "pending")
	return result

func _write(data: Dictionary) -> bool:
	save_started.emit()
	var config := ConfigFile.new()
	config.set_value("game", "snapshot", data)
	var temporary: String = storage_path + ".tmp"
	var error: Error = config.save(temporary)
	if error == OK:
		error = DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary), ProjectSettings.globalize_path(storage_path))
	if error != OK:
		push_warning("No se pudo guardar la partida: " + error_string(error))
		save_finished.emit(false)
		return false
	_record = data.duplicate(true)
	save_changed.emit()
	save_finished.emit(true)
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
