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
var _view := Rect2()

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

# Outline in forest_trees.png pixels, between the intact trees and the
# incomplete groups painted against either edge of the source image.
const FOREST_TREE_OUTLINE := [
	Vector2(625, 0), Vector2(3820, 0), Vector2(3820, 385),
	Vector2(3807, 430), Vector2(3765, 467), Vector2(3748, 515), Vector2(3748, 805),
	Vector2(755, 805), Vector2(755, 620), Vector2(731, 558),
	Vector2(715, 516), Vector2(697, 471), Vector2(652, 433), Vector2(625, 389),
]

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
	var view := get_global_transform_with_canvas().affine_inverse() * get_viewport_rect()
	if view.is_equal_approx(_view): return
	_view = view
	var camera := get_viewport().get_camera_2d()
	if camera != null: _scroll = to_local(camera.get_screen_center_position()).x
	queue_redraw()

func _draw() -> void:
	if _textures.is_empty(): return
	if foreground_only:
		_strip("church_web", minf(270, bounds.size.y * 0.38), 0.025, Color(1, 1, 1, 0.4), true, 1600)
		return
	match theme:
		"forest":
			_draw_view_image("forest_background")
			_draw_forest_trees()
		"burrow", "royal":
			_draw_view_image("burrow_background" if theme == "burrow" else "royal_background")
		"church":
			_draw_view_image("church_windows")
			# The reference wall reaches the ground at 624 pixels of a 720px frame.
			var story_height: float = 624.0 / absf(global_scale.y)
			_strip("church_wall", story_height, 0)
		"church_exterior": _draw_view_image("church_exterior")
		"church_boss": _draw_view_image("church_boss", true, 936.0)
		"blemios": _draw_view_image("blemios_open", false)
		"eden":
			_draw_view_image("eden_background")
			for horizontal_range: Vector2 in garden_layer_ranges:
				_strip("eden_wall", 384, 0.025, Color.WHITE, false, 0, 576, horizontal_range)
				_strip("eden_plants", 116, 0.035, Color.WHITE, false, 0, 624, horizontal_range)

func _draw_view_image(id: String, clip_to_room: bool = true, source_bottom: float = INF) -> void:
	var texture := _textures.get(id) as Texture2D
	if texture == null: return
	# The demonstrations use the full 16:9 painting as one screen. Apply the
	# room mask after framing it so taller rooms cannot magnify the artwork.
	var view: Rect2 = _view if _view.has_area() else Rect2(bounds.position, get_viewport_rect().size / global_scale.abs())
	var texture_size := texture.get_size()
	var visible_area: Rect2 = view.intersection(bounds) if clip_to_room else view
	if is_finite(source_bottom):
		var artwork := Rect2(view.position, view.size * Vector2(1.0, source_bottom / texture_size.y))
		visible_area = visible_area.intersection(artwork)
	if not visible_area.has_area(): return
	var source_scale := texture_size / view.size
	var source := Rect2((visible_area.position - view.position) * source_scale, visible_area.size * source_scale)
	draw_texture_rect_region(texture, visible_area, source)

func _draw_forest_trees() -> void:
	var texture := _textures.get("forest_trees") as Texture2D
	if texture == null: return
	var height := 650.0
	var root_line := 816.0
	var source := Rect2(625, 0, 3195, 805)
	var texture_size := texture.get_size()
	var uv := PackedVector2Array()
	var outline := PackedVector2Array()
	for point: Vector2 in FOREST_TREE_OUTLINE:
		uv.append(point / texture_size)
		outline.append(point - source.position)
	var natural_width := height * source.size.aspect()
	var natural_step := natural_width + 96.0
	var colors := PackedColorArray([Color.WHITE])
	for bank: Vector2 in forest_bank_ranges:
		var count := maxi(1, roundi((bank.y - bank.x) / natural_step))
		var step := (bank.y - bank.x) / count
		var margin := minf(48.0, step * 0.06)
		var width := minf(natural_width, step - 2.0 * margin)
		var texture_scale := Vector2(width / source.size.x, height / source.size.y)
		for index: int in count:
			var x := bank.x + index * step + (step - width) * 0.5
			draw_set_transform(Vector2(x, root_line - height), 0.0, texture_scale)
			draw_polygon(outline, colors, uv, texture)
	draw_set_transform(Vector2.ZERO)

func _strip(id: String, height: float, parallax: float, tint: Color = Color.WHITE, top: bool = false, spacing: float = 0.0, baseline: float = INF, horizontal_range: Vector2 = Vector2(-INF, INF)) -> void:
	var texture: Texture2D = _textures.get(id)
	if texture == null or height <= 0: return
	var source_size := texture.get_size()
	# The architectural wall stops above the floor painted into its source.
	if id == "church_wall": source_size.y = 417
	var width: float = source_size.x * height / source_size.y
	var step: float = maxf(width, spacing)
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
	var x: float = origin - offset + floorf((clip.position.x - origin + offset) / step) * step
	while x < clip.end.x:
		var destination := Rect2(x, y, width, height)
		var clipped := destination.intersection(clip)
		if clipped.has_area():
			var source := Rect2((clipped.position - destination.position) / destination.size * source_size, clipped.size / destination.size * source_size)
			if id in ["eden_wall", "eden_plants"]:
				var fade := Vector2(horizontal_range.x if horizontal_range.x > bounds.position.x else -INF,
					horizontal_range.y if horizontal_range.y < bounds.end.x else INF)
				_draw_range_transition(texture, clipped, source, fade, 96.0)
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
