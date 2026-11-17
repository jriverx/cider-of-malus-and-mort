class_name EdenGuardians
extends Node2D

signal died
signal combat_started
signal rain_started
signal rain_finished
signal defeat_finished
@export var hits_to_defeat: int = 90
@export var rain_thresholds := PackedInt32Array([60, 30])
@export var rain_duration: float = 3.0
@export var intro_duration: float = 1.6
@export var double_bite_delay: float = 0.85
@export var decision_pause: float = 0.35
@export var seed_value: int = 41
@export var minimum_separation: float = 220.0
@onready var left: EdenSerpent = $Left
@onready var right: EdenSerpent = $Right
var remaining_hits: int = 90
var dead: bool = false
var suspended: bool = false
var state: StringName = &"dormant"
var elapsed: float = 0.0
var stun_remaining: float = 0.0
var hero: Elizabeth
var _pattern: int = 0
var _rain_index: int = 0
var _second_bite: bool = false
var _poison_elapsed: float = -1.0
var _poison_tick: int = 1
var _poison_origin := Vector2.ZERO
var _last_pattern: int = -1
var _primary: EdenSerpent
var _secondary: EdenSerpent
var _rng := RandomNumberGenerator.new()
var _hit_targets: Dictionary = {}

func _ready() -> void:
	remaining_hits = hits_to_defeat
	process_physics_priority = -10
	_rng.seed = seed_value

func begin(player: Elizabeth) -> void:
	hero = player
	state = &"intro"
	elapsed = 0.0

func _physics_process(delta: float) -> void:
	if suspended or state == &"dormant": return
	if is_instance_valid(hero) and hero.dead:
		stop()
		return
	if dead:
		elapsed += delta
		if elapsed >= 1.0 and state != &"finished":
			state = &"finished"
			defeat_finished.emit()
		return
	_tick_poison(delta)
	if dead: return
	stun_remaining = maxf(0.0, stun_remaining - delta)
	if stun_remaining > 0: return
	elapsed += delta
	match state:
		&"intro":
			if elapsed >= intro_duration:
				state = &"rest"
				elapsed = 0
				combat_started.emit()
		&"rest":
			if elapsed < decision_pause: return
			if _rain_index < rain_thresholds.size() and remaining_hits <= rain_thresholds[_rain_index]:
				left.withdraw(); right.withdraw()
				state = &"withdraw"
				elapsed = 0
			else:
				var choices: Array[int] = [0, 1, 2]
				choices.erase(_last_pattern)
				_pattern = choices[_rng.randi_range(0, choices.size() - 1)]
				_last_pattern = _pattern
				_primary = right if _pattern == 1 else left
				_secondary = left if _primary == right else right
				state = &"positioning"
				elapsed = 0
				_second_bite = false
				var direction: float = signf(hero.global_position.x - _primary.global_position.x)
				if direction == 0: direction = _primary.facing
				var desired: float = hero.global_position.x - global_position.x - direction * 230
				desired = clampf(desired, _primary.position.x - 150, _primary.position.x + 150)
				_primary.reposition_to(limited_position(_primary, desired), hero)
		&"positioning":
			if _primary.state == &"ready":
				_hit_targets = {}
				_primary.begin_bite(hero, 2.4 if _pattern == 2 else 2.0, _hit_targets)
				state = &"biting"
				elapsed = 0
		&"biting":
			if _pattern == 2 and not _second_bite and elapsed >= double_bite_delay:
				_second_bite = true
				_secondary.begin_bite(hero, 2.4, _hit_targets)
			if left.state == &"idle" and right.state == &"idle":
				state = &"rest"
				elapsed = 0
		&"withdraw":
			if left.state == &"hidden" and right.state == &"hidden":
				state = &"rain"
				elapsed = 0
				rain_started.emit()
		&"rain":
			if elapsed >= rain_duration:
				_rain_index += 1
				rain_finished.emit()
				left.come_back(); right.come_back()
				state = &"return"
				elapsed = 0
		&"return":
			if left.state == &"idle" and right.state == &"idle":
				state = &"rest"
				elapsed = 0

func limited_position(snake: EdenSerpent, desired: float) -> float:
	var minimum: float = 220.0 if snake == left else left.position.x + minimum_separation
	var maximum: float = right.position.x - minimum_separation if snake == left else 1060.0
	return clampf(desired, minimum, maximum)

func vulnerable() -> bool:
	return not dead and not suspended and (left.head.active or right.head.active)

func receive_hit(origin: Vector2 = Vector2.INF, damage: int = 1, with_reaction: bool = true) -> bool:
	if not vulnerable(): return false
	return _damage(origin, damage, with_reaction)

func _damage(_origin: Vector2, damage: int, reaction: bool) -> bool:
	remaining_hits = maxi(0, remaining_hits - maxi(1, damage))
	GameAudio.enemy_damaged()
	if reaction: left.flash(); right.flash()
	if remaining_hits == 0:
		dead = true
		_poison_elapsed = -1
		state = &"defeat"
		elapsed = 0
		left.defeat(); right.defeat()
		died.emit()
	return true

func receive_poison(origin: Vector2) -> bool:
	if not vulnerable() or _poison_elapsed >= 0: return false
	_poison_elapsed = 0
	_poison_tick = 1
	_poison_origin = origin
	stun_remaining = 1.0
	return true

func _tick_poison(delta: float) -> void:
	if _poison_elapsed < 0: return
	_poison_elapsed += delta
	while _poison_tick <= 6 and _poison_elapsed >= _poison_tick and not dead:
		_poison_tick += 1
		_damage(_poison_origin, 1, false)
	if _poison_elapsed >= 6: _poison_elapsed = -1

func stop() -> void:
	suspended = true
	left.head.active = false
	right.head.active = false
	left.attack.cancel(); right.attack.cancel()
	_poison_elapsed = -1
