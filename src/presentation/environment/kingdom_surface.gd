@tool
extends "res://src/presentation/environment/burrow_surface.gd"
@export var forest := false
@export var terrain_material := "earth"
func _draw() -> void:
	super._draw()
	for y in range(int(region.position.y),int(region.end.y),48):
		for x in range(int(region.position.x),int(region.end.x),48):
			var h := _local_height_at(Vector2(x,y))
			var rect := Rect2(x,y-h,minf(48,region.end.x-x),minf(48,region.end.y-y))
			var hash_value := absi(x*73856093 ^ y*19349663)
			var material := "forest" if forest else terrain_material
			if ART.tile_rect(self,"terrain/%s_floor_%02d" % [material,hash_value%3+1],rect): continue
			var base := Color("796047").lightened(elevation/1200)
			if forest: base = Color("69785a")
			elif terrain_material=="wood": base = Color("8c654d")
			elif terrain_material=="stone": base = Color("646469")
			draw_rect(rect,base.lightened(float(hash_value%5)*0.007))
			if terrain_material=="wood":
				for row in 3:
					draw_rect(Rect2(rect.position+Vector2(0,row*16),Vector2(rect.size.x,3)),Color("664b43"))
					draw_rect(Rect2(rect.position+Vector2((row*13+hash_value)%42,row*16+4),Vector2(3,3)),Color("4b3c39"))
			elif terrain_material=="stone":
				draw_rect(rect.grow(-3),Color("85807b"))
				draw_line(rect.position+Vector2(6,6),rect.position+Vector2(rect.size.x-6,6),Color("a8a093"),3)
				if hash_value%7==0: draw_texture_rect(floors[hash_value%8],rect,false,Color(0.85,0.8,0.75,0.3))
			else:
				for dot in 6:
					var p := rect.position+Vector2(3+(hash_value/(dot+1))%13*3,3+(hash_value/(dot+7))%13*3)
					draw_rect(Rect2(p,Vector2(3 if dot%3 else 6,3)),base.lightened(0.12) if dot%2 else base.darkened(0.08))
				if hash_value%13==0 and not forest: draw_texture_rect(floors[hash_value%8],rect,false,Color(1,0.9,0.75,0.16))
	if ramp_end>=0:
		for y in range(int(region.position.y),int(region.end.y),24):
			var h := _local_height_at(Vector2(region.position.x,y))
			if ART.tile_rect(self,"terrain/stairs",Rect2(region.position.x+7,y-h,region.size.x-14,24)): continue
			draw_rect(Rect2(region.position.x+7,y-h,region.size.x-14,7),Color("5e4a40"))
			draw_rect(Rect2(region.position.x+7,y-h,region.size.x-14,3),Color("dbbe87"))
		return
	var top := region.position-Vector2(0,elevation)
	draw_line(top+Vector2(0,region.size.y),top+region.size,Color("cbc092"),3)
