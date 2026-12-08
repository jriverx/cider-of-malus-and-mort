@tool
class_name Elizabeth
extends CharacterBody2D
## Personaje independiente. Los dibujos proceden únicamente de PNG y SpriteFrames.

signal hearts_changed(current: int, maximum: int)
signal healing_charges_changed(current: int, maximum: int)
signal attack_hit(target: Node)
signal died
signal state_changed(state: StringName)
signal water_entered
signal water_left
signal ground_pound_unlocked
signal poison_unlocked
signal jumped
signal dashed
signal sword_swung
signal damage_received(damage: int)
signal healing_started
signal healing_finished(completed: bool)
signal healing_charge_received(count: int)
signal heart_capacity_increased(count: int)
signal respawned

@export_group("Capacidades")
@export var can_attack: bool = true
@export var can_heal: bool = true
@export var can_ground_pound: bool = false
@export var can_poison: bool = false
@export var controls_enabled: bool = true
@export var attracts_healing: bool = false

@export_group("Natación")
@export_range(1, 600, 1) var swim_speed: float = 150.0
@export_range(1, 3000, 1) var swim_acceleration: float = 800.0
@export_range(0, 80, 1) var flotation_depth: float = 28.0
@export var swimming_collision: Shape2D

@export_group("Movimiento")
@export_range(1, 1500, 1) var run_speed: float = 235.0
@export_range(1, 600, 1) var crawl_speed: float = 88.0
@export_range(1, 600, 1) var climb_speed: float = 150.0
@export_range(1, 10000, 1) var acceleration: float = 1800.0
@export_range(1, 10000, 1) var braking: float = 2400.0
@export_range(0, 1, 0.01) var air_control: float = 0.8
@export_range(0.1, 20, 0.1) var movement_threshold: float = 1.0

@export_group("Salto")
@export_range(1, 5000, 1) var gravity: float = 1450.0
@export_range(1, 1500, 1) var jump_speed: float = 510.0
@export_range(1, 3000, 1) var maximum_fall_speed: float = 950.0
@export_range(0, 0.5, 0.01) var coyote_time: float = 0.12
@export_range(0, 0.5, 0.01) var jump_buffer_time: float = 0.12
@export_range(0.1, 1, 0.01) var jump_release_multiplier: float = 0.5
@export_range(0, 5, 1) var maximum_air_jumps: int = 0

@export_group("Dash")
@export_range(1, 2000, 1) var dash_speed: float = 650.0
@export_range(0.05, 1, 0.01) var dash_duration: float = 0.18
@export_range(0, 3, 0.01) var dash_cooldown: float = 0.55
@export_range(0, 5, 1) var maximum_air_dashes: int = 1

@export_group("Vida y combate")
## Cada golpe aceptado consume exactamente un coraz?n entero.
@export_range(1, 1000, 1) var maximum_hearts: int = 3:
	set(value):
		maximum_hearts = maxi(1, value)
		current_hearts = mini(current_hearts, maximum_hearts)
		if is_node_ready() and not Engine.is_editor_hint():
			hearts_changed.emit(current_hearts, maximum_hearts)
@export_range(0, 3, 0.01) var attack_cooldown: float = 0.38
@export_range(0, 1, 0.01) var sword_recovery: float = 0.18
@export_range(1, 100, 1) var sword_damage: int = 1
## Índices desde cero: 2 y 3 son los fotogramas tercero y cuarto.
@export_range(0, 63, 1) var first_damage_frame: int = 2
@export_range(0, 63, 1) var last_damage_frame: int = 3
@export_range(0.05, 2, 0.01) var hurt_recovery: float = 0.32
@export_range(0, 10, 0.01) var damage_immunity: float = 2.5
@export_range(0.04, 0.5, 0.01) var damage_blink_interval: float = 0.10
@export_range(0, 1, 0.05) var damage_blink_opacity: float = 0.20
@export_range(0, 600, 1) var hurt_push: float = 180.0
@export_range(1, 10000, 1) var hurt_braking: float = 650.0

@export_group("Curación")
@export_range(0, 20, 1) var maximum_healing_charges: int = 3:
	set(value):
		maximum_healing_charges = maxi(0, value)
		current_healing_charges = mini(current_healing_charges, maximum_healing_charges)
		if is_node_ready() and not Engine.is_editor_hint():
			healing_charges_changed.emit(current_healing_charges, maximum_healing_charges)
@export_range(0, 20, 1) var initial_healing_charges: int = 2
@export_range(0.1, 10, 0.05) var healing_duration: float = 1.25

@export_group("Presentación")
@export var animation_frames: SpriteFrames:
	set(value):
		animation_frames = value
		_refresh_visual()
@export_range(0.05, 2, 0.01) var artwork_scale: float = 0.45:
	set(value):
		artwork_scale = maxf(0.05, value)
		_refresh_visual()
@export var frame_origin: Vector2 = Vector2(256, 448):
	set(value):
		frame_origin = value
		_refresh_visual()
@export_enum("Izquierda:-1", "Derecha:1") var initial_direction: int = -1

@export_group("Colisiones")
@export var standing_collision: Shape2D:
	set(value):
		standing_collision = value
		_refresh_geometry()
@export var crouching_collision: Shape2D:
	set(value):
		crouching_collision = value
		_refresh_geometry()
@export var collision_offset: Vector2 = Vector2.ZERO:
	set(value):
		collision_offset = value
		_refresh_geometry()

@export_group("Acciones de entrada")
@export var left_action: StringName = &"move_left"
@export var right_action: StringName = &"move_right"
@export var up_action: StringName = &"move_up"
@export var down_action: StringName = &"move_down"
@export var jump_action: StringName = &"jump"
@export var attack_action: StringName = &"attack"
@export var dash_action: StringName = &"dash"
@export var healing_action: StringName = &"heal"
@export var poison_action: StringName = &"poison"

@onready var art: AnimatedSprite2D = $Visual/Art
@onready var body: CollisionShape2D = $Body
@onready var standing_check: ShapeCast2D = $StandingCheck
@onready var ladder_detector: Area2D = $LadderDetector
@onready var weapon_pivot: Node2D = $WeaponPivot
@onready var ground_hitbox: Area2D = $WeaponPivot/GroundHitbox
@onready var air_hitbox: Area2D = $WeaponPivot/AirHitbox
@onready var low_hitbox: Area2D = $WeaponPivot/LowHitbox
@onready var stun_effect: AnimatedSprite2D = $StunAnchor/StunEffect
@onready var _default_stun_frames: SpriteFrames = stun_effect.sprite_frames
@onready var _art_opacity: float = art.self_modulate.a
@onready var healing_icon: Sprite2D = $StunAnchor/HealingIcon
@onready var _healing_icon_position: Vector2 = healing_icon.position
@onready var ground_pound: ElizabethGroundPound = $GroundPound
@onready var venom: ElizabethVenom = $Venom
@onready var room_light: ElizabethRoomLight = get_node_or_null("RoomLightSpell") as ElizabethRoomLight

var current_hearts: int = 3
var current_healing_charges: int = 2
var healing_remaining: float = 0.0
var facing: int = -1
var crouched: bool = false
var dead: bool = false
var air_dashes_used: int = 0
var air_jumps_used: int = 0
var active_ladder: Area2D
var action: StringName = &""
var actual_motion: Vector2 = Vector2.ZERO
var _presentation_walk_speed: float = 0.0
var stun_remaining: float = 0.0
var _spawn: Vector2
var _coyote_left: float = 0.0
var _jump_buffer: float = 0.0
var _dash_left: float = 0.0
var _dash_wait: float = 0.0
var _attack_wait: float = 0.0
var _guard_recoil_left: float = 0.0
var _guard_recoil_frame: float = 0.0
var _guard_recoil_duration: float = 0.18
var _hurt_left: float = 0.0
var _immune_left: float = 0.0
var _blink_elapsed: float = 0.0
var _ladder_lock: float = 0.0
var _dash_resume_y: float = 0.0
var _damaged_targets: Dictionary = {}
var _damage_window: bool = false
var _last_pose: StringName = &""
var water: Area2D
var _water_lock: float = 0.0
var _swim_transition: float = 0.0
var _water_clock: float = 0.0
var _dialogue_partner: Node
var dialogue_pose: StringName = &"idle"
var _dialogue_release_frames: int = 0


func _ready() -> void:
	_refresh_geometry()
	_refresh_visual()
	facing = initial_direction
	_set_facing(facing)
	_show_static(&"idle")
	if Engine.is_editor_hint():
		return
	_spawn = global_position
	current_hearts = maximum_hearts
	current_healing_charges = mini(initial_healing_charges, maximum_healing_charges)
	art.animation_finished.connect(_on_animation_finished)
	art.frame_changed.connect(_on_frame_changed)
	hearts_changed.emit(current_hearts, maximum_hearts)
	healing_charges_changed.emit(current_healing_charges, maximum_healing_charges)
	_update_healing_icon()


func _refresh_visual() -> void:
	if not is_inside_tree() or art == null:
		return
	$Visual.scale = Vector2.ONE * artwork_scale
	art.centered = false
	art.offset = -frame_origin
	if animation_frames != null:
		var combined: SpriteFrames = ground_pound.with_animations(animation_frames) if ground_pound != null else animation_frames
		combined = venom.with_animations(combined) if venom != null else combined
		art.sprite_frames = room_light.with_animations(combined) if room_light != null else combined


func _refresh_geometry() -> void:
	if not is_inside_tree() or body == null or standing_check == null or standing_collision == null or crouching_collision == null:
		return
	for shape: Shape2D in [standing_collision, crouching_collision]:
		if not shape.changed.is_connected(_refresh_geometry):
			shape.changed.connect(_refresh_geometry)
	var selected: Shape2D = swimming_collision if is_swimming() and swimming_collision != null else (crouching_collision if crouched else standing_collision)
	body.shape = selected
	body.position = collision_offset - Vector2(0, selected.get_rect().end.y)
	standing_check.shape = standing_collision
	standing_check.position = collision_offset - Vector2(0, standing_collision.get_rect().end.y)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_water_lock = maxf(0.0, _water_lock - delta)
	if not controls_enabled:
		ground_pound.cancel()
		venom.cancel()
		if room_light != null: room_light.cancel()
		_jump_buffer = 0.0
		velocity.x = _presentation_walk_speed if not dead else 0.0
		_apply_gravity(delta)
		_move(delta)
		if absf(_presentation_walk_speed) > movement_threshold and not dead:
			_set_facing(1 if _presentation_walk_speed > 0 else -1)
			_choose_locomotion()
		return
	_dash_wait = maxf(0, _dash_wait - delta)
	_attack_wait = maxf(0, _attack_wait - delta)
	_immune_left = maxf(0, _immune_left - delta)
	_update_damage_blink(delta)
	_ladder_lock = maxf(0, _ladder_lock - delta)
	_jump_buffer = maxf(0, _jump_buffer - delta)
	stun_remaining = maxf(0.0, stun_remaining - delta)
	_update_stun_effect()
	var was_grounded: bool = is_on_floor()
	var horizontal: float = Input.get_axis(left_action, right_action)
	var vertical: float = Input.get_axis(up_action, down_action)
	if was_grounded:
		_coyote_left = coyote_time
		air_dashes_used = 0
		air_jumps_used = 0
	else:
		_coyote_left = maxf(0, _coyote_left - delta)
	if Input.is_action_just_pressed(jump_action) and not is_stunned():
		_jump_buffer = jump_buffer_time

	if dead:
		velocity.x = move_toward(velocity.x, 0, braking * delta)
		_apply_gravity(delta)
		_move(delta)
		return
	if is_swimming() and not _is_hurt() and not is_stunned():
		_move_in_water(horizontal, delta)
		return
	if is_stunned():
		_jump_buffer = 0.0
		velocity.x = 0.0
		if not _is_hurt():
			_apply_gravity(delta)
			_move(delta)
			_show_stunned_pose()
			return
	if _is_hurt():
		_hurt_left = maxf(0, _hurt_left - delta)
		velocity.x = move_toward(velocity.x, 0, hurt_braking * delta)
		_apply_gravity(delta)
		_move(delta)
		if _hurt_left <= 0:
			_finish_action()
			if is_stunned():
				_show_stunned_pose()
			else:
				_choose_locomotion()
		else:
			var hurt_clip: StringName = _hurt_animation()
			if action != hurt_clip:
				var progress: float = clampf((art.frame + art.frame_progress) / art.sprite_frames.get_frame_count(action), 0, 0.9999)
				_play_action(hurt_clip, hurt_recovery)
				var frame_position: float = progress * art.sprite_frames.get_frame_count(hurt_clip)
				art.set_frame_and_progress(int(frame_position), fposmod(frame_position, 1.0))
		return

	if is_in_dialogue() or _dialogue_release_frames > 0:
		# Confirm is also Jump on a pad. Keep the closing input out of gameplay
		# until released, then discard one final physics tick/buffer.
		if not ControlScheme.held_navigation(): _dialogue_release_frames = maxi(0, _dialogue_release_frames - 1)
		_jump_buffer = 0.0
		velocity.x = 0.0
		_apply_gravity(delta)
		_move(delta)
		_show_static(dialogue_pose if is_in_dialogue() and art.sprite_frames.has_animation(dialogue_pose) else (&"crouch_idle" if crouched else &"idle"))
		return

	if _guard_recoil_left > 0:
		_guard_recoil_left = maxf(0, _guard_recoil_left - delta)
		_jump_buffer = 0
		velocity.x = move_toward(velocity.x, 0, braking * delta)
		_apply_gravity(delta)
		_move(delta)
		art.set_frame_and_progress(int(_guard_recoil_frame * _guard_recoil_left / _guard_recoil_duration), 0)
		if _guard_recoil_left <= 0:
			_finish_action()
			_choose_locomotion()
		return

	if room_light != null and room_light.active:
		room_light.step(delta)
		return
	if room_light != null and Input.is_action_just_pressed(room_light.cast_action) and room_light.start():
		return
	if venom.active:
		venom.step(delta)
		return
	if ground_pound.is_active():
		ground_pound.step(delta)
		return
	var pound_requested: bool = can_ground_pound and not was_grounded and Input.is_action_pressed(down_action) and Input.is_action_just_pressed(attack_action)
	if pound_requested and ground_pound.start():
		ground_pound.step(0.0)
		return
	if Input.is_action_just_pressed(poison_action) and venom.start():
		return

	if can_heal and Input.is_action_just_pressed(healing_action):
		start_heal()
	if action == &"heal":
		var posture_change: bool = Input.is_action_pressed(down_action) != crouched and (not crouched or _can_stand())
		if not was_grounded or absf(horizontal) > 0.1 or vertical < -0.1 or posture_change or Input.is_action_just_pressed(jump_action) or Input.is_action_just_pressed(dash_action) or Input.is_action_just_pressed(attack_action):
			_cancel_heal()
		else:
			velocity.x = 0.0
			_apply_gravity(delta)
			_move(delta)
			if not is_on_floor():
				_cancel_heal()
			else:
				healing_remaining = maxf(0.0, healing_remaining - delta)
				if healing_remaining <= 0.0:
					var completed: bool = false
					if current_healing_charges > 0 and current_hearts < maximum_hearts:
						current_healing_charges -= 1
						restore_hearts(1)
						healing_charges_changed.emit(current_healing_charges, maximum_healing_charges)
						completed = true
					_cancel_heal(completed)
				else:
					_show_static(&"crouch_idle" if crouched else &"idle")
				_update_healing_icon()
				return

	if active_ladder != null:
		if not is_instance_valid(active_ladder):
			active_ladder = null
		elif Input.is_action_just_pressed(jump_action):
			_leave_ladder()
			_start_jump()
		elif Input.is_action_just_pressed(dash_action) and _can_dash():
			_leave_ladder()
			_start_dash(horizontal)
		else:
			_move_on_ladder(vertical, delta)
			return
	elif _ladder_lock <= 0 and action == &"" and absf(vertical) > 0.1:
		var nearby: Area2D = _available_ladder(vertical)
		if nearby != null:
			active_ladder = nearby
			if nearby.has_method("begin_climb"):
				nearby.call("begin_climb", self)
			crouched = false
			_refresh_geometry()
			_set_facing(facing)
			global_position.x = nearby.global_position.x
			velocity = Vector2.ZERO
			if art.sprite_frames.has_animation(&"climb_start"):
				_play_action(&"climb_start", 0.2)
			_move_on_ladder(vertical, delta)
			return

	if was_grounded and not _is_attacking() and action != &"dash":
		_update_crouch(Input.is_action_pressed(down_action))
	if _jump_buffer > 0 and (was_grounded or _coyote_left > 0) and not _is_attacking() and action != &"dash":
		if not crouched or _can_stand():
			_start_jump()
	elif _jump_buffer > 0 and not was_grounded and air_jumps_used < maximum_air_jumps and not _is_attacking() and action != &"dash":
		air_jumps_used += 1
		_start_jump()
	if Input.is_action_just_released(jump_action) and velocity.y < 0 and action != &"dash":
		velocity.y *= jump_release_multiplier
	if Input.is_action_just_pressed(dash_action) and _can_dash():
		_start_dash(horizontal)
	if can_attack and not pound_requested and Input.is_action_just_pressed(attack_action) and action != &"dash" and _attack_wait <= 0 and not _is_attacking():
		_start_attack()

	if action == &"dash":
		_dash_left -= delta
		velocity = Vector2(facing * dash_speed, 0)
		if _dash_left <= 0:
			_end_dash()
	else:
		var speed: float = crawl_speed if crouched else run_speed
		var target: float = horizontal * speed
		if action in [&"crouch_enter", &"crouch_exit", &"land"] or (_is_attacking() and was_grounded):
			target = 0
		var response: float = braking if is_zero_approx(target) else acceleration
		if not was_grounded:
			response *= air_control
		velocity.x = move_toward(velocity.x, target, response * delta)
		_apply_gravity(delta)
		if absf(horizontal) > 0.1 and not _is_attacking():
			_set_facing(1 if horizontal > 0 else -1)
	_move(delta)
	if action == &"dash" and is_on_wall():
		_end_dash()
	if is_on_ceiling() and action == &"jump_start":
		_finish_action()
	if not was_grounded and is_on_floor():
		air_dashes_used = 0
		if actual_motion.y > movement_threshold and action in [&"", &"jump_start"]:
			_play_action(&"land")
	if _damage_window:
		_apply_sword_damage()
	_choose_locomotion()


func is_swimming() -> bool:
	return is_instance_valid(water) and not dead


func enter_water(area: Area2D) -> bool:
	if dead or not controls_enabled or _water_lock > 0.0 or is_swimming() or not art.sprite_frames.has_animation(&"swim"):
		return false
	_cancel_heal()
	ground_pound.cancel()
	venom.cancel()
	if room_light != null: room_light.cancel()
	if action == &"dash":
		_end_dash()
	water = area
	active_ladder = null
	crouched = false
	air_dashes_used = 0
	_jump_buffer = 0.0
	_coyote_left = 0.0
	_damage_window = false
	_water_clock = 0.0
	_swim_transition = 0.25
	velocity.y = minf(velocity.y * 0.3, 140.0)
	_refresh_geometry()
	_play_action(&"water_enter", 0.25)
	water_entered.emit()
	return true


func leave_water(jumping: bool = false) -> void:
	if water == null:
		return
	var previous: Area2D = water
	water = null
	_water_lock = 0.25
	_swim_transition = 0.0
	_refresh_geometry()
	_finish_action()
	if jumping:
		velocity.y = -jump_speed
		_jump_buffer = 0.0
		_coyote_left = 0.0
		_play_action(&"water_exit", 0.25)
		jumped.emit()
	if is_instance_valid(previous) and previous.has_method("splash"):
		previous.call("splash", global_position.x)
	water_left.emit()


func _move_in_water(horizontal: float, delta: float) -> void:
	if not is_instance_valid(water):
		leave_water()
		return
	var bounds: Rect2 = water.call("water_bounds")
	if global_position.x < bounds.position.x or global_position.x > bounds.end.x or global_position.y < bounds.position.y - 12:
		leave_water()
		return
	if Input.is_action_just_pressed(jump_action):
		leave_water(true)
		_move(delta)
		return
	_water_clock += delta
	_swim_transition = maxf(0.0, _swim_transition - delta)
	var target_y: float = bounds.position.y + flotation_depth + sin(_water_clock * 3.5) * 1.5
	var lift: float = (target_y - global_position.y) * 36.0 - velocity.y * 12.0
	velocity.y = clampf(velocity.y + lift * delta, -180.0, 180.0)
	velocity.x = move_toward(velocity.x, horizontal * swim_speed, swim_acceleration * delta)
	if absf(horizontal) > 0.1:
		_set_facing(1 if horizontal > 0 else -1)
	_move(delta)
	if _swim_transition <= 0.0:
		if action == &"water_enter":
			_finish_action()
		if absf(actual_motion.x) > movement_threshold:
			_show_cycle(&"swim", clampf(absf(actual_motion.x) / swim_speed, 0.5, 1.0))
		else:
			_show_cycle(&"float", 1.0)


func _apply_gravity(delta: float) -> void:
	velocity.y = minf(velocity.y + gravity * delta, maximum_fall_speed)


func _move(delta: float) -> void:
	var before: Vector2 = global_position
	move_and_slide()
	actual_motion = (global_position - before) / maxf(delta, 0.0001)


func _update_crouch(requested: bool) -> void:
	if requested and not crouched:
		crouched = true
		_refresh_geometry()
		_play_action(&"crouch_enter")
	elif not requested and crouched and _can_stand():
		crouched = false
		_refresh_geometry()
		_play_action(&"crouch_exit")


func _can_stand() -> bool:
	standing_check.force_shapecast_update()
	return not standing_check.is_colliding()


func _start_jump() -> void:
	crouched = false
	_refresh_geometry()
	velocity.y = -jump_speed
	_jump_buffer = 0
	_coyote_left = 0
	_play_action(&"jump_start")
	jumped.emit()


func _can_dash() -> bool:
	if not controls_enabled or is_in_dialogue() or is_swimming() or crouched or dead or is_stunned() or _is_hurt() or action == &"dash" or _is_attacking() or _dash_wait > 0:
		return false
	var airborne: bool = not is_on_floor() or velocity.y < -0.1 or active_ladder != null
	return not airborne or air_dashes_used < maximum_air_dashes


func _start_dash(horizontal: float) -> void:
	if absf(horizontal) > 0.1:
		_set_facing(1 if horizontal > 0 else -1)
	if not is_on_floor() or velocity.y < -0.1:
		air_dashes_used += 1
	_dash_resume_y = velocity.y
	_dash_left = dash_duration
	_dash_wait = dash_cooldown
	_play_action(&"dash", dash_duration)
	dashed.emit()


func _end_dash() -> void:
	_dash_left = 0
	velocity.x = Input.get_axis(left_action, right_action) * run_speed
	velocity.y = _dash_resume_y if not is_on_floor() else 0.0
	_finish_action()


func _start_attack() -> void:
	if not can_attack or not controls_enabled or is_in_dialogue() or is_swimming() or _attack_wait > 0 or _is_attacking():
		return
	_attack_wait = attack_cooldown
	_damaged_targets.clear()
	var clip: StringName = &"attack_crouch" if crouched else (&"attack_air" if not is_on_floor() or velocity.y < -0.1 else &"attack")
	if clip == &"attack" and art.sprite_frames.has_animation(&"attack_start"):
		_play_action(&"attack_start", 0.10)
	else:
		_play_action(clip, attack_cooldown)
		sword_swung.emit()


func _is_attacking() -> bool:
	return action in [&"attack_start", &"attack", &"attack_air", &"attack_crouch", &"attack_end"]


func _is_hurt() -> bool:
	return action in [&"hurt", &"hurt_crouch", &"hurt_air"]


func _hurt_animation() -> StringName:
	if crouched:
		return &"hurt_crouch"
	return &"hurt_air" if not is_on_floor() or velocity.y < -0.1 else &"hurt"


func _on_frame_changed() -> void:
	_damage_window = action in [&"attack", &"attack_air", &"attack_crouch"] and art.animation == action and art.frame >= first_damage_frame and art.frame <= last_damage_frame


func _apply_sword_damage() -> void:
	var hitbox: Area2D = low_hitbox if action == &"attack_crouch" else (air_hitbox if action == &"attack_air" else ground_hitbox)
	var collision: CollisionShape2D = hitbox.get_node("Collision")
	var query = PhysicsShapeQueryParameters2D.new()
	query.shape = collision.shape
	query.transform = collision.global_transform
	query.collision_mask = hitbox.collision_mask
	query.collide_with_areas = true
	query.exclude = [get_rid()]
	# Query the current editable shape during the drawn strike, rather than a
	# cached Area2D overlap list from a previous transform/physics tick.
	var hits: Array[Dictionary] = get_world_2d().direct_space_state.intersect_shape(query, 64)
	hits.sort_custom(func(a: Dictionary, b: Dictionary):
		return _hit_priority(a.collider) > _hit_priority(b.collider))
	# A guard stops subsequent attack frames, but every independent receiver
	# already touched by this strike must be resolved, regardless of query order.
	for result: Dictionary in hits:
		var target: Node2D = result.collider
		if target == self or not target.has_method("receive_hit"):
			continue
		var receiver: Node2D = target.call("get_hit_receiver") if target.has_method("get_hit_receiver") else target
		if not is_instance_valid(receiver):
			continue
		var identifier: int = receiver.get_instance_id()
		if _damaged_targets.has(identifier):
			continue
		_damaged_targets[identifier] = true
		if target.call("receive_hit", global_position, sword_damage):
			attack_hit.emit(receiver)

func _hit_priority(target: Node) -> int:
	return target.call("get_hit_priority") if target.has_method("get_hit_priority") else 0

## A deflected sword reverses its current drawing briefly, without taking
## health or granting immunity. Only a receiver that rejects a strike calls it.
func recoil_from_guard(origin: Vector2, duration: float = 0.18) -> void:
	if dead or not _is_attacking() or _guard_recoil_left > 0: return
	_guard_recoil_left = maxf(0.01, duration)
	_guard_recoil_duration = _guard_recoil_left
	_guard_recoil_frame = float(art.frame)
	_attack_wait = maxf(_attack_wait, duration + sword_recovery)
	_damage_window = false
	action = &"guard_recoil"
	art.pause()
	velocity.x = signf(global_position.x - origin.x) * 70.0


func _available_ladder(vertical: float) -> Area2D:
	# A ladder may deploy while the sensor is already inside its entry.
	# Use the current physics state rather than a cached overlap event.
	var sensor := ladder_detector.get_node("Collision") as CollisionShape2D
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = sensor.shape
	query.transform = sensor.global_transform
	query.collision_mask = ladder_detector.collision_mask
	query.collide_with_areas = true
	query.collide_with_bodies = false
	for hit: Dictionary in get_world_2d().direct_space_state.intersect_shape(query, 16):
		var area := hit.collider as Area2D
		if area == null: continue
		if not area.is_in_group("ladders") or not area.has_method("climbing_limits"):
			continue
		var limits: Vector2 = area.call("climbing_limits", standing_collision.get_rect().size.y)
		if vertical > 0 and global_position.y >= limits.y - 2:
			continue
		if vertical < 0 and global_position.y <= limits.x + 2:
			continue
		return area
	return null


func _move_on_ladder(vertical: float, delta: float) -> void:
	if action == &"climb_start":
		velocity = Vector2.ZERO
		return
	var limits: Vector2 = active_ladder.call("climbing_limits", standing_collision.get_rect().size.y)
	var next_y: float = clampf(global_position.y + vertical * climb_speed * delta, limits.x, limits.y)
	velocity = Vector2(0, (next_y - global_position.y) / delta)
	_move(delta)
	var jump_exit: bool = active_ladder.get("requires_jump_exit") == true
	if (global_position.y >= limits.y - 0.5 and vertical > 0) or (not jump_exit and global_position.y <= limits.x + 0.5 and vertical < 0):
		_leave_ladder()
		if art.sprite_frames.has_animation(&"climb_exit"):
			_play_action(&"climb_exit", 0.22)
		else:
			_show_static(&"idle")
	elif absf(actual_motion.y) > movement_threshold:
		_show_cycle(&"climb", -1.0 if actual_motion.y > 0 else 1.0)
	else:
		_show_cycle(&"climb_idle", 1.0)


func _leave_ladder() -> void:
	if is_instance_valid(active_ladder) and active_ladder.has_method("end_climb"):
		active_ladder.call("end_climb", self)
	active_ladder = null
	_set_facing(facing)
	_ladder_lock = 0.22
	velocity = Vector2.ZERO


func _choose_locomotion() -> void:
	if action != &"":
		return
	if active_ladder != null:
		return
	if not is_on_floor():
		_show_one_shot_pose(&"jump" if velocity.y < 0 else &"fall")
	elif crouched:
		if absf(actual_motion.x) > movement_threshold:
			_show_cycle(&"crawl", absf(actual_motion.x) / maxf(crawl_speed, 1))
		else:
			_show_cycle(&"crouch_idle", 1.0)
	elif absf(actual_motion.x) > movement_threshold:
		if not controls_enabled and art.sprite_frames.has_animation(&"walk"):
			_show_cycle(&"walk", absf(actual_motion.x) / 100.0)
		else:
			_show_cycle(&"run", absf(actual_motion.x) / maxf(run_speed, 1))
	else:
		_show_static(&"idle")


func _set_facing(direction: int) -> void:
	facing = -1 if direction < 0 else 1
	if art != null and weapon_pivot != null:
		art.flip_h = facing > 0 and active_ladder == null
		weapon_pivot.scale.x = float(facing)


func _select_clip(clip: StringName) -> bool:
	if art.sprite_frames == null or not art.sprite_frames.has_animation(clip):
		return false
	# Rear-view drawings retain their braid and sword side on the ladder.
	# Logical facing remains available for the next lateral action.
	art.flip_h = facing > 0 and clip not in [&"climb", &"climb_idle", &"climb_start", &"climb_exit"]
	if _last_pose != clip:
		_last_pose = clip
		state_changed.emit(clip)
	return true


func _show_static(clip: StringName) -> void:
	if not _select_clip(clip):
		return
	art.stop()
	art.animation = clip
	art.frame = 0
	art.speed_scale = 1.0


func _show_cycle(clip: StringName, speed: float) -> void:
	if not _select_clip(clip):
		return
	art.speed_scale = 1.0
	var starting: bool = art.animation != clip or not art.is_playing()
	art.play(clip, speed, speed < 0 and starting)


func _show_one_shot_pose(clip: StringName) -> void:
	if not _select_clip(clip):
		return
	if art.animation != clip:
		art.speed_scale = 1.0
		art.play(clip)


func _play_action(clip: StringName, duration: float = 0.0) -> void:
	action = clip
	_damage_window = false
	if not _select_clip(clip):
		return
	art.stop()
	art.speed_scale = 1.0
	if duration > 0:
		var exposure: float = 0.0
		for index: int in art.sprite_frames.get_frame_count(clip):
			exposure += art.sprite_frames.get_frame_duration(clip, index)
		var fps: float = maxf(art.sprite_frames.get_animation_speed(clip), 0.01)
		art.speed_scale = exposure / fps / duration
	art.play(clip)
	_on_frame_changed()


func _finish_action() -> void:
	if _is_attacking(): _attack_wait = maxf(_attack_wait, sword_recovery)
	action = &""
	_damage_window = false
	art.speed_scale = 1.0


func _on_animation_finished() -> void:
	if art.animation != action or dead:
		return
	if ground_pound.is_active() or venom.active or (room_light != null and room_light.active):
		return
	if _is_hurt():
		return
	if action == &"attack_start":
		_play_action(&"attack", attack_cooldown)
		sword_swung.emit()
		return
	if action == &"attack" and art.sprite_frames.has_animation(&"attack_end"):
		_play_action(&"attack_end", 0.12)
		return
	if action == &"dash":
		_end_dash()
	else:
		_finish_action()


func receive_hit(hit_origin: Vector2 = Vector2.INF, damage: int = 1) -> bool:
	if dead or _immune_left > 0:
		return false
	_guard_recoil_left = 0.0
	ground_pound.cancel()
	venom.cancel()
	if room_light != null: room_light.cancel()
	_cancel_heal()
	if action == &"dash":
		_end_dash()
	active_ladder = null
	_ladder_lock = 0.22
	_damage_window = false
	var push_direction: float = -float(facing)
	if hit_origin.is_finite() and absf(global_position.x - hit_origin.x) > 0.1:
		push_direction = signf(global_position.x - hit_origin.x)
		_set_facing(-int(push_direction))
	current_hearts = maxi(0, current_hearts - maxi(1, damage))
	hearts_changed.emit(current_hearts, maximum_hearts)
	_immune_left = damage_immunity
	_blink_elapsed = 0.0
	if current_hearts == 0:
		dead = true
		_immune_left = 0.0
		stun_remaining = 0.0
		_update_stun_effect()
		velocity.x = 0
		_play_action(&"defeat")
		if crouched:
			art.frame = mini(3, art.sprite_frames.get_frame_count(&"defeat") - 1)
		died.emit()
	else:
		_hurt_left = hurt_recovery
		velocity.x = push_direction * hurt_push
		_play_action(_hurt_animation(), hurt_recovery)
	_update_damage_blink()
	damage_received.emit(maxi(1, damage))
	return true


func _update_damage_blink(delta: float = 0.0) -> void:
	if not dead and _immune_left > 0.0:
		_blink_elapsed += delta
		var dimmed: bool = fposmod(_blink_elapsed, damage_blink_interval * 2.0) < damage_blink_interval
		art.self_modulate.a = _art_opacity * (damage_blink_opacity if dimmed else 1.0)
	else:
		_blink_elapsed = 0.0
		art.self_modulate.a = _art_opacity


func apply_stun(duration: float, effect_frames: SpriteFrames = null) -> void:
	if dead or duration <= 0 or not is_finite(duration):
		return
	ground_pound.cancel()
	venom.cancel()
	if room_light != null: room_light.cancel()
	_cancel_heal()
	var selected_frames: SpriteFrames = effect_frames if effect_frames != null else _default_stun_frames
	if stun_effect.sprite_frames != selected_frames:
		stun_effect.stop()
		stun_effect.sprite_frames = selected_frames
	if action == &"dash":
		_end_dash()
	active_ladder = null
	_ladder_lock = 0.22
	_jump_buffer = 0.0
	_coyote_left = 0.0
	_damage_window = false
	velocity.x = 0.0
	stun_remaining = maxf(stun_remaining, duration)
	if not _is_hurt():
		_finish_action()
		_show_stunned_pose()
	_update_stun_effect()


func is_stunned() -> bool:
	return not dead and stun_remaining > 0.0


func _show_stunned_pose() -> void:
	var clip: StringName = _hurt_animation()
	_show_static(clip)
	art.frame = art.sprite_frames.get_frame_count(clip) - 1


func _update_stun_effect() -> void:
	if stun_effect == null:
		return
	$StunAnchor.position = body.position + Vector2(0, body.shape.get_rect().position.y)
	if is_stunned():
		stun_effect.show()
		if not stun_effect.is_playing():
			stun_effect.play(&"stun")
	else:
		stun_effect.stop()
		stun_effect.hide()
		stun_effect.sprite_frames = _default_stun_frames


func restore_hearts(count: int = 1) -> void:
	if dead:
		return
	current_hearts = mini(maximum_hearts, current_hearts + maxi(0, count))
	hearts_changed.emit(current_hearts, maximum_hearts)


func start_heal() -> bool:
	if not can_heal or not controls_enabled or is_in_dialogue() or is_swimming() or dead or is_stunned() or action != &"" or active_ladder != null or not is_on_floor():
		return false
	if current_healing_charges <= 0 or current_hearts >= maximum_hearts or absf(velocity.x) > movement_threshold:
		return false
	if absf(Input.get_axis(left_action, right_action)) > 0.1:
		return false
	if Input.is_action_just_pressed(jump_action) or Input.is_action_just_pressed(attack_action) or Input.is_action_just_pressed(dash_action):
		return false
	action = &"heal"
	healing_remaining = healing_duration
	_damage_window = false
	_jump_buffer = 0.0
	_show_static(&"crouch_idle" if crouched else &"idle")
	_update_healing_icon()
	healing_started.emit()
	return true


func restore_healing_charges(count: int = 1) -> bool:
	if dead or count <= 0 or current_healing_charges >= maximum_healing_charges:
		return false
	var before: int = current_healing_charges
	current_healing_charges = mini(maximum_healing_charges, current_healing_charges + count)
	healing_charges_changed.emit(current_healing_charges, maximum_healing_charges)
	healing_charge_received.emit(current_healing_charges - before)
	return true


func _cancel_heal(completed: bool = false) -> void:
	if action != &"heal":
		return
	_finish_action()
	healing_remaining = 0.0
	_update_healing_icon()
	healing_finished.emit(completed)


func _update_healing_icon() -> void:
	if healing_icon == null:
		return
	healing_icon.visible = action == &"heal" and not dead
	var progress: float = clampf(1.0 - healing_remaining / maxf(healing_duration, 0.001), 0.0, 1.0)
	healing_icon.position = _healing_icon_position + Vector2(0, -8 * progress)
	healing_icon.modulate.a = lerpf(0.35, 1.0, progress)


## Switch only the presentation and capabilities: health, motion and the
## character instance survive receiving (or restoring) the rabbit's sword.
func equip_sword(frames: SpriteFrames) -> void:
	if frames == null:
		return
	animation_frames = frames
	can_attack = true
	can_heal = true
	_last_pose = &""
	if action == &"":
		_choose_locomotion()

func grant_sword_upgrade() -> void:
	sword_damage = maxi(sword_damage, 2)

func grant_double_jump() -> void:
	maximum_air_jumps = maxi(maximum_air_jumps, 1)

func grant_heart_upgrade(capacity: int = 4) -> void:
	if maximum_hearts >= capacity: return
	var added: int = capacity-maximum_hearts
	maximum_hearts = capacity
	restore_hearts(maximum_hearts)
	heart_capacity_increased.emit(added)

func grant_poison() -> void:
	if can_poison: return
	can_poison = true
	poison_unlocked.emit()

func grant_ground_pound() -> void:
	if can_ground_pound: return
	can_ground_pound = true
	ground_pound_unlocked.emit()

## Dialogue owns locomotion without changing presentation/transition locks.
## E remains available to the level's central interaction controller.
func set_dialogue_pose(pose: StringName) -> void:
	if not is_in_dialogue() or not art.sprite_frames.has_animation(pose): return
	dialogue_pose = pose
	_show_static(pose)

func begin_dialogue(partner: Node) -> bool:
	if not is_instance_valid(partner) or dead or not controls_enabled or is_stunned() or _is_hurt(): return false
	if is_in_dialogue() and _dialogue_partner != partner: return false
	_dialogue_partner = partner
	dialogue_pose = &"idle"
	_dialogue_release_frames = 0
	ground_pound.cancel()
	venom.cancel()
	if room_light != null: room_light.cancel()
	_cancel_heal()
	_jump_buffer = 0.0
	_dash_left = 0.0
	velocity.x = 0.0
	_finish_action()
	_show_static(&"crouch_idle" if crouched else &"idle")
	return true

func end_dialogue(partner: Node) -> void:
	if _dialogue_partner != partner: return
	_dialogue_partner = null
	dialogue_pose = &"idle"
	_dialogue_release_frames = 1
	_jump_buffer = 0.0

func is_in_dialogue() -> bool:
	return is_instance_valid(_dialogue_partner) and not _dialogue_partner.is_queued_for_deletion() and _dialogue_partner.is_inside_tree()

func stop_for_presentation() -> void:
	_guard_recoil_left = 0.0
	_presentation_walk_speed = 0.0
	ground_pound.cancel()
	venom.cancel()
	if room_light != null: room_light.cancel()
	controls_enabled = false
	_cancel_heal()
	_jump_buffer = 0
	_dash_left = 0
	_damage_window = false
	velocity.x = 0
	art.self_modulate.a = _art_opacity
	crouched = false
	_refresh_geometry()
	_finish_action()
	_show_static(&"idle")

func set_presentation_walk(speed: float) -> void:
	_presentation_walk_speed = speed if not controls_enabled and not dead else 0.0
	if is_zero_approx(_presentation_walk_speed):
		velocity.x = 0.0
		if not controls_enabled and not dead: _show_static(&"idle")


func reset_to_spawn() -> void:
	respawn_at(_spawn, maximum_hearts, mini(initial_healing_charges, maximum_healing_charges))


func respawn_at(spawn_position: Vector2, hearts: int, healing_charges: int) -> void:
	_guard_recoil_left = 0.0
	_presentation_walk_speed = 0.0
	_dialogue_partner = null
	_dialogue_release_frames = 0
	ground_pound.cancel(true)
	venom.cancel(true)
	if room_light != null: room_light.cancel()
	_cancel_heal()
	water = null
	_water_lock = 0.0
	_swim_transition = 0.0
	global_position = spawn_position
	velocity = Vector2.ZERO
	actual_motion = Vector2.ZERO
	current_hearts = clampi(hearts, 1, maximum_hearts)
	current_healing_charges = clampi(healing_charges, 0, maximum_healing_charges)
	dead = false
	crouched = false
	active_ladder = null
	air_dashes_used = 0
	air_jumps_used = 0
	_coyote_left = 0
	_jump_buffer = 0
	_dash_left = 0
	_dash_wait = 0
	_attack_wait = 0
	_hurt_left = 0
	stun_remaining = 0.0
	_update_stun_effect()
	_immune_left = 0
	_update_damage_blink()
	_ladder_lock = 0
	_damaged_targets.clear()
	_finish_action()
	_set_facing(initial_direction)
	_refresh_geometry()
	_show_static(&"idle")
	hearts_changed.emit(current_hearts, maximum_hearts)
	healing_charges_changed.emit(current_healing_charges, maximum_healing_charges)
	respawned.emit()
