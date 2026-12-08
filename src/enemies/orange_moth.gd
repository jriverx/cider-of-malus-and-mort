@tool
class_name OrangeMoth
extends CharacterBody2D

signal died

@export_group("Resistencia")
@export_range(1, 100, 1) var hits_to_defeat: int = 4
@export var hurt_recovery: float = 0.25
@export var hurt_push: float = 60.0

@export_group("Vuelo de patrulla")
@export var flight_speed: float = 42.0
@export var patrol_distance: float = 144.0
@export var acceleration: float = 180.0
@export var hover_amplitude: float = 16.0
@export var hover_frequency: float = 1.8
@export var flight_bounds := Rect2(-4096, -4096, 8192, 8192)
@export var cleanup_y: float = 1800.0
@export_enum("Izquierda:-1", "Derecha:1") var initial_direction: int = -1

@export_group("Presentación")
@export var animation_frames: SpriteFrames
@export var artwork_scale: float = 0.20
@export var frame_origin := Vector2(256, 320)
@export var gravity: float = 1450.0
@export var corpse_duration: float = 0.8
@export_group("Embestida")
@export var attack_distance: float = 200.0
@export var attack_preparation: float = 0.5
@export var attack_speed: float = 250.0
@export var attack_duration: float = 0.4
@export var attack_recovery: float = 1.3

@onready var art: AnimatedSprite2D = $Presentation/Visual/Art
@onready var contact: EnemyContactDamage = $Contact
@onready var hit_response: EnemyHitResponse = $HitResponse
@onready var poison: EnemyPoisonStatus = $PoisonStatus
var remaining_hits: int = 4
var dead: bool = false
var fell_into_void: bool = false
var state: StringName = &"fly"
var facing: int = -1
var _home := Vector2.ZERO
var _clock: float = 0.0
var _elapsed: float = 0.0
var _suspended: bool = false
var _corpse_fading: bool = false
var _falling: bool = false
var _attack_wait: float = 0.8
var _attack_direction := Vector2.LEFT


func _ready() -> void:
	$Presentation/Visual.scale = Vector2.ONE * artwork_scale
	art.centered = false
	art.offset = -frame_origin
	if animation_frames != null: art.sprite_frames = animation_frames
	_set_facing(initial_direction)
	if Engine.is_editor_hint(): return
	remaining_hits = hits_to_defeat
	_home = global_position
	_enter(&"fly")


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint(): return
	if dead:
		_step_defeat(delta)
		return
	if global_position.y > flight_bounds.end.y + 128.0:
		_defeat_from_fall()
		return
	var hero := get_tree().get_first_node_in_group("player") as Elizabeth
	if is_instance_valid(hero) and hero.dead: suspend_attacks()
	if _suspended: return
	if not _falling and not flight_bounds.grow(128).has_point(global_position):
		global_position = _bounded(_home)
		velocity = Vector2.ZERO
	_clock += delta
	_attack_wait = maxf(0.0, _attack_wait - delta)
	if poison.is_paralyzed() or _falling:
		motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED
		velocity.x = move_toward(velocity.x, 0, acceleration * delta)
		velocity.y = minf(950.0, velocity.y + gravity * delta)
		move_and_slide()
		_falling = not is_on_floor() and global_position.y > flight_bounds.end.y
		return
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	if state == &"hurt":
		_elapsed += delta
		velocity = velocity.move_toward(Vector2.ZERO, acceleration * delta)
		_move_flying(delta)
		if _elapsed >= hurt_recovery: _enter(&"fly")
		return
	if state in [&"prepare", &"attack", &"recover"]:
		_elapsed += delta
		if state == &"prepare":
			velocity = Vector2.ZERO
			if _elapsed >= attack_preparation:
				_enter(&"attack")
				_play(&"attack", attack_duration)
		elif state == &"attack":
			velocity = _attack_direction * attack_speed
			_move_flying(delta)
			if _elapsed >= attack_duration:
				_enter(&"recover")
				_play(&"fly")
		else:
			velocity = ( _home - global_position).limit_length(flight_speed * 2.0)
			_move_flying(delta)
			if _elapsed >= attack_recovery:
				_attack_wait = 1.0
				_enter(&"fly")
		return
	if _attack_wait <= 0 and is_instance_valid(hero) and not hero.dead and not EncounterLimit.is_protected(hero):
		var aim := hero.global_position + Vector2(0, -64)
		var origin := global_position + Vector2(0, -8)
		if origin.distance_to(aim) <= attack_distance and flight_bounds.has_point(aim):
			var ray := PhysicsRayQueryParameters2D.create(origin, aim, 1, [get_rid()])
			if get_world_2d().direct_space_state.intersect_ray(ray).is_empty():
				_attack_direction = origin.direction_to(aim)
				_set_facing(1 if _attack_direction.x > 0 else -1)
				_enter(&"prepare")
				art.animation = &"attack"
				art.frame = 0
				art.pause()
				return
	# The route depends only on its origin and elapsed time, never on Elizabeth.
	var left: float = maxf(_home.x - patrol_distance, flight_bounds.position.x)
	var right: float = minf(_home.x + patrol_distance, flight_bounds.end.x)
	if global_position.x <= left and facing < 0: _set_facing(1)
	elif global_position.x >= right and facing > 0: _set_facing(-1)
	var target_y: float = clampf(_home.y + sin(_clock * hover_frequency) * hover_amplitude, flight_bounds.position.y, flight_bounds.end.y)
	var desired := Vector2(facing * flight_speed, clampf((target_y - global_position.y) * 4.0, -40, 40))
	velocity = velocity.move_toward(desired, acceleration * delta)
	_move_flying(delta)


func _bounded(point: Vector2) -> Vector2:
	return point.clamp(flight_bounds.position, flight_bounds.end)


func _move_flying(delta: float) -> void:
	var collision: KinematicCollision2D = move_and_collide(velocity * delta)
	if collision != null:
		if absf(collision.get_normal().x) > 0.5: _set_facing(-facing)
		velocity = velocity.slide(collision.get_normal())
	var bounded: Vector2 = _bounded(global_position)
	if not is_equal_approx(bounded.x, global_position.x): _set_facing(-facing)
	global_position = bounded


func _set_facing(direction: int) -> void:
	facing = -1 if direction < 0 else 1
	art.flip_h = facing > 0


func _enter(next: StringName) -> void:
	state = &"fly" if next == &"idle" else next
	_elapsed = 0.0
	_play(state, hurt_recovery if state == &"hurt" else (0.4 if state == &"defeat" else 0.0))


func _play(clip: StringName, duration: float = 0.0) -> void:
	if not art.sprite_frames.has_animation(clip): return
	art.stop()
	art.speed_scale = 1.0
	if duration > 0:
		var exposure: float = 0.0
		for index: int in art.sprite_frames.get_frame_count(clip):
			exposure += art.sprite_frames.get_frame_duration(clip, index)
		art.speed_scale = exposure / art.sprite_frames.get_animation_speed(clip) / duration
	art.play(clip)


func receive_hit(hit_origin: Vector2 = Vector2.INF, damage: int = 1, with_reaction: bool = true) -> bool:
	if dead or _suspended: return false
	remaining_hits = maxi(0, remaining_hits - maxi(1, damage))
	GameAudio.enemy_damaged()
	if with_reaction: hit_response.flash()
	if remaining_hits == 0:
		dead = true
		contact.active = false
		collision_layer = 0
		motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED
		poison.clear()
		velocity.x *= 0.2
		_enter(&"defeat_air")
		died.emit()
	elif with_reaction and hit_response.try_stagger():
		var away: Vector2 = global_position - hit_origin if hit_origin.is_finite() else Vector2(-facing, 0)
		velocity = away.normalized() * hurt_push if away.length() > 1 else Vector2(-facing * hurt_push, -20)
		_enter(&"hurt")
	return true


func _defeat_from_fall() -> void:
	if dead: return
	fell_into_void = true
	remaining_hits = 0
	dead = true
	contact.active = false
	collision_layer = 0
	poison.clear()
	died.emit()
	queue_free()


func _step_defeat(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0, acceleration * delta)
	velocity.y = minf(950.0, velocity.y + gravity * delta)
	move_and_slide()
	if state == &"defeat_air" and is_on_floor():
		_enter(&"defeat")
	elif state == &"defeat":
		_elapsed += delta
		if _elapsed >= corpse_duration and not _corpse_fading:
			_corpse_fading = true
			var fade := create_tween()
			fade.tween_property(self, "modulate:a", 0.0, 0.25)
			fade.tween_callback(queue_free)
	if global_position.y > cleanup_y: queue_free()


func can_deal_contact_damage() -> bool:
	if dead or _suspended or state != &"attack": return false
	var hero := get_tree().get_first_node_in_group("player") as Elizabeth
	return not is_instance_valid(hero) or not hero.dead


func receive_poison(origin: Vector2) -> bool:
	return poison.apply(origin) if not dead and not _suspended else false


func suspend_attacks() -> void:
	if _suspended: return
	_suspended = true
	contact.active = false
	poison.clear()
	velocity = Vector2.ZERO
	art.pause()


func occupied_rect() -> Rect2:
	return Rect2(global_position + Vector2(-40, -44 if not dead else -28), Vector2(80, 72 if not dead else 42))
