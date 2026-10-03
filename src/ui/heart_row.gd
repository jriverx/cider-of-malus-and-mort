@tool
extends Control
const ART = preload("res://src/presentation/art_library.gd")
var hearts := 3
var max_hearts := 3
const PIXELS := ["0110110", "1111111", "1111111", "0111110", "0011100", "0001000"]
func _draw() -> void:
	for index in max_hearts:
		if ART.draw_rect(self,"ui/heart_full" if index < hearts else "ui/heart_empty",Rect2(index*31,0,24,18)): continue
		for y in PIXELS.size():
			for x in PIXELS[y].length():
				if PIXELS[y][x] == "1":
					var color := Color("d15d69") if index < hearts else Color("4d3441")
					if y < 2 and x < 3 and index < hearts:
						color = Color("f5a08e")
					draw_rect(Rect2(Vector2(index * 31 + x * 3, y * 3), Vector2(3, 3)), color)
