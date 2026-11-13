@tool
extends QuarryLadder
## The lower flight becomes usable only after opening the buried passage.
@export_node_path("StaticBody2D") var buried_passage_path := NodePath("../BreakableSlab")

func climbing_limits(body_height: float) -> Vector2:
	var limits := super.climbing_limits(body_height)
	var cover := get_node_or_null(buried_passage_path) as QuarryStructure
	if cover != null and not cover.destroyed:
		limits.y = minf(limits.y, cover.global_position.y)
	return limits
