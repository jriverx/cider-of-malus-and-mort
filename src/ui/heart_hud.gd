@tool
class_name HeartHUD
extends HBoxContainer
## Corazones enteros. Las ilustraciones son texturas PNG sustituibles.

@export var full_heart_texture: Texture2D:
	set(value):
		full_heart_texture = value
		_refresh()
@export var empty_heart_texture: Texture2D:
	set(value):
		empty_heart_texture = value
		_refresh()
@export_range(8, 96, 1) var heart_size: float = 32.0:
	set(value):
		heart_size = value
		_refresh()
@export_range(0, 32, 1) var heart_spacing: int = 6:
	set(value):
		heart_spacing = value
		_refresh()

var _current_health: int = 3
var _maximum_health: int = 3


func _ready() -> void:
	_refresh()


func set_health(current: int, maximum: int) -> void:
	_maximum_health = maxi(1, maximum)
	_current_health = clampi(current, 0, _maximum_health)
	_refresh()


func _refresh() -> void:
	if not is_inside_tree():
		return
	add_theme_constant_override("separation", heart_spacing)
	var hearts: Array[TextureRect] = []
	for child: Node in get_children():
		if child is TextureRect:
			hearts.append(child)
	while hearts.size() > _maximum_health:
		var unused: TextureRect = hearts.pop_back()
		remove_child(unused)
		unused.queue_free()
	while hearts.size() < _maximum_health:
		var heart = TextureRect.new()
		heart.name = "Heart%d" % (hearts.size() + 1)
		add_child(heart)
		hearts.append(heart)
	for i in range(hearts.size()):
		var heart: TextureRect = hearts[i]
		heart.custom_minimum_size = Vector2.ONE * heart_size
		heart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		heart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		heart.mouse_filter = Control.MOUSE_FILTER_IGNORE
		heart.texture = full_heart_texture if i < _current_health else empty_heart_texture
