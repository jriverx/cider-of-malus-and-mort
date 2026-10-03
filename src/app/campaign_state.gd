extends RefCounted
## Versioned, JSON-only progress. Encounters are committed only on completion.
signal changed
const VERSION := 1
var path := "user://kingdom_save.json"
var max_hearts := 3
var hearts := 3
var sword := false
var sword_damage := 1.0
var rescued := false
var briefed := false
var key := false
var upgraded := false
var statues_done := false
var completed := false
var zone := "forest"
var entry := "start"
var checkpoint := {"zone": "forest", "entry": "start"}
var collected: Dictionary = {}
var defeated_enemies: Dictionary = {}
var exploration: Dictionary = {}
var shortcuts: Dictionary = {}
var tips: Dictionary = {}
var elapsed := 0.0
var deaths := 0
var falls := 0

func snapshot() -> Dictionary:
	var result := {"version": VERSION}
	for field in fields():
		result[field] = get(field)
	return result

func fields() -> Array[String]:
	return ["max_hearts", "hearts", "sword", "sword_damage", "rescued", "briefed", "key", "upgraded", "statues_done", "completed", "zone", "entry", "checkpoint", "collected", "defeated_enemies", "exploration", "shortcuts", "tips", "elapsed", "deaths", "falls"]

func save_game() -> Error:
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(snapshot(), "\t"))
	file.flush()
	file.close()
	# Keep the previous valid save in case a write is interrupted.
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(path + ".tmp", path)

func load_game() -> bool:
	for candidate in [path, path + ".bak"]:
		if not FileAccess.file_exists(candidate):
			continue
		var data = JSON.parse_string(FileAccess.get_file_as_string(candidate))
		if not data is Dictionary or int(data.get("version", 0)) != VERSION:
			continue
		var valid := true
		for field in fields():
			if not data.has(field):
				valid = false
			elif typeof(get(field)) in [TYPE_DICTIONARY, TYPE_STRING, TYPE_BOOL] and typeof(data[field]) != typeof(get(field)):
				valid = false
			elif typeof(get(field)) in [TYPE_INT,TYPE_FLOAT] and (not typeof(data[field]) in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(data[field]))):
				valid = false
		if not valid or not data.checkpoint.has_all(["zone", "entry"]):
			continue
		var layouts = load("res://src/world/room_registry.gd")
		if not layouts.IDS.has(data.zone) or not layouts.IDS.has(data.checkpoint.zone): continue
		if not layouts.has_entry(data.zone,data.entry): continue
		if not layouts.has_entry(data.checkpoint.zone,data.checkpoint.entry): continue
		for field in fields():
			set(field, data[field])
		max_hearts = 4 if completed else 3
		hearts = clampi(hearts, 0, max_hearts)
		sword_damage = 2.0 if upgraded else 1.0
		return true
	return false

func reward(id: String) -> bool:
	if collected.has(id):
		return false
	collected[id] = true
	changed.emit()
	return true

func rest(zone_id: String, entry_id: String) -> void:
	hearts = max_hearts
	checkpoint = {"zone": zone_id, "entry": entry_id}
	zone = zone_id
	entry = entry_id
	changed.emit()
	save_game()

func fragment_count() -> int:
	var count := 0
	for id in collected:
		if String(id).begins_with("fragment_"):
			count += 1
	return count

func objective() -> String:
	if completed: return "El reino vuelve a respirar"
	if statues_done: return "Libera al Rey Conejo"
	if key: return "Abre la puerta real"
	if briefed: return "Busca la casa del Señor Conejo"
	if rescued: return "Escucha al Señor Ratón en su casa"
	if sword: return "Encuentra al Ratón entre las raíces"
	if zone == "forest": return "Sigue el sendero hacia la madriguera"
	return "Busca refugio: aún no tienes espada"
