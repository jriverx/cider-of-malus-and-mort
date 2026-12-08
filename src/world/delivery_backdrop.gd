@tool
extends Node2D
## Layered delivery artwork, clipped to the existing room's visual bounds.
## This node never creates or changes collision geometry.
@export_enum("forest", "burrow", "royal", "church", "church_exterior", "church_boss", "eden") var theme: String = "forest"
@export var bounds := Rect2(0, 0, 1280, 720)
@export var foreground_only: bool = false
@export var garden_layer_ranges: PackedVector2Array = PackedVector2Array([Vector2(-128, 1408)])
var _textures: Dictionary = {}
var _scroll: float = 0.0

const LAYERS: Dictionary = {
	"forest": ["forest_background", "forest_trees"],
	"burrow": ["burrow_background", "burrow_branches"],
	"royal": ["royal_background", "burrow_branches"],
	"church": ["church_windows", "church_wall", "church_web"],
	"church_exterior": ["church_exterior"],
	"church_boss": ["church_boss", "church_web"],
	"eden": ["eden_background", "eden_wall", "eden_plants"],
}

func _ready() -> void:
	for id: String in LAYERS.get(theme, []):
		_textures[id] = load("res://assets/delivery/environments/" + id + ".png")
	if not foreground_only and theme in ["church", "church_boss"]:
		var foreground := Node2D.new()
		foreground.set_script(get_script())
		foreground.set("theme", theme)
		foreground.set("bounds", bounds)
		foreground.set("foreground_only", true)
		foreground.z_as_relative = false
		foreground.z_index = 12
		foreground.name = "DeliveryForeground"
		add_child(foreground)
	queue_redraw()

func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_2d()
	if camera == null: return
	var next: float = to_local(camera.get_screen_center_position()).x
	if absf(next - _scroll) > 0.5:
		_scroll = next
		queue_redraw()

func _draw() -> void:
	if _textures.is_empty(): return
	if foreground_only:
		_strip("church_web", minf(270, bounds.size.y * 0.38), 0.025, Color(1, 1, 1, 0.4), true, 1600)
		return
	match theme:
		"forest":
			_strip("forest_background", bounds.size.y, 0.06)
			_strip("forest_trees", bounds.size.y * 0.40, 0.025, Color.WHITE, false, 0, 780)
		"burrow", "royal":
			_strip("burrow_background" if theme == "burrow" else "royal_background", bounds.size.y, 0.02)
			_strip("burrow_branches", bounds.size.y, 0.01, Color(1, 1, 1, 0.65))
		"church":
			_strip("church_windows", bounds.size.y, 0.06)
			_strip("church_wall", bounds.size.y, 0)
		"church_exterior": _strip("church_exterior", bounds.size.y, 0.015)
		"church_boss": _strip("church_boss", bounds.size.y, 0.015)
		"eden":
			_strip("eden_background", bounds.size.y, 0.055)
			for horizontal_range: Vector2 in garden_layer_ranges:
				_strip("eden_wall", 250, 0.025, Color.WHITE, false, 0, 624, horizontal_range)
				_strip("eden_plants", 116, 0.035, Color.WHITE, false, 0, 624, horizontal_range)

func _strip(id: String, height: float, parallax: float, tint: Color = Color.WHITE, top: bool = false, spacing: float = 0.0, baseline: float = INF, horizontal_range: Vector2 = Vector2(-INF, INF)) -> void:
	var texture: Texture2D = _textures.get(id)
	if texture == null or height <= 0: return
	var source_size := texture.get_size()
	# The stone foreground painted into these backdrops ends at the pillars.
	if id == "church_wall": source_size.y = 417
	if id == "church_boss": source_size.y = 923
	var width: float = source_size.x * height / source_size.y
	var step: float = maxf(width, spacing)
	var offset: float = fposmod(_scroll * parallax, step)
	var y: float = bounds.position.y if top else bounds.end.y - height
	if is_finite(baseline): y = baseline - height
	var clip := bounds.intersection(Rect2(Vector2(maxf(bounds.position.x, horizontal_range.x), bounds.position.y),
		Vector2(minf(bounds.end.x, horizontal_range.y) - maxf(bounds.position.x, horizontal_range.x), bounds.size.y)))
	var x: float = bounds.position.x - offset + floorf((clip.position.x - bounds.position.x + offset) / step) * step
	while x < clip.end.x:
		var destination := Rect2(x, y, width, height)
		var clipped := destination.intersection(clip)
		if clipped.has_area():
			var source := Rect2((clipped.position - destination.position) / destination.size * source_size, clipped.size / destination.size * source_size)
			draw_texture_rect_region(texture, clipped, source, tint)
		x += step
