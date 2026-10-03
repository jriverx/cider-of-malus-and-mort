@tool
extends TextureRect
## Optional logo: assign directly here or use the existing art catalog.
@export var fallback_label := NodePath("../Label2")
func _ready() -> void:
	if texture == null:
		var sample := preload("res://src/presentation/art_library.gd").sample("ui/logo")
		if not sample.is_empty(): texture = sample.texture
	_refresh()
func _process(_delta: float) -> void:
	if Engine.is_editor_hint(): _refresh()
func _refresh() -> void:
	visible = texture != null
	var label := get_node_or_null(fallback_label)
	if label != null: label.visible = not visible
