@tool
extends Node2D
## A rigid leaf rotating around its vertical hinge, with a narrow painted rim.
## A closed door crosses the corridor in depth, so the player sees its edge.
@export_range(0.0, 70.0, 0.1) var opening_angle: float = 0.0:
	set(value):
		opening_angle = value
		if is_node_ready(): _project_leaf()
@export var leaf_width: float = 112.0
@export var leaf_height: float = 208.0
@export var leaf_thickness: float = 20.0
## Silhouette of the existing leaf texture, in normalized face coordinates.
@export var leaf_outline := PackedVector2Array([
	Vector2(0.982063, 0.948775), Vector2(0.977578, 0.322940),
	Vector2(0.892377, 0.211581), Vector2(0.793722, 0.131403),
	Vector2(0.645740, 0.055679), Vector2(0.502242, 0.008909),
	Vector2(0.381166, 0.040089), Vector2(0.237668, 0.104677),
	Vector2(0.112108, 0.198218), Vector2(0.040359, 0.282851),
	Vector2(0.013453, 0.360802), Vector2(0.008969, 0.975501),
	Vector2(0.022422, 0.991091), Vector2(0.058296, 0.993318),
	Vector2(0.955157, 0.993318), Vector2(0.982063, 0.984410)])

func _ready() -> void:
	_project_leaf()

func _project_leaf() -> void:
	var angle := deg_to_rad(opening_angle)
	var face_width := leaf_width * sin(angle)
	var edge_width := leaf_thickness * pow(cos(angle), 3.0)
	var hinge := -leaf_thickness * 0.5
	var free_edge := hinge - face_width
	# Extrude the arched silhouette, not its rectangular image canvas.
	var corners := PackedVector2Array()
	for point: Vector2 in leaf_outline:
		var corner := Vector2(free_edge + face_width * point.x, leaf_height * (point.y - 1.0))
		corners.append(corner)
		corners.append(corner + Vector2(edge_width, 0))
	var edge := Geometry2D.convex_hull(corners)
	if edge.size() > 1: edge.remove_at(edge.size() - 1)
	$Leaf.visible = face_width > 0.5
	$Leaf.polygon = PackedVector2Array([
		Vector2(free_edge + edge_width, -leaf_height), Vector2(hinge + edge_width, -leaf_height),
		Vector2(hinge + edge_width, 0), Vector2(free_edge + edge_width, 0)])
	$Edge.polygon = edge
	var edge_uv := PackedVector2Array()
	for point: Vector2 in edge:
		edge_uv.append(Vector2(256 + (point.x - free_edge) / (face_width + edge_width) * 80, (point.y + leaf_height) / leaf_height * 1254))
	$Edge.uv = edge_uv
	$EdgeOutline.points = edge
	for band: Polygon2D in [$UpperBand, $LowerBand]:
		var strip := PackedVector2Array([
			Vector2(free_edge, band.position.y - 5), Vector2(free_edge + edge_width, band.position.y - 5),
			Vector2(free_edge + edge_width, band.position.y + 5), Vector2(free_edge, band.position.y + 5)])
		var clipped := Geometry2D.intersect_polygons(edge, strip)
		band.visible = not clipped.is_empty()
		if band.visible:
			var polygon: PackedVector2Array = clipped[0]
			for i: int in polygon.size(): polygon[i] -= band.position
			band.polygon = polygon
