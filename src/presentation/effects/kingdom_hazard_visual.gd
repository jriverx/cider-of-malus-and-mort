extends Node2D
const ART = preload("res://src/presentation/art_library.gd")
var world: Node2D
func _process(_delta: float) -> void:
	queue_redraw()
func _draw() -> void:
	if world == null: return
	for h in world.hazards:
		var p: Vector2 = h.point-Vector2(0,h.height)
		var radius: float = h.radius*h.age/h.life if h.kind == "wave" else (45.0 if h.kind == "sink" else 60.0)
		# Artwork is decorative; the boundary of damage stays readable over it.
		var custom := ART.draw_rect(self,"effects/"+h.kind,Rect2(p-Vector2.ONE*radius,Vector2.ONE*radius*2),h.age)
		match h.kind:
			"wave":
				var r: float = h.radius*h.age/h.life
				draw_arc(p,r,0,TAU,60,Color("eac897"),6)
				draw_arc(p,maxf(0,r-9),0,TAU,60,Color(0.55,0.38,0.31,0.6),3)
			"sink":
				var rect := Rect2(p-Vector2(45,45),Vector2(90,90))
				if not custom: draw_rect(rect,Color("131720") if h.age>0.8 else Color(0.95,0.56,0.33,0.25))
				draw_rect(rect,Color("cfaa75"),false,3)
				if h.age<0.8:
					draw_line(p-Vector2(30,30),p+Vector2(30,30),Color("f0c585"),3)
			"root":
				if custom: continue
				for i in 6:
					var q := p+Vector2.from_angle(i*TAU/6)*30
					draw_line(q,q-Vector2(7,45*sin(minf(1,h.age*6)*PI/2)),Color("c59176"),9)
			"bite":
				if custom: continue
				draw_arc(p,60,0,PI,20,Color("ffe4b2"),8)
				for i in 5:
					var q := p+Vector2.from_angle(i*PI/4)*50
					draw_line(q,q+Vector2(0,18),Color("fff0d4"),6)
			"falling_bug":
				if h.age<0.8:
					draw_arc(p,35,0,TAU,24,Color("f2b77f"),3)
				var y: float = maxf(0,200*(1-h.age/0.8)) if h.age<0.8 else absf(sin(minf(1,(h.age-0.8)/0.35)*PI))*30
				draw_rect(Rect2(p-Vector2(15,24+y),Vector2(30,24)),Color("657b77"))
				for x in [-9,0,9]: draw_line(p+Vector2(x,-24-y),p+Vector2(x,-y),Color("a6b29a"),3)
