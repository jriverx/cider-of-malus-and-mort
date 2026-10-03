extends Control
const ART = preload("res://src/presentation/art_library.gd")
var kind := "fall"
var clock := 0.0
var hero: Node2D
var king: Node2D
func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero = $Node2D1
	king = $Node2D2

func _process(delta: float) -> void:
	clock += delta
	hero.position = size*Vector2(0.43,0.7)
	hero.rotation = 0
	hero.anim_name = "idle"
	king.position = size*Vector2(0.58,0.7)
	king.visible = kind != "fall"
	if kind == "fall":
		hero.position = size*Vector2(0.5,0.45)+Vector2(sin(clock*2)*15,clock*24)
		hero.rotation = sin(clock*2)*0.16
		hero.anim_name = "jump"
	king.actor_kind = "king" if kind == "king_reveal" else "npc"
	king.art_id = "bosses/king" if kind == "king_reveal" else "characters/king_freed"
	for i in 5:
		var rabbit := get_node("Rabbit%d"%i)
		rabbit.visible = kind == "liberation"
		if kind == "liberation":
			rabbit.position = size*Vector2([0.22,0.32,0.50,0.70,0.80][i],0.71)+Vector2(0,-absf(sin(clock*3+i))*22)
			rabbit.anim_name = "jump"
			rabbit.modulate = Color("bdd7c5").lerp(Color.WHITE,minf(1,clock/2))
	if kind == "liberation":
		king.actor_kind = "king" if clock<1.8 else "npc"
		king.art_id = "bosses/king" if clock<1.8 else "characters/king_freed"
		if clock>=1.8:
			king.position.y -= absf(sin((clock-1.8)*3))*20
			hero.position.y -= absf(sin((clock-1.8)*3))*15
			hero.anim_name = "jump"
			king.anim_name = "jump"
	if not ART.sample("cinematics/"+kind).is_empty():
		for child in get_children():
			if child is Node2D: child.hide()
	else: hero.show()
	queue_redraw()

func _draw() -> void:
	if ART.draw_rect(self,"cinematics/"+kind,Rect2(Vector2.ZERO,size),clock): return
	draw_rect(Rect2(Vector2.ZERO,size),Color("171925"))
	if kind == "fall":
		for i in 24:
			var y := fmod(i*55-clock*220,size.y+100)-50
			var x := size.x*0.32 if i%2 else size.x*0.68
			draw_line(Vector2(x,y),Vector2(x+(-55 if i%2 else 55),y+42),Color("715044"),12)
	else:
		if kind == "liberation" and clock < 2.2:
			var soul := size*Vector2(0.58,0.6)-Vector2(0,clock*95)
			draw_circle(soul,18+clock*4,Color(0.85,0.94,0.88,maxf(0,0.8-clock/3)))
			draw_arc(soul,26,0,TAU,24,Color(0.94,0.84,0.58,maxf(0,0.9-clock/3)),3)
		draw_rect(Rect2(100,size.y*0.7,size.x-200,12),Color("be9b69"))
		for i in 65:
			var p := Vector2(fmod(i*137.0,size.x),fmod(i*93.0+clock*40,size.y))
			draw_rect(Rect2(p,Vector2(3,6)),Color("ddbc86"))
