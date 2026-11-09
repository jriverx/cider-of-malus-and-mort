extends ForestHUD


func show_lesson(_id: StringName) -> void:
	# This isolated test must not mark tutorials in the saved campaign.
	pass


func can_show_lesson(id: StringName) -> bool:
	if id != &"room_light": return false
	var hero := get_parent().get_node_or_null("Elizabeth") as Elizabeth
	return is_instance_valid(hero) and hero.room_light != null and hero.room_light.available()
