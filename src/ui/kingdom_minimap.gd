extends Control
const ART = preload("res://src/presentation/art_library.gd")
var world: Node2D
func _draw() -> void:
	if world == null: return
	var bounds: Rect2 = world.bounds
	var factor := minf((size.x-8)/bounds.size.x,(size.y-8)/bounds.size.y)
	var offset := (size-bounds.size*factor)/2-bounds.position*factor
	draw_rect(Rect2(Vector2.ZERO,size),Color("201e27"))
	for surface in world.surfaces:
		draw_rect(Rect2(offset+surface.world_region().position*factor,surface.world_region().size*factor),Color("6c7761").lightened(surface.elevation/650))
	for y in range(ceili(bounds.size.y/96)):
		for x in range(ceili(bounds.size.x/96)):
			if not world.explored.has(Vector2i(x,y)):
				draw_rect(Rect2(offset+Vector2(x,y)*96*factor,Vector2.ONE*(96*factor+0.5)),Color("201e27"))
	for item in world.objects:
		if not item.node.visible or not world.is_discovered(item.point): continue
		var p: Vector2 = offset+item.point*factor
		var id := "ui/map_door" if item.kind in ["portal","hole"] else ("ui/map_refuge" if item.kind == "refuge" else "")
		if ART.draw_rect(self,id,Rect2(p-Vector2(4,4),Vector2(8,8))): continue
		if item.kind in ["portal","hole"]: draw_rect(Rect2(p-Vector2(2,3),Vector2(4,6)),Color("edc185"))
		elif item.kind=="refuge": draw_circle(p,2,Color("9accab"))
	var hero_point: Vector2 = offset+world.player.position*factor
	if not ART.draw_rect(self,"ui/map_player",Rect2(hero_point-Vector2(4,4),Vector2(8,8))):
		draw_circle(hero_point,3,Color("ffe8ca"))
	draw_rect(Rect2(Vector2.ZERO,size),Color("756148"),false,1)
