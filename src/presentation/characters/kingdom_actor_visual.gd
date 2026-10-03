@tool
extends "res://src/presentation/characters/burrow_actor_visual.gd"
const MOUSE := ["...kk.....kk...","..knnk...knnk..","..nNNnkkknNNn..","...kNNNNNNNk...","...nNNNNNNNn...","..nNNkNNNkNNn..","..nnNNNuNNNnn..","...nNNNNNNNn...","....knNNNnk....","...kccGGGcck...","..kNccclcccNk..","..nNcllllcNNn..","...kcclllcck...","...kGGGGGGGk...","...kcccccclk...","....kk...kk....","...kNNk.kNNk..."]

func _validate_property(property: Dictionary) -> void:
	if property.name == "actor_kind":
		property.hint_string = "elizabeth,rabbit,mandrake,npc,mouse,smith,bug,statue,king"

func _draw() -> void:
	if draw_external(): return
	if actor_kind in ["mouse","smith"]:
		draw_pixels(MOUSE,Color("caaa85"))
		if actor_kind == "smith":
			draw_rect(Rect2(-18,-27,36,18),Color("775346"))
			draw_rect(Rect2(22,-34,6,31),Color("614947"))
			draw_rect(Rect2(16,-40,21,10),Color("d0c3ab"))
		return
	if actor_kind == "bug":
		var rolling := anim_name == "walk"
		var body_color := Color("74847e") if rolling else Color("a19a78")
		draw_rect(Rect2(-18,-27,36,24),Color("292c32"))
		draw_rect(Rect2(-15,-30,30,24),body_color)
		for x in range(-12,16,6):
			draw_rect(Rect2(x,-27,3,21),Color("495d60"))
		if not rolling:
			for x in [-18,-6,6,18]: draw_rect(Rect2(x,-6,3,9),Color("c8b686"))
			draw_rect(Rect2(-12,-18,6,3),Color("f2d18a"))
			draw_rect(Rect2(6,-18,6,3),Color("f2d18a"))
		return
	if actor_kind in ["statue","king"]:
		var stone := actor_kind == "statue"
		var factor := 2.0 if stone else 3.3
		var frame: Array = RABBIT
		var offset := Vector2(-7,-frame.size())
		var bob := -3.0 if anim_name == "jump" else sin(time*2)*1.5
		draw_set_transform(Vector2(0,bob),0,Vector2.ONE*factor)
		for y in frame.size():
			for x in frame[y].length():
				var key: String = frame[y].substr(x,1)
				if not PALETTE.has(key): continue
				var c: Color = PALETTE[key]
				if stone: c = Color("9b9c8c") if key in ["W","w"] else Color("565d64")
				if key == "r": c = Color("e9b764")
				draw_rect(Rect2((offset+Vector2(x,y))*3,Vector2.ONE*3),c)
		# Crown, cloak, and fissures make each silhouette readable.
		draw_rect(Rect2(-13,-46,26,9),Color("d4a650"))
		for x in [-13,-2,9]: draw_rect(Rect2(x,-53,4,8),Color("f2d285"))
		if stone:
			draw_line(Vector2(-7,-31),Vector2(4,-20),Color("353c46"),1.5)
			draw_line(Vector2(4,-20),Vector2(0,-9),Color("353c46"),1.5)
		else:
			draw_rect(Rect2(-15,-22,7,17),Color("873949"))
			draw_rect(Rect2(8,-22,7,17),Color("873949"))
		draw_set_transform(Vector2.ZERO)
		return
	super._draw()

func draw_pixels(frame: Array, tint: Color) -> void:
	var bob := -3 if sin(time*2)>0.8 else 0
	for y in frame.size():
		for x in frame[y].length():
			var key: String = frame[y].substr(x,1)
			if PALETTE.has(key):
				draw_rect(Rect2((x-7)*3,(y-frame.size())*3+bob,3,3),PALETTE[key])
