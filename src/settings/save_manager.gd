extends Node

signal save_changed
signal save_started
signal save_finished(success: bool)
signal completion_changed(completed: bool)

const COMPLETION_LEVELS: Array[StringName] = [&"burrow", &"blemios", &"church", &"eden"]
var completion_storage_path: String = "user://completion.cfg"
var _completed_levels: Array[StringName] = []

const DEFAULT_LEVEL: String = "res://scenes/levels/rabbit_burrow.tscn"
const SAVE_VERSION: int = 14
const EDEN_CHECKPOINTS: Array[StringName] = [&"eden_start", &"eden_plate", &"eden_rope", &"eden_final_gate", &"eden_guardians_entry", &"eden_guardians_defeated", &"eden_dark_lord_defeated", &"eden_completed"]
const EDEN_PROGRESS_KEYS: Array[StringName] = [&"guardians_defeated", &"dark_lord_defeated", &"apple_collected", &"ending_seen", &"completed", &"plate_pressed", &"support_cut", &"statue_left", &"statue_right", &"relic_awakened", &"arrival_seen", &"final_door_seen", &"relic_noticed", &"boss_intro_seen", &"rope_noticed"]
const CHURCH_LEVEL: String = "res://scenes/levels/church.tscn"
const EDEN_LEVEL: String = "res://scenes/levels/eden_garden.tscn"
const CHURCH_CHECKPOINTS: Array[StringName] = [&"church_start", &"crypt_landing", &"sword_recovered", &"trial_cleared", &"house_arrival", &"final_door", &"spider_entry", &"spider_defeated", &"church_completed"]
const BLEMIOS_LEVEL: String = "res://scenes/levels/blemios_kingdom.tscn"
const BLEMIOS_CHECKPOINTS: Array[StringName] = [&"quarry_start", &"mole_refuge", &"impact_learned", &"ascent_clear", &"great_blemio_entry", &"great_blemio_defeated", &"quarry_completed"]
const BLEMIOS_ENEMY_IDS: Array[StringName] = [&"bridge_patrol", &"return_thrower", &"ascent_spitter", &"ridge_patrol", &"lower_patrol", &"ridge_warrior", &"approach_patrol", &"approach_spitter"]
const BLEMIOS_PROGRESS_KEYS: Array[StringName] = [&"mole_met", &"quest_accepted", &"mechanism_left", &"mechanism_right", &"ground_pound", &"double_jump_lesson", &"impact_lesson", &"bridge_broken", &"cave_floor_broken", &"ladder_unlocked", &"ridge_floor_broken", &"paper_1", &"paper_2", &"paper_3", &"paper_4", &"thought_1", &"thought_2", &"thought_3", &"thought_4", &"thought_5", &"thought_6", &"boss_defeated", &"poison", &"heart_five", &"level_completed"]
const CHECKPOINTS: Array[StringName] = [&"forest_start", &"roots_clear", &"lake_clear", &"canopy_clear", &"burrow_tree", &"burrow_arrival", &"rabbit_sword", &"carrots_found", &"rabbit_return", &"royal_entry", &"mouse_house", &"mouse_reward", &"guardian_entry", &"king_entry", &"king_defeated", &"burrow_completed"]
const PROGRESS_KEYS: Array[StringName] = [&"walk", &"crouch", &"jump", &"swim", &"dash", &"completed", &"queued_1", &"queued_2", &"queued_3", &"queued_4", &"queued_5", &"queued_6", &"seen_1", &"seen_2", &"seen_3", &"seen_4", &"seen_5", &"seen_6", &"sword", &"quest_accepted", &"carrots", &"quest_completed", &"gate_open", &"rabbits_thought", &"attack_lesson", &"heal_lesson", &"ladder_lesson"]
const RABBIT_IDS: Array[StringName] = [&"upper_1", &"upper_2", &"middle_1", &"middle_2", &"lower_1", &"lower_2", &"lower_3", &"lower_4"]
const ROYAL_PROGRESS_KEYS: Array[StringName] = [&"royal_entered", &"mouse_met", &"mouse_accepted", &"tool_crank", &"tool_stone", &"sword_upgrade", &"guardian_1", &"guardian_2", &"guardian_3", &"guardian_4", &"paper_1", &"paper_2", &"paper_3", &"paper_4", &"mouse_note", &"king_defeated", &"double_jump", &"level_completed", &"guardians_known", &"king_intro_seen", &"mouse_introduced"]

var storage_path: String = "user://save_game.cfg"
var _record: Dictionary = {}
var notice_shown: bool = false
var _pending_entry: Dictionary = {}
var _tutorials_seen: Array[StringName] = []

func tutorial_seen(id: StringName) -> bool:
	return id in _tutorials_seen

func mark_tutorial_seen(id: StringName) -> void:
	if id in _tutorials_seen: return
	_tutorials_seen.append(id)
	# UI learning does not move the checkpoint or replace its saved resources.
	if has_save(): _write(snapshot())

func begin_level_visit() -> void:
	notice_shown = false

func _ready() -> void:
	load_completion()
	load_game()

func load_completion() -> void:
	_completed_levels.clear()
	var config := ConfigFile.new()
	if config.load(completion_storage_path) != OK: return
	var levels: Variant = config.get_value("completion", "levels", [])
	if not levels is Array: return
	for id: StringName in COMPLETION_LEVELS:
		if id in levels: _completed_levels.append(id)

func is_game_completed() -> bool:
	# The Eden ending finishes this playthrough, even when entered directly
	# from level selection without completion records for the earlier chapters.
	return &"eden" in _completed_levels

func mark_level_completed(id: StringName) -> bool:
	if id not in COMPLETION_LEVELS: return false
	if id in _completed_levels: return true
	var levels: Array[StringName] = _completed_levels.duplicate()
	levels.append(id)
	var config := ConfigFile.new()
	config.set_value("completion", "levels", levels)
	var temporary: String = completion_storage_path + ".tmp"
	var error: Error = config.save(temporary)
	if error == OK:
		error = DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary), ProjectSettings.globalize_path(completion_storage_path))
	if error != OK:
		push_warning("No se pudo registrar el nivel completado: " + error_string(error))
		return false
	_completed_levels = levels
	completion_changed.emit(is_game_completed())
	return true

func _recognize_completed_save() -> void:
	# Only explicit endings count. Starting a later level proves no earlier win.
	match _record.get("level", ""):
		DEFAULT_LEVEL:
			if _record.progress.get("level_completed", false) or _record.checkpoint == "burrow_completed": mark_level_completed(&"burrow")
		BLEMIOS_LEVEL:
			if _record.progress.get("level_completed", false) or _record.checkpoint == "quarry_completed": mark_level_completed(&"blemios")
		CHURCH_LEVEL:
			if _record.progress.get("completed", false) or _record.checkpoint == "church_completed": mark_level_completed(&"church")
		EDEN_LEVEL:
			if _record.progress.get("completed", false) or _record.checkpoint == "eden_completed": mark_level_completed(&"eden")

func has_save() -> bool:
	return not _record.is_empty()

func snapshot() -> Dictionary:
	return _record.duplicate(true)

func level_path() -> String:
	return str(_record.get("level", DEFAULT_LEVEL))

func load_game() -> void:
	_record.clear()
	_tutorials_seen.clear()
	var config := ConfigFile.new()
	if config.load(storage_path) != OK:
		return
	var data: Variant = config.get_value("game", "snapshot", {})
	if not data is Dictionary or data.get("version") not in [2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, SAVE_VERSION]:
		return
	if data.get("level") not in [DEFAULT_LEVEL, BLEMIOS_LEVEL, CHURCH_LEVEL, EDEN_LEVEL] or not StringName(data.get("checkpoint", "")) in checkpoints_for(str(data.get("level"))):
		return
	if not data.get("hearts") is int or data.hearts < 1 or not data.get("charges") is int or data.charges < 0:
		return
	if not data.get("progress") is Dictionary:
		return
	if data.level == CHURCH_LEVEL:
		for key: Variant in data.progress:
			if key == "room_lights":
				if not data.progress[key] is Dictionary: return
				for state: Variant in data.progress[key].values():
					if not state is bool: return
			elif not data.progress[key] is bool: return
	for key: StringName in progress_keys_for(str(data.level)):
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
	if data.version < 5 and data.level == DEFAULT_LEVEL:
		data.progress[&"guardians_known"] = data.progress.get("mouse_accepted", false) or CHECKPOINTS.find(StringName(data.checkpoint)) >= CHECKPOINTS.find(&"guardian_entry")
		for index: int in 4:
			if data.progress.get("guardian_%d" % (index + 1), false): data.progress[&"guardians_known"] = true
		data.progress[&"king_intro_seen"] = CHECKPOINTS.find(StringName(data.checkpoint)) >= CHECKPOINTS.find(&"king_entry")
	if data.version < 6:
		data.abilities = _legacy_abilities(data)
	elif not _valid_abilities(data.get("abilities",null)):
		return
	# Victory includes both rewards, also for older snapshots that omitted them.
	# Restore capacity before current health is applied; never refill saved lives.
	if data.level == BLEMIOS_LEVEL and data.progress.get("boss_defeated",false):
		data.progress[&"heart_five"] = true
		data.progress[&"poison"] = true
		data.abilities.maximum_hearts = 5
		data.abilities.poison = true
	if data.version < 8:
		if data.level == DEFAULT_LEVEL:
			data.progress[&"ladder_lesson"] = data.progress.get("sword",false) or CHECKPOINTS.find(StringName(data.checkpoint)) >= CHECKPOINTS.find(&"rabbit_sword")
		elif BLEMIOS_CHECKPOINTS.find(StringName(data.checkpoint)) >= BLEMIOS_CHECKPOINTS.find(&"mole_refuge"):
			data.progress[&"double_jump_lesson"] = true
	var defeated_enemies: Variant = data.get("defeated_enemies", [])
	if not defeated_enemies is Array: return
	for id: Variant in defeated_enemies:
		if not id is String and not id is StringName: return
		if data.level != BLEMIOS_LEVEL or not StringName(id) in BLEMIOS_ENEMY_IDS: return
	if data.version < 10 and data.level == CHURCH_LEVEL:
		_migrate_church_puzzles(data)
	if data.version < 11 and data.level == CHURCH_LEVEL:
		_migrate_church_wings(data)
	if data.version < 12 and data.level == CHURCH_LEVEL:
		var started := false
		for key: String in ["puzzle_1_completed", "puzzle_2_completed", "puzzle_3_completed", "puzzle_4_completed", "has_bell_crank", "light_owned", "door_WestEntry", "door_EastEntry", "door_SacristyDoor", "door_courtyard_exit", "boss_intro_seen", "boss_defeated"]:
			started = started or data.progress.get(key, false) == true
		data.progress["garden_gate_examined"] = started
		# Blackouts are temporary effects, not an indefinitely saved room state.
		data.progress["room_lights"] = {}
		var lessons: Array = data.get("tutorials_seen", []).duplicate()
		lessons.erase(&"room_light"); lessons.erase(&"church_relic")
		data["tutorials_seen"] = lessons
	if data.version < 14 and data.level == EDEN_LEVEL and data.checkpoint != "eden_start":
		# Old arena/victory snapshots bypass the newly built approach and retain
		# their exact checkpoint resources. No former boss must be fought again.
		for key: String in ["plate_pressed", "support_cut", "statue_left", "statue_right", "relic_awakened", "arrival_seen", "final_door_seen", "relic_noticed", "boss_intro_seen"]:
			data.progress[key] = true
	data.version = SAVE_VERSION
	# The mouse's delivery is mandatory now. Keep old files readable, but an
	# abandoned optional route no longer hides the resident or the tools.
	if data.level == DEFAULT_LEVEL:
		data.progress["mouse_route"] = "helped" if data.progress.get("sword_upgrade", false) else "pending"
	data.defeated_rabbits = defeated.duplicate()
	data.defeated_enemies = defeated_enemies.duplicate()
	var seen: Variant = data.get("tutorials_seen", [])
	if seen is Array:
		for id: Variant in seen:
			if id is String or id is StringName: _tutorials_seen.append(StringName(id))
	_record = data.duplicate(true)
	_recognize_completed_save()

func _migrate_church_wings(data: Dictionary) -> void:
	# Mechanism identities stay stable although their order has changed.
	# Never replace the checkpoint's recorded health, charges or combat upgrades.
	var state: Dictionary = data.progress
	var complete := true
	for id: int in range(1, 5):
		complete = complete and state.get("puzzle_%d_completed" % id, false) == true
	complete = complete or CHURCH_CHECKPOINTS.find(StringName(data.checkpoint)) >= CHURCH_CHECKPOINTS.find(&"final_door") or state.get("boss_defeated", false)
	if complete:
		for key: String in ["puzzle_1_completed", "puzzle_2_completed", "puzzle_3_completed", "puzzle_4_completed", "has_bell_crank", "bell_crank_installed", "bell_sequence_ready", "bell_stair_released", "light_owned"]:
			state[key] = true
	else:
		state["puzzle_1_completed"] = false
		state["courtyard_exit_unlocked"] = false
		state["door_courtyard_exit"] = false
		state["door_apse_lock"] = false
		state["light_owned"] = state.get("light_owned", false) and state.get("puzzle_4_completed", false)
		state["bell_stair_released"] = state.get("bell_access_unlocked", false) and state.get("puzzle_2_completed", false) and state.get("puzzle_3_completed", false)
		if not state["light_owned"]:
			var lights: Dictionary = state.get("room_lights", {}).duplicate()
			for room: String in ["NaveRear", "Mechanism", "Archive"]: lights[room] = true
			state["room_lights"] = lights
			var seen: Array = data.get("tutorials_seen", []).duplicate()
			seen.erase(&"room_light"); seen.erase(&"church_relic")
			data["tutorials_seen"] = seen
	var both: bool = state.get("puzzle_2_completed", false) and state.get("puzzle_3_completed", false)
	state["archive_door_unlocked"] = both
	state["sacristy_door_unlocked"] = true
	state["bell_access_unlocked"] = both
	state["courtyard_exit_unlocked"] = complete
	if not both: state["door_ArchiveDoor"] = false
	data.abilities["room_light"] = state["light_owned"]

func _migrate_church_puzzles(data: Dictionary) -> void:
	# Only the house puzzle block changed; keep resources, abilities and completed
	# catacomb/boss encounters. Old house checkpoints use the safe arrival marker.
	var old_progress: Dictionary = data.progress
	var retained: Dictionary = {}
	for key: String in ["sword_lost", "sword_recovered", "trial_intro", "trial_cleared", "house_arrived", "light_owned", "attraction", "broken_relic_slab", "entry_ladder", "hollow_ground_heard", "boss_intro_seen", "boss_defeated", "completed"]:
		if old_progress.has(key): retained[key] = old_progress[key]
	var point := CHURCH_CHECKPOINTS.find(StringName(data.checkpoint))
	if point >= CHURCH_CHECKPOINTS.find(&"spider_entry") or old_progress.get("boss_defeated", false):
		for key: String in ["puzzle_1_completed", "puzzle_2_completed", "puzzle_3_completed", "puzzle_4_completed", "has_bell_crank", "bell_crank_installed", "bell_sequence_ready", "archive_door_unlocked", "sacristy_door_unlocked", "bell_access_unlocked", "courtyard_exit_unlocked", "door_ArchiveDoor", "door_SacristyDoor", "door_courtyard_exit", "door_apse_lock", "house_arrived"]:
			retained[key] = true
	elif point >= CHURCH_CHECKPOINTS.find(&"house_arrival"):
		data.checkpoint = "house_arrival"
		retained["house_arrived"] = true
	data.progress = retained

func reach_checkpoint(checkpoint: StringName, player: Elizabeth, progress: Dictionary, defeated_rabbits: Array[StringName] = [], level: String = DEFAULT_LEVEL, defeated_enemies: Array[StringName] = []) -> bool:
	var points: Array[StringName] = checkpoints_for(level)
	if player.dead or not checkpoint in points: return false
	if has_save() and _record.level == level and points.find(checkpoint) <= points.find(StringName(_record.checkpoint)): return false
	return _write({"version": SAVE_VERSION, "level": level, "checkpoint": str(checkpoint),
		"hearts": player.current_hearts, "charges": player.current_healing_charges,
		"progress": _merge_progress(progress,level), "defeated_rabbits": defeated_rabbits.duplicate(),
		"defeated_enemies": _merge_enemy_defeats(defeated_enemies,level),
		"abilities": capture_abilities(player)})

func update_progress(progress: Dictionary, level: String = "", defeated_enemies: Array[StringName] = []) -> void:
	if not has_save(): return
	if not level.is_empty() and _record.level != level: return
	var next: Dictionary = snapshot()
	next.progress = _merge_progress(progress,str(next.level))
	next.defeated_enemies = _merge_enemy_defeats(defeated_enemies,str(next.level))
	if next != _record: _write(next)

func _merge_enemy_defeats(ids: Array[StringName], level: String) -> Array[StringName]:
	var result: Array[StringName] = []
	if level != BLEMIOS_LEVEL: return result
	var previous: Array = _record.get("defeated_enemies",[]) if _record.get("level","") == level else []
	for id: StringName in BLEMIOS_ENEMY_IDS:
		if previous.has(id) or ids.has(id): result.append(id)
	return result

func _merge_progress(progress: Dictionary, level: String = DEFAULT_LEVEL) -> Dictionary:
	var result: Dictionary = {}
	var previous: Dictionary = _record.get("progress", {}) if _record.get("level",DEFAULT_LEVEL) == level else {}
	if level == CHURCH_LEVEL:
		result = previous.duplicate(true)
		for key: Variant in progress:
			if key == "room_lights": result[key] = progress[key].duplicate()
			elif progress[key] is bool: result[key] = previous.get(key, false) or progress[key]
		return result
	for key: StringName in progress_keys_for(level):
		result[key] = previous.get(key,false) == true or progress.get(key,false) == true
	if level == DEFAULT_LEVEL:
		result["mouse_route"] = "helped" if result.get("sword_upgrade", false) else "pending"
	return result

func _write(data: Dictionary) -> bool:
	data["tutorials_seen"] = _tutorials_seen.duplicate()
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
	# Both records belong to this playthrough. Stage their removal together so
	# a failure leaves the current save and its menu presentation available.
	var staged: Array[String] = []
	for path: String in [storage_path, completion_storage_path, storage_path + ".tmp", completion_storage_path + ".tmp"]:
		if not FileAccess.file_exists(path): continue
		var absolute: String = ProjectSettings.globalize_path(path)
		var error: Error = ERR_ALREADY_EXISTS if FileAccess.file_exists(absolute + ".reset") else DirAccess.rename_absolute(absolute, absolute + ".reset")
		if error != OK:
			for previous: String in staged:
				DirAccess.rename_absolute(previous + ".reset", previous)
			return false
		staged.append(absolute)
	for path: String in staged:
		var error: Error = DirAccess.remove_absolute(path + ".reset")
		if error != OK:
			push_warning("No se pudo eliminar el respaldo de la partida anterior: " + error_string(error))
	_record.clear()
	_pending_entry.clear()
	_tutorials_seen.clear()
	_completed_levels.clear()
	notice_shown = false
	completion_changed.emit(false)
	save_changed.emit()
	return true
func checkpoints_for(level: String) -> Array[StringName]:
	if level == EDEN_LEVEL: return EDEN_CHECKPOINTS
	if level == CHURCH_LEVEL: return CHURCH_CHECKPOINTS
	return BLEMIOS_CHECKPOINTS if level == BLEMIOS_LEVEL else CHECKPOINTS

func progress_keys_for(level: String) -> Array[StringName]:
	if level == EDEN_LEVEL: return EDEN_PROGRESS_KEYS
	if level == CHURCH_LEVEL: return []
	return BLEMIOS_PROGRESS_KEYS if level == BLEMIOS_LEVEL else PROGRESS_KEYS+ROYAL_PROGRESS_KEYS

func capture_abilities(player: Elizabeth) -> Dictionary:
	return {"maximum_hearts":player.maximum_hearts,"sword_damage":player.sword_damage,
		"double_jump":player.maximum_air_jumps > 0,"ground_pound":player.can_ground_pound,
		"poison":player.can_poison,"attracts_healing":player.attracts_healing,
		"room_light":player.room_light != null and player.room_light.enabled}

func restore_abilities(player: Elizabeth, data: Dictionary) -> void:
	var abilities: Dictionary = data.get("abilities",_legacy_abilities(data))
	player.maximum_hearts = int(abilities.get("maximum_hearts",4))
	player.maximum_air_jumps = 1 if abilities.get("double_jump",true) else 0
	player.sword_damage = int(abilities.get("sword_damage",1))
	player.can_ground_pound = abilities.get("ground_pound",false)
	player.can_poison = abilities.get("poison",false)
	# Older church snapshots may record the pickup only in their progress flags.
	# Promote that earned ability before transferring to the next level.
	player.attracts_healing = abilities.get("attracts_healing", false) or (data.get("level", "") == CHURCH_LEVEL and data.get("progress", {}).get("attraction", false))
	if player.room_light != null: player.room_light.enabled = abilities.get("room_light", false)

func _legacy_abilities(data: Dictionary) -> Dictionary:
	var flags: Dictionary = data.get("progress",{})
	return {"maximum_hearts":maxi(int(data.get("hearts",3)),4 if flags.get("double_jump",false) else 3),
		"sword_damage":2 if flags.get("sword_upgrade",false) else 1,"double_jump":flags.get("double_jump",false),
		"ground_pound":false,"poison":false}

func _valid_abilities(value: Variant) -> bool:
	if not value is Dictionary: return false
	if not value.get("maximum_hearts") is int or value.maximum_hearts < 1 or value.maximum_hearts > 6: return false
	if not value.get("sword_damage") is int or value.sword_damage < 1: return false
	for key: String in ["double_jump","ground_pound","poison"]:
		if not value.get(key) is bool: return false
	for key: String in ["attracts_healing", "room_light"]:
		if value.has(key) and not value[key] is bool: return false
	return true

func update_church_progress(player: Elizabeth, progress: Dictionary) -> void:
	if not has_save() or level_path() != CHURCH_LEVEL: return
	var next := snapshot()
	next.progress = _merge_progress(progress, CHURCH_LEVEL)
	next.abilities = capture_abilities(player)
	if next != _record: _write(next)

func prepare_level_transfer(level: String, player: Elizabeth) -> bool:
	if level not in [BLEMIOS_LEVEL, CHURCH_LEVEL, EDEN_LEVEL] or player.dead: return false
	var checkpoint: String = "eden_start" if level == EDEN_LEVEL else ("church_start" if level == CHURCH_LEVEL else "quarry_start")
	_pending_entry = {"version":SAVE_VERSION,"level":level,"checkpoint":checkpoint,
		"hearts":player.current_hearts,"charges":player.current_healing_charges,
		"progress":{},"defeated_rabbits":[],"defeated_enemies":[],"abilities":capture_abilities(player)}
	notice_shown = true
	return _write(_pending_entry)

func take_pending_entry(level: String) -> Dictionary:
	if _pending_entry.get("level","") != level: return {}
	var result: Dictionary = _pending_entry.duplicate(true)
	_pending_entry.clear()
	return result
