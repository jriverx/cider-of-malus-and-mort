extends "res://src/actors/player/base/player.gd"
## Separate vertical integration: a jump can land on a different elevation.
var height := 0.0
var support_elevation := 0.0
var vertical_speed := 0.0
var stun_remaining := 0.0
var step_elapsed := 0.0
var death_elapsed := 0.0

func _physics_process(delta: float) -> void:
	if not is_instance_valid(level):
		return
	if state == State.FINISHED:
		death_elapsed += delta
		visual.anim_name = "dead"
		return
	if state == State.FALLING:
		fall_elapsed += delta
		visual.position.y = -height + 60 * fall_elapsed
		visual.modulate.a = maxf(0, 1 - fall_elapsed / fall_duration)
		shadow.hide()
		if fall_elapsed >= fall_duration:
			reset_at(last_safe_position)
			respawned.emit()
		return
	if state == State.STUNNED:
		stun_remaining = maxf(0, stun_remaining - delta)
		velocity = Vector2.ZERO
		is_sprinting = false
		if vertical_speed != 0 or height > support_elevation + 0.1:
			_integrate_height(delta)
		if stun_remaining <= 0:
			state = State.GROUNDED if is_zero_approx(height - support_elevation) else State.AIRBORNE
		_update_visual()
		return
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if not direction.is_zero_approx():
		facing = Vector2(signf(direction.x), 0) if absf(direction.x) > absf(direction.y) else Vector2(0, signf(direction.y))
	if Input.is_action_just_pressed("jump"):
		try_jump()
	_update_stamina(direction, delta)
	velocity = direction * move_speed * (sprint_multiplier if is_sprinting else 1.0)
	# Sample small steps so speed cannot tunnel through a high ledge.
	var travel := velocity * delta
	var steps := maxi(1, ceili(travel.length() / 3.0))
	for _i in range(steps):
		var step := travel / steps
		var next := global_position + step
		if level.can_player_move(global_position, next, height, state == State.GROUNDED):
			global_position = next
		else:
			for axis in [Vector2(step.x, 0), Vector2(0, step.y)]:
				next = global_position + axis
				if level.can_player_move(global_position, next, height, state == State.GROUNDED):
					global_position = next
	var floor_height: float = level.get_surface_height(global_position)
	if state == State.GROUNDED:
		if floor_height < -9000:
			start_fall()
		elif floor_height < height - 4:
			state = State.AIRBORNE
			vertical_speed = 0
		else:
			height = floor_height
			support_elevation = floor_height
			remember_safe_ground()
	if state == State.AIRBORNE:
		_integrate_height(delta)
	if state == State.GROUNDED and not direction.is_zero_approx():
		walk_time += delta * 12
		step_elapsed += delta
		if step_elapsed >= (0.24 if is_sprinting else 0.36):
			step_elapsed = 0
			level.audio.play_cue("step")
	_update_visual()

func _integrate_height(delta: float) -> void:
	var gravity := 8 * jump_height / (jump_duration * jump_duration)
	vertical_speed -= gravity * delta
	height += vertical_speed * delta
	var surface: float = level.get_surface_height(global_position)
	if vertical_speed <= 0 and surface > -9000 and height <= surface:
		height = surface
		support_elevation = surface
		vertical_speed = 0
		if state != State.STUNNED:
			state = State.GROUNDED
		remember_safe_ground()
		landed.emit()
		level.audio.play_cue("land")
	elif height < -60:
		start_fall()

func _update_visual() -> void:
	visual.position.y = -height
	visual.facing = facing
	var next_anim := "idle"
	if state == State.AIRBORNE:
		next_anim = "jump"
	elif state == State.STUNNED or level.invulnerability > 0.82:
		next_anim = "hurt"
	elif sword.swing_remaining > 0:
		next_anim = "attack"
	elif velocity.length() > 1:
		next_anim = "walk"
	visual.anim_name = next_anim
	var floor_h: float = level.get_surface_height(global_position)
	shadow.position.y = -maxf(0, floor_h)
	shadow.visible = floor_h > -9000
	shadow.scale = Vector2.ONE * clampf(1 - (height - floor_h) / 180, 0.4, 1)
	z_index = int(maxf(height, support_elevation) / 32) * 4 + 2
	var surface = level.surface_at(global_position)
	if surface != null and surface.ramp_end >= 0:
		z_index = maxi(z_index,int(surface.elevation/32)*4+2)
	camera.position.y = -85 - height
	visual.modulate.a = 0.3 if level.invulnerability > 0 and fmod(level.invulnerability, 0.16) < 0.08 else 1.0

func try_jump() -> bool:
	if state != State.GROUNDED or not level.has_ground(global_position, 7):
		return false
	state = State.AIRBORNE
	vertical_speed = 4 * jump_height / jump_duration
	is_sprinting = false
	level.audio.play_cue("jump")
	level.complete_tip("jump")
	return true

func stun(seconds: float) -> void:
	if state in [State.FINISHED, State.FALLING]:
		return
	state = State.STUNNED
	stun_remaining = seconds
	is_sprinting = false
	velocity = Vector2.ZERO
	sword.swing_remaining = 0

func reset_at(point: Vector2) -> void:
	super.reset_at(point)
	height = maxf(0, level.get_surface_height(point))
	support_elevation = height
	vertical_speed = 0
	stun_remaining = 0
	death_elapsed = 0
	_update_visual()

func finish() -> void:
	super.finish()
	sword.reset()
	visual.position.y = -height
	visual.anim_name = "dead"

func remember_safe_ground() -> void:
	if level.is_safe_checkpoint(global_position) and level.has_ground(global_position, 26):
		last_safe_position = global_position
