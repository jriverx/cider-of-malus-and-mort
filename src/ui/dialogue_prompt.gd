extends HBoxContainer
## The dialogue controller still owns all input; this is presentation only.
func _process(_delta: float) -> void:
	visible = get_parent().get_parent().is_visible_in_tree() and get_node("../Panel").visible
