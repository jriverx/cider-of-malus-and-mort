extends Resource
## Only registration lives here. Room nodes own all positions and geometry.
const IDS := ["forest", "gallery", "mouse_house", "roots", "sanctuary", "neighborhood", "rabbit_house", "workshop", "statues", "king"]
@export var rooms: Dictionary[String, PackedScene] = {}

static func scene(id: String) -> PackedScene:
	var registry = load("res://scenes/world/room_registry.tres")
	return registry.rooms.get(id)

static func has_entry(id: String, entry: String) -> bool:
	if not IDS.has(id): return false
	var room := scene(id).instantiate()
	var found := false
	for marker in room.get_node("Entries").get_children():
		if marker.entry_id == entry: found = true
	room.free()
	return found
