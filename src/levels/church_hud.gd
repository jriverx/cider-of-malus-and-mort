extends ForestHUD


func show_lesson(id: StringName) -> void:
	if id in [&"room_light", &"church_relic", &"church_attraction", &"church_search", &"church_refuges"]:
		PlayerGuide.request_lesson(id, self)


func can_show_lesson(id: StringName) -> bool:
	var hero := get_parent().get_node_or_null("Elizabeth") as Elizabeth
	if not is_instance_valid(hero) or hero.dead or suppressed: return false
	if id == &"room_light": return hero.room_light != null and hero.room_light.enabled
	return id in [&"church_relic", &"church_attraction", &"church_search", &"church_refuges"]
