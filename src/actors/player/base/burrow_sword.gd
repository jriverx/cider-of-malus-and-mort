extends "res://src/actors/player/base/sword.gd"
const ART = preload("res://src/presentation/art_library.gd")
## Pixel sword held at Elizabeth's hand; reach, timing and damage stay in Sword.


func _draw() -> void:
	if not is_instance_valid(player) or player.state in [player.State.FINISHED, player.State.FALLING, player.State.STUNNED]:
		return
	var attacking := swing_remaining > 0.0
	var half := deg_to_rad(arc_degrees * 0.5)
	var direction: Vector2 = swing_direction if attacking else aim
	var progress := 1.0 - swing_remaining / swing_seconds
	var angle := direction.angle()
	if attacking:
		angle += lerpf(-half, half, progress)
	var hand := Vector2(direction.x * 13.0, -24.0 + direction.y * 7.0)
	if absf(direction.x) < 0.5:
		hand.x = 11.0 if direction.y > 0 else -11.0
	if attacking:
		# The translucent, short-lived trail shows swing direction, never an idle HUD arc.
		var first := direction.angle() - half
		var last := angle
		var trail_alpha := 0.6 * sin(progress * PI)
		if last > first + 0.02:
			draw_arc(Vector2(0, -20), reach - 6.0, first, last, 12, Color(0.96, 0.86, 0.63, trail_alpha), 3, false)
			draw_arc(Vector2(0, -20), reach - 12.0, first, last, 12, Color(0.75, 0.84, 0.8, trail_alpha * 0.5), 2, false)
	draw_set_transform(hand, angle)
	if ART.draw(self,"props/sword","idle",Vector2.DOWN,0,3.0 if attacking else 2.0):
		draw_set_transform(Vector2.ZERO)
		return
	# Long bevel, narrow point, brass guard and a leather grip, all with crisp edges.
	var blade := 38.0 if attacking else 25.0
	draw_rect(Rect2(-6, -3, blade + 9, 6), Color("24232c"))
	draw_rect(Rect2(7, -3, blade - 7, 5), Color("adc4bf"))
	draw_rect(Rect2(7, -3, blade - 7, 2), Color("edf0d5"))
	draw_rect(Rect2(blade, -2, 3, 3), Color("edf0d5"))
	draw_rect(Rect2(4, -7, 3, 13), Color("a8754a"))
	draw_rect(Rect2(4, -7, 3, 3), Color("efc776"))
	draw_rect(Rect2(4, -1, 3, 7), Color("efc776"))
	draw_rect(Rect2(-5, -2, 9, 4), Color("795444"))
	draw_rect(Rect2(-6, -3, 3, 6), Color("d2a360"))
	# The hand sits over the handle, keeping the sword visibly attached to the actor.
	draw_rect(Rect2(-2, -3, 5, 5), Color("edb997"))
	draw_set_transform(Vector2.ZERO)
