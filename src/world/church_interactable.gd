@tool
class_name ChurchInteractable
extends Node2D
## E is owned by the level coordinator, so only one nearby object reacts.
@export_enum("Objeto", "Lectura", "Mecanismo", "Puerta", "Reliquia", "Espada", "Trampilla", "Atracción", "Soporte de vigilia", "Mecanismo orientable") var kind: int = 0
@export var item_id: StringName
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var requirements: PackedStringArray = []
@export var output_item: StringName
@export var gate_paths: Array[NodePath] = []
@export var needs_light: bool = false
@export_enum("Cualquier estado", "Luz", "Oscuridad") var lighting_requirement: int = 0
@export_node_path("StaticBody2D") var structure_path: NodePath
@export_node_path("Node2D") var room_path: NodePath
@export_range(32, 160, 1) var interaction_distance: float = 96.0
@export var settings: PackedStringArray = []
@export var solution: int = 2
@export var required_progress: StringName
@export var unlock_condition: StringName
@export_multiline var locked_message: String = "La puerta sigue bloqueada."
var setting: int = 0
var completed: bool = false

func is_available() -> bool:
	var level := get_tree().current_scene if is_inside_tree() else null
	var discovered: bool = required_progress == &"" or (level != null and level.has_method("_flag") and level.call("_flag", String(required_progress)))
	return discovered and is_visible_in_tree() and (not completed or kind == 1) and (kind != 0 or is_revealed())

func is_revealed() -> bool:
	var structure := get_node_or_null(structure_path) as QuarryStructure
	return (structure == null or structure.destroyed) and has_light()

func _process(_delta: float) -> void:
	if kind == 0 and has_node("Art"): $Art.visible = not completed and is_revealed()
	if kind == 4 and has_node("Art"): $Art.visible = is_available()

func has_light() -> bool:
	var room := get_node_or_null(room_path) as RoomLightZone
	if lighting_requirement == 2: return room != null and not room.lit
	if lighting_requirement == 1 or needs_light: return room != null and room.lit
	return true

func finish() -> void:
	completed = true
	if kind in [0, 4, 5, 7]: hide()

func turn() -> bool:
	if settings.is_empty(): return false
	setting = (setting + 1) % maxi(1, settings.size())
	if has_node("Art"): $Art.rotation = (setting - 1) * 0.16
	return setting == solution
