@tool
extends Node2D
## Layered delivery artwork, clipped to the existing room's visual bounds.
## This node never creates or changes collision geometry.
@export_enum("forest", "burrow", "royal", "church", "church_exterior", "church_boss", "eden", "blemios") var theme: String = "forest"
@export var bounds := Rect2(0, 0, 1280, 720)
@export var foreground_only: bool = false
@export var garden_layer_ranges: PackedVector2Array = PackedVector2Array([Vector2(-128, 1408)])
@export var forest_bank_ranges: PackedVector2Array
var _textures: Dictionary = {}
var _scroll: float = 0.0
var _blemios_view_y: float = 360.0

const LAYERS: Dictionary = {
	"forest": ["forest_background", "forest_trees"],
	"burrow": ["burrow_background"],
	"royal": ["royal_background"],
	"church": ["church_windows", "church_wall", "church_web"],
	"church_exterior": ["church_exterior"],
	"church_boss": ["church_boss", "church_web"],
	"eden": ["eden_background", "eden_wall", "eden_plants"],
	"blemios": ["blemios_open"],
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
	var center := to_local(camera.get_screen_center_position())
	var next_y := center.y if theme == "blemios" else _blemios_view_y
	if absf(center.x - _scroll) > 0.5 or absf(next_y - _blemios_view_y) > 0.5:
		_scroll = center.x
		_blemios_view_y = next_y
		queue_redraw()

func _draw() -> void:
	if _textures.is_empty(): return
	if foreground_only:
		_strip("church_web", minf(270, bounds.size.y * 0.38), 0.025, Color(1, 1, 1, 0.4), true, 1600)
		return
	match theme:
		"forest":
			_strip("forest_background", bounds.size.y, 0.06)
			_draw_forest_trees()
		"burrow", "royal":
			_strip("burrow_background" if theme == "burrow" else "royal_background", bounds.size.y, 0.02)
		"church":
			# Adjacent rooms sample the same wall and landscape in world space.
			var story_height: float = 832.0 / absf(global_scale.y)
			_strip("church_windows", story_height, 0.06)
			_strip("church_wall", story_height, 0)
		"church_exterior": _strip("church_exterior", bounds.size.y, 0.015)
		"church_boss": _strip("church_boss", bounds.size.y, 0.015)
		"blemios":
			draw_rect(bounds, Color(0.78, 0.79, 0.79))
			_strip("blemios_open", 840, 0.045, Color.WHITE, false, 0, _blemios_view_y + 384.0)
		"eden":
			_strip("eden_background", bounds.size.y, 0.055)
			for horizontal_range: Vector2 in garden_layer_ranges:
				_strip("eden_wall", 250, 0.025, Color.WHITE, false, 0, 624, horizontal_range)
				_strip("eden_plants", 116, 0.035, Color.WHITE, false, 0, 624, horizontal_range)

func _draw_forest_trees() -> void:
	var texture := _textures.get("forest_trees") as Texture2D
	if texture == null: return
	var height := bounds.size.y * 0.40
	var source := Rect2(Vector2.ZERO, texture.get_size())
	var natural_width := height * source.size.aspect()
	for bank: Vector2 in forest_bank_ranges:
		# Fit whole groups to each bank. Their trunks stay on the ground as the
		# distant backdrop scrolls independently.
		var count := maxi(1, roundi((bank.y - bank.x) / natural_width))
		var step := (bank.y - bank.x) / count
		var margin := minf(36.0, step * 0.06)
		for index: int in count:
			var x := bank.x + index * step + margin
			var rect := Rect2(x, 780.0 - height, step - 2.0 * margin, height)
			_draw_range_transition(texture, rect, source, Vector2(rect.position.x, rect.end.x), margin)

func _strip(id: String, height: float, parallax: float, tint: Color = Color.WHITE, top: bool = false, spacing: float = 0.0, baseline: float = INF, horizontal_range: Vector2 = Vector2(-INF, INF)) -> void:
	var texture: Texture2D = _textures.get(id)
	if texture == null or height <= 0: return
	var source_size := texture.get_size()
	# The stone foreground painted into these backdrops ends at the pillars.
	if id == "church_wall": source_size.y = 417
	if id == "church_boss": source_size.y = 923
	# Use the open field, stopping before the distant tree painted at the right.
	if id == "blemios_open": source_size.x = 1370
	var width: float = source_size.x * height / source_size.y
	# Blend adjacent cave panels where their painted roots and rocks meet.
	var overlap: float = height * 0.28 if id in ["burrow_background", "royal_background", "blemios_open"] else 0.0
	var step: float = maxf(width - overlap, spacing)
	var origin: float = bounds.position.x
	var scroll: float = _scroll
	if theme == "church" and id != "church_web":
		origin = to_local(Vector2.ZERO).x
		scroll -= origin
	var offset: float = fposmod(scroll * parallax, step)
	var y: float = bounds.position.y if top else bounds.end.y - height
	if is_finite(baseline): y = baseline - height
	var clip := bounds.intersection(Rect2(Vector2(maxf(bounds.position.x, horizontal_range.x), bounds.position.y),
		Vector2(minf(bounds.end.x, horizontal_range.y) - maxf(bounds.position.x, horizontal_range.x), bounds.size.y)))
	var x: float = origin - offset + floorf((clip.position.x - origin + offset - overlap) / step) * step
	while x < clip.end.x:
		var destination := Rect2(x, y, width, height)
		var clipped := destination.intersection(clip)
		if clipped.has_area():
			var source := Rect2((clipped.position - destination.position) / destination.size * source_size, clipped.size / destination.size * source_size)
			if id in ["eden_wall", "eden_plants"]:
				var fade := Vector2(horizontal_range.x if horizontal_range.x > bounds.position.x else -INF,
					horizontal_range.y if horizontal_range.y < bounds.end.x else INF)
				_draw_range_transition(texture, clipped, source, fade, 96.0)
			elif clipped.position.x < x + overlap:
				_draw_range_transition(texture, clipped, source, Vector2(x, INF), overlap)
			else:
				draw_texture_rect_region(texture, clipped, source, tint)
		x += step

func _draw_range_transition(texture: Texture2D, rect: Rect2, source: Rect2, area: Vector2, blend_width: float) -> void:
	var near_start := is_finite(area.x)
	var near_end := is_finite(area.y)
	var left: float = rect.position.x
	while left < rect.end.x:
		var right: float = rect.end.x
		if near_start and left < area.x + blend_width:
			right = minf(right, minf(left + 8.0, area.x + blend_width))
		elif near_end:
			if left < area.y - blend_width:
				right = minf(right, area.y - blend_width)
			else:
				right = minf(right, left + 8.0)
		var middle: float = (left + right) * 0.5
		var alpha: float = 1.0
		if near_start: alpha *= smoothstep(area.x, area.x + blend_width, middle)
		if near_end: alpha *= 1.0 - smoothstep(area.y - blend_width, area.y, middle)
		var factor: float = source.size.x / rect.size.x
		var strip := Rect2(left, rect.position.y, right - left, rect.size.y)
		var uv := Rect2(source.position.x + (left - rect.position.x) * factor, source.position.y, strip.size.x * factor, source.size.y)
		draw_texture_rect_region(texture, strip, uv, Color(1, 1, 1, alpha))
		left = right
