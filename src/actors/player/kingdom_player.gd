extends "res://src/actors/player/base/burrow_player.gd"
@export var tap_threshold := 0.18
@export var dash_seconds := 0.18
@export var dash_speed := 465.0
@export var dash_cost := 25.0
@export var dash_cooldown_seconds := 0.6
var body_radius: float:
	get: return $CollisionShape2D.shape.radius
var shift_time := 0.0
var shift_pending := false
var shift_blocked := false
var dash_remaining := 0.0
var dash_cooldown := 0.0
var dash_direction := Vector2.ZERO
var crawling := false
var crawl_bounds := Rect2()
var crawl_sound := 0.0

func _physics_process(delta: float) -> void:
	if not is_instance_valid(level): return
	dash_cooldown = maxf(0,dash_cooldown-delta)
	if level.controls_locked:
		cancel_actions()
		return
	if state in [State.FALLING, State.FINISHED, State.STUNNED]:
		visual.art_animation = "dead" if state == State.FINISHED else ("fall" if state == State.FALLING else "captured")
		cancel_actions()
		super._physics_process(delta)
		return
	var direction := Input.get_vector("move_left","move_right","move_up","move_down")
	if crawling:
		crawl_sound += delta
		if crawl_sound > 0.5 and direction.length() > 0:
			level.audio.play_cue("crawl")
			crawl_sound = 0
		velocity = direction * 70
		_move_sampled(velocity*delta)
		visual.scale = Vector2(1.1,0.52)
		visual.anim_name = "walk" if direction.length() > 0 else "idle"
		visual.art_animation = "crawl" if direction.length() > 0 else "idle"
		visual.art_scale_compensation = Vector2(1.0/1.1,1.0/0.52)
		visual.facing = facing
		visual.position.y = -height
		camera.position.y = -85-height
		if not direction.is_zero_approx(): facing = direction
		return
	_update_shift(direction,delta)
	if dash_remaining > 0:
		var time := minf(delta,dash_remaining)
		dash_remaining = maxf(0,dash_remaining-delta)
		velocity = dash_direction*dash_speed
		_move_sampled(velocity*time)
		level.fx.burst(global_position-Vector2(0,height),Color("dcbe8c"),2,30)
		if level.get_surface_height(global_position) < -9000: start_fall()
		_update_visual()
		return
	super._physics_process(delta)

func _update_visual() -> void:
	super._update_visual()
	visual.art_scale_compensation = Vector2.ONE
	visual.art_animation = "dash" if dash_remaining > 0 else ("captured" if state == State.STUNNED else ("fall" if state == State.FALLING else ""))

func _update_shift(direction: Vector2, delta: float) -> void:
	if not Input.is_action_pressed("sprint"):
		shift_blocked = false
	if Input.is_action_just_pressed("sprint") and not shift_blocked:
		shift_pending = true
		shift_time = 0
	if shift_pending and Input.is_action_pressed("sprint"):
		shift_time += delta
	if Input.is_action_just_released("sprint"):
		if shift_pending and shift_time < tap_threshold:
			try_dash(direction)
		shift_pending = false

func _update_stamina(direction: Vector2, delta: float) -> void:
	var held := Input.is_action_pressed("sprint") and shift_pending and shift_time >= tap_threshold and not shift_blocked
	if exhausted and not Input.is_action_pressed("sprint"): released_since_exhaustion = true
	if exhausted and released_since_exhaustion and stamina >= 25: exhausted = false
	is_sprinting = held and state == State.GROUNDED and not direction.is_zero_approx() and not exhausted and stamina > 0
	if is_sprinting:
		stamina = maxf(0,stamina-100.0/sprint_seconds*delta)
		recovery_elapsed = 0
		level.complete_tip("sprint")
		if stamina <= 0:
			exhausted = true
			released_since_exhaustion = false
	else:
		recovery_elapsed += delta
		if state == State.GROUNDED and recovery_elapsed >= recovery_delay:
			stamina = minf(100,stamina+100.0/recovery_seconds*delta)

func try_dash(direction: Vector2) -> bool:
	if state != State.GROUNDED or crawling or dash_remaining > 0 or dash_cooldown > 0 or stamina < dash_cost or level.controls_locked or get_tree().paused:
		return false
	dash_direction = facing if direction.is_zero_approx() else direction.normalized()
	dash_remaining = dash_seconds
	dash_cooldown = dash_cooldown_seconds
	stamina -= dash_cost
	recovery_elapsed = 0
	is_sprinting = false
	sword.swing_remaining = 0
	level.audio.play_cue("dash")
	level.fx.play_art(global_position-Vector2(0,height),"dash")
	level.complete_tip("dash")
	return true

func _move_sampled(travel: Vector2) -> void:
	var steps := maxi(1,ceili(travel.length()/3))
	for i in steps:
		var next := global_position+travel/steps
		if crawling and not crawl_bounds.has_point(next): continue
		if level.can_player_move(global_position,next,height,true): global_position = next

func try_jump() -> bool:
	if crawling or dash_remaining > 0 or level.controls_locked: return false
	var jumped := super.try_jump()
	if jumped: level.fx.play_art(global_position-Vector2(0,height),"jump")
	return jumped

func cancel_actions() -> void:
	shift_pending = false
	shift_time = 0
	shift_blocked = Input.is_action_pressed("sprint")
	dash_remaining = 0
	is_sprinting = false
	velocity = Vector2.ZERO
	if is_instance_valid(sword): sword.swing_remaining = 0

func reset_at(point: Vector2) -> void:
	crawling = false
	dash_remaining = 0
	dash_cooldown = 0
	cancel_actions()
	super.reset_at(point)

func set_crawling(rect: Rect2) -> void:
	cancel_actions()
	crawling = not crawling
	crawl_bounds = rect.grow(80)
	visual.scale = Vector2(1.1,0.52) if crawling else Vector2.ONE
	level.audio.play_cue("crawl")
	level.fx.play_art(global_position-Vector2(0,height),"crawl")
	level.complete_tip("crawl")
