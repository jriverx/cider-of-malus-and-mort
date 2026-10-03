extends Node2D
const ART = preload("res://src/presentation/art_library.gd")
var world: Node2D
var time := 0.0
var seed_value := 113

func _process(delta: float) -> void:
	time += delta
	queue_redraw()

func _draw() -> void:
	if world == null or world.player == null: return
	var center: Vector2 = world.player.position-Vector2(0,world.player.height+80)
	var forest: bool = world.zone_id == "forest"
	for i in 80:
		var x := fmod(i*193.7+time*(10 if forest else 4),1200)-600
		var y := fmod(i*71.3+time*(16 if forest else -7),820)-410
		var p := ((center+Vector2(x+sin(time+i)*12,y))/3).floor()*3
		var c := Color(0.89,0.79,0.48,0.26) if forest else Color(0.9,0.69,0.42,0.22)
		if world.zone_id == "sanctuary": c = Color(0.82,0.59,0.82,0.24)
		var id := "leaf" if forest else ("spore" if world.zone_id == "sanctuary" else "dust")
		if ART.draw_rect(self,"effects/"+id,Rect2(p-Vector2(4,4),Vector2(8,8)),time+i): continue
		draw_rect(Rect2(p,Vector2(6 if forest and i%5==0 else 3,3)),c)
