extends EdenEnemy

@export_group("Flight")
@export var approach_speed: float = 45.0
@export var flight_height: float = 92.0
@export var hover_arrival_distance: float = 16.0
@export var acceleration: float = 260.0
@export var attack_distance: float = 220.0
@export var preparation_duration: float = 0.55
@export var charge_speed: float = 350.0
@export var charge_duration: float = 0.5
@export var braking_duration: float = 0.3
@export var recovery_duration: float = 1.5
@export_group("Wandering")
@export var wander_speed: float = 32.0
@export var wander_distance: float = 224.0
@export var wander_pause: float = 0.65
var _charge_direction := Vector2.RIGHT
var _flight_time: float = 0.0
var _damage_visual_left: float = 0.0
var _wander_direction: int = 1
var _wander_pause_left: float = 0.0
@onready var hurt_art: AnimatedSprite2D = $Presentation/Facing/Visual/HurtArt

func _ready() -> void:
	super._ready()
	initialize_spawn()

func initialize_spawn() -> void:
	super.initialize_spawn()
	global_position.y -= flight_height
	_wander_direction = facing
	_wander_pause_left = 0.0

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _damage_visual_left <= 0.0: return
	_damage_visual_left = maxf(0.0, _damage_visual_left - delta)
	hurt_art.self_modulate = art.self_modulate
	if _damage_visual_left <= 0.0 or dead or _suspended:
		_damage_visual_left = 0.0
		hurt_art.hide()
		hurt_art.stop()
		art.show()

func receive_hit(hit_origin: Vector2 = Vector2.INF, damage: int = 1, with_reaction: bool = true) -> bool:
	var accepted := super.receive_hit(hit_origin, damage, with_reaction)
	if not accepted: return false
	if dead:
		_damage_visual_left = 0.0
		hurt_art.hide()
		hurt_art.stop()
		art.show()
	elif with_reaction:
		# React visually to every sword impact, including committed charges and
		# stagger resistance. The attack timeline and physical body keep running.
		_damage_visual_left = hurt_duration
		var frames: SpriteFrames = hurt_art.sprite_frames
		var exposure: float = 0.0
		for i: int in frames.get_frame_count(&"hurt"):
			exposure += frames.get_frame_duration(&"hurt", i)
		hurt_art.speed_scale = exposure / frames.get_animation_speed(&"hurt") / maxf(hurt_duration, 0.01)
		hurt_art.stop()
		hurt_art.play(&"hurt")
		hurt_art.self_modulate = art.self_modulate
		hurt_art.show()
		art.hide()
	return true

func _tick_species(delta: float) -> void:
	_flight_time += delta
	match state:
		&"idle":
			var aim: Vector2
			var following := _target()
			var speed: float = approach_speed
			if following:
				aim = _origin + Vector2(0, -flight_height)
				aim.x = _player.global_position.x
				aim.y = _player.global_position.y - flight_height
				var dx: float = aim.x - global_position.x
				if absf(dx) > 24.0: _set_facing(int(signf(dx)))
				if global_position.distance_to(aim) <= attack_distance and absf(aim.y - global_position.y) <= hover_arrival_distance:
					velocity = Vector2.ZERO
					_charge_direction = ((_player.global_position + Vector2(0, -64)) - (global_position + Vector2(0, -70))).normalized()
					if _charge_direction.is_zero_approx(): _charge_direction = Vector2(float(facing), 0.0)
					_enter(&"prepare")
					_play(&"prepare", preparation_duration)
					return
			else:
				aim = _wander_aim(delta)
				speed = maxf(0.0, wander_speed)
			aim.y += sin(_flight_time * 2.2) * 3.0
			var difference := aim - global_position
			var desired := difference.limit_length(speed)
			if absf(difference.x) < (24.0 if following else 8.0): desired.x = 0.0
			velocity = velocity.move_toward(desired, acceleration * delta)
			if not following and absf(velocity.x) > 4.0: _set_facing(int(signf(velocity.x)))
		&"prepare":
			velocity = Vector2.ZERO
			if state_elapsed >= preparation_duration:
				_enter(&"charge")
				_play(&"charge", charge_duration)
				_begin_attack()
				attack_enabled = true
				velocity = _charge_direction * charge_speed
		&"charge":
			attack_enabled = true
			if state_elapsed >= charge_duration or is_on_wall() or is_on_floor() or is_on_ceiling():
				_enter(&"brake")
				_play(&"brake", braking_duration)
		&"brake":
			velocity = velocity.move_toward(Vector2.ZERO, charge_speed / maxf(braking_duration, 0.01) * delta)
			if state_elapsed >= braking_duration:
				_enter(&"rest")
		&"rest":
			velocity = Vector2.ZERO
			if state_elapsed >= recovery_duration: _enter(&"idle")

func _wander_aim(delta: float) -> Vector2:
	var aim := Vector2(global_position.x, _origin.y - flight_height)
	if wander_distance <= 0.0 or wander_speed <= 0.0: return aim
	_wander_pause_left = maxf(0.0, _wander_pause_left - delta)
	if _wander_pause_left > 0.0: return aim
	var destination: float = _origin.x + float(_wander_direction) * wander_distance
	var dx: float = destination - global_position.x
	var probe := global_position + Vector2(0, -56)
	# Turn before touching terrain, then pause instead of reversing every frame.
	if absf(dx) <= 8.0 or not _line_clear(probe, probe + Vector2(signf(dx) * 48.0, 0)):
		_wander_direction *= -1
		_wander_pause_left = maxf(0.1, wander_pause)
		return aim
	aim.x = destination
	return aim

func _move(_delta: float) -> void:
	move_and_slide()

func _committed() -> bool:
	return state == &"charge" or state == &"brake"

func can_deal_contact_damage() -> bool:
	return super.can_deal_contact_damage() and state == &"charge"
