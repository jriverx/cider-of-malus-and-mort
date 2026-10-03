extends "res://src/actors/player/base/burrow_sword.gd"

func try_attack() -> bool:
	if not is_instance_valid(player.level): return false
	var world = player.level
	if not world.run.sword or world.controls_locked or player.crawling or player.dash_remaining > 0 or get_tree().paused or player.state != player.State.GROUNDED or cooldown > 0:
		return false
	swing_direction = player.facing
	cooldown = cooldown_seconds
	swing_remaining = swing_seconds
	swings += 1
	world.on_sword_swung()
	for target in world.get_sword_targets():
		if not is_instance_valid(target) or target.health <= 0 or not world.can_hit_target(target): continue
		var offset: Vector2 = target.global_position-player.global_position
		if sector_intersects(offset,target.body_radius):
			target.take_hit(world.run.sword_damage,swing_direction)
	queue_redraw()
	return true

func _draw() -> void:
	if not is_instance_valid(player) or not is_instance_valid(player.level): return
	if not player.level.run.sword or player.crawling: return
	super._draw()
