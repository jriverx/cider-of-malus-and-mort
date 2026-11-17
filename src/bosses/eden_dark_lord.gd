class_name EdenDarkLord
extends EdenBossVisual

signal died
signal phase_changed(phase: int)
signal stream_requested(destination: Vector2, duration: float)
signal stream_cancelled
signal summons_requested
signal summons_dismissed
signal tree_ready
signal weak_point_opened
signal knocked_down
signal recovered
signal guarded(origin: Vector2)
signal poison_blocked

## 100 strikes with the final improved sword (3 damage).
@export var hits_to_defeat: int = 300
@export var second_phase_threshold: int = 200
@export var third_phase_threshold: int = 100
@export var seed_value: int = 19
@export_group("Movement")
@export var movement_speed: float = 65.0
@export var horizontal_limits := Vector2(320, 960)
@export var preferred_distance := Vector2(180, 240)
@export var maximum_reposition: float = 130.0
@export var movement_blend: float = 0.10
@export_group("Vulnerability")
@export var weak_point_duration: float = 1.5
## Four strikes from the final sword (3 damage each), retained between openings.
@export var weak_point_health: int = 12
@export var collapse_duration: float = 0.35
@export var exhausted_duration: float = 4.0
@export var exhausted_breath_cycle: float = 2.8
@export var stand_duration: float = 0.50
@export var shield_recoil_duration: float = 0.18
@export var poison_thought_interval: float = 12.0
@export_group("Attacks")
@export var preparation_duration: float = 0.75
@export var staff_duration: float = 0.375
@export var claw_preparation: float = 0.65
@export var claw_duration: float = 0.30
@export var recovery_duration: float = 0.65
@export var stream_preparation: float = 0.95
@export var spit_duration: float = 0.75
@export var stream_recovery: float = 0.85
@export var stream_cooldown: float = 5.5
@export var final_stream_cooldown: float = 4.5
@export var attacks_between_streams: int = 1
@export var stream_reach := Vector2(96, 900)
@export var charge_preparation: float = 0.75
@export var charge_duration: float = 0.65
@export var charge_speed: float = 360.0
@export var maximum_charge_distance: float = 234.0
@export var sweep_preparation: float = 0.70
@export var sweep_duration: float = 0.40
@export var staff_combo_preparation: float = 0.45
@export var charge_combo_preparation: float = 0.55
@export_group("Summoning and defeat")
@export var summon_duration: float = 1.20
@export var summon_cooldown: float = 18.0
@export var final_summon_cooldown: float = 12.0
@export var attacks_between_summons: int = 2
@export var petrification_duration: float = 3.0
@export var tree_growth_duration: float = 3.0
@onready var wound: EdenDarkLordPart = $Facing/Wound
@onready var weak_point: EdenDarkLordPart = $Facing/WeakPoint
@onready var weapon: EdenAttackSweep = $Facing/Weapon
@onready var charge_area: EdenAttackSweep = $Facing/Charge
@onready var low_sweep: EdenAttackSweep = $Facing/LowSweep
@onready var mouth: Marker2D = $Facing/Mouth
@onready var poison_effect: AnimatedSprite2D = $Facing/PoisonEffect
var remaining_hits: int = 300
var weak_point_remaining: int = 12
var dead: bool = false
var suspended: bool = false
var phase: int = 1
var state: StringName = &"dormant"
var hero: Elizabeth
var facing: int = 1
var _action: StringName = &"staff"
var _last_action: StringName
var _pattern: Array[StringName] = []
var _combo_index: int = 0
var _emitted: bool = false
var _direct_attacks: int = 2
var _since_move: int = 0
var _stream_wait: float = 0.0
var _stream_destination := Vector2.ZERO
var _move_destination: float = 640.0
var _move_velocity: float = 0.0
var _charge_origin: float = 640.0
var _targets: Dictionary = {}
var _summon_wait: float = 0.0
var _patterns_since_summon: int = 0
var summons_active: bool = false
var _rng := RandomNumberGenerator.new()
var _poison_elapsed: float = -1.0
var _poison_tick: int = 1
var _stun_remaining: float = 0.0
var _poison_hint_wait: float = 0.0

func _ready() -> void:
	super._ready()
	remaining_hits = hits_to_defeat
	weak_point_remaining = maxi(1, weak_point_health)
	_rng.seed = seed_value
	wound.active = false
	weak_point.active = false
	poison_effect.hide()
	poison_effect.animation_finished.connect(poison_effect.hide)
	hide()

func begin(player: Elizabeth) -> void:
	hero = player
	show()
	state = &"intro"
	play_clip(&"idle", 1.6)

func _physics_process(delta: float) -> void:
	if suspended or state == &"dormant": return
	if is_instance_valid(hero) and hero.dead:
		stop()
		return
	_stream_wait = maxf(0.0, _stream_wait - delta)
	_summon_wait = maxf(0.0, _summon_wait - delta)
	_poison_hint_wait = maxf(0.0, _poison_hint_wait - delta)
	# Exhaustion has its own clock; poison never extends its damage window.
	if not dead: _tick_poison(delta)
	_stun_remaining = maxf(0.0, _stun_remaining - delta)
	advance_clip(delta)
	match state:
		&"intro":
			if clip_elapsed >= clip_duration:
				wound.active = true
				_next_pattern()
		&"move": _step_movement(delta)
		&"prepare":
			if clip_elapsed >= clip_duration: _start_strike()
		&"attack": _step_strike(delta)
		&"recover":
			if clip_elapsed >= clip_duration:
				if _combo_index + 1 < _pattern.size():
					_combo_index += 1
					_prepare_action(true)
				else:
					_patterns_since_summon += 1
					_open_weak_point()
		&"open":
			if clip_elapsed >= weak_point_duration:
				weak_point.active = false
				_enter_stand()
		&"collapse":
			if clip_elapsed >= collapse_duration:
				state = &"exhausted"
				play_clip(&"downed", exhausted_breath_cycle)
				_exhausted_left = exhausted_duration
		&"exhausted":
			_exhausted_left = maxf(0.0, _exhausted_left - delta)
			if _exhausted_left <= 0: _enter_stand()
		&"stand":
			if clip_elapsed >= stand_duration:
				recovered.emit()
				_next_pattern()
		&"summon":
			if clip_elapsed >= summon_duration:
				summons_active = true
				_summon_wait = final_summon_cooldown if phase == 3 else summon_cooldown
				summons_requested.emit()
				_open_weak_point()
		&"petrify":
			if clip_elapsed >= clip_duration:
				state = &"growing"
				play_clip(&"tree_grow", tree_growth_duration)
		&"growing":
			if clip_elapsed >= clip_duration:
				state = &"tree"
				play_clip(&"tree_final", 1)
				tree_ready.emit()

var _exhausted_left: float = 0.0

func _cancel_attack() -> void:
	weapon.cancel()
	charge_area.cancel()
	low_sweep.cancel()
	stream_cancelled.emit()

func _open_weak_point() -> void:
	_cancel_attack()
	state = &"open"
	weak_point.active = true
	play_clip(&"weak_open", weak_point_duration)
	weak_point_opened.emit()

func receive_weak_hit(origin: Vector2, damage: int = 1) -> bool:
	if dead or suspended or state != &"open" or not weak_point.active: return false
	# Only the exposed rear flank, never a frontal hit through the body.
	if not origin.is_finite() or (origin.x - global_position.x) * facing > -25: return false
	weak_point_remaining = maxi(0, weak_point_remaining - maxi(1, damage))
	flash()
	GameAudio.enemy_damaged()
	if weak_point_remaining > 0: return true
	weak_point.active = false
	_cancel_attack()
	state = &"collapse"
	play_clip(&"collapse", collapse_duration)
	knocked_down.emit()
	return true

func _enter_stand() -> void:
	weak_point.active = false
	var was_down: bool = state == &"exhausted"
	if was_down: weak_point_remaining = maxi(1, weak_point_health)
	state = &"stand"
	play_clip(&"stand" if was_down else &"idle", stand_duration)

func _next_pattern() -> void:
	if dead or suspended or not is_instance_valid(hero) or hero.dead: return
	var next_phase: int = 3 if remaining_hits <= third_phase_threshold else (2 if remaining_hits <= second_phase_threshold else 1)
	if next_phase != phase:
		phase = next_phase
		phase_changed.emit(phase)
		if phase >= 2:
			_summon_wait = 0.0
			_patterns_since_summon = attacks_between_summons
	if phase >= 2 and not summons_active and _summon_wait <= 0 and _patterns_since_summon >= attacks_between_summons:
		_patterns_since_summon = 0
		_cancel_attack()
		state = &"summon"
		play_clip(&"summon", summon_duration)
		return
	_choose_action()

func _choose_action(allow_reposition: bool = true) -> void:
	if dead or suspended or not is_instance_valid(hero) or hero.dead: return
	var dx: float = hero.global_position.x - global_position.x
	if allow_reposition and (absf(dx) > 290 or absf(dx) < preferred_distance.x or _since_move >= 2):
		if _start_movement(dx): return
	facing = 1 if dx >= 0 else -1
	$Facing.scale.x = float(facing)
	var choices: Array[StringName] = [&"staff", &"claw"]
	if absf(dx) > 260: choices.erase(&"claw")
	var stream_ready: bool = _stream_wait <= 0 and _direct_attacks >= attacks_between_streams
	if stream_ready: choices.append_array([&"spit", &"spit"])
	if phase >= 2: choices.append_array([&"charge", &"staff_claw"])
	if phase >= 3: choices.append_array([&"sweep", &"charge_sweep"])
	if choices.size() > 1: choices.erase(_last_action)
	# Prefer the ranged attack when the player is beyond melee range. Otherwise
	# weight it without allowing unlucky rolls to suppress it indefinitely.
	if stream_ready and (absf(dx) > 300 or _direct_attacks >= maxi(3, attacks_between_streams)):
		_last_action = &"spit"
	else:
		_last_action = choices[_rng.randi_range(0, choices.size() - 1)]
	_pattern.assign([&"staff", &"claw"] if _last_action == &"staff_claw" else ([&"charge", &"sweep"] if _last_action == &"charge_sweep" else [_last_action]))
	_combo_index = 0
	_targets = {}
	_prepare_action(false)

func _prepare_action(combo: bool) -> void:
	_action = _pattern[_combo_index]
	_emitted = false
	state = &"prepare"
	var duration: float = preparation_duration
	match _action:
		&"claw": duration = staff_combo_preparation if combo else claw_preparation
		&"charge": duration = charge_preparation
		&"sweep": duration = charge_combo_preparation if combo else sweep_preparation
		&"spit":
			duration = stream_preparation
	play_clip(StringName(str(_action) + "_prepare"), duration)
	weapon.reset_motion()

func _start_strike() -> void:
	state = &"attack"
	var duration: float = staff_duration
	match _action:
		&"claw": duration = claw_duration
		&"spit": duration = spit_duration * 1.5
		&"charge":
			duration = charge_duration
			_charge_origin = position.x
		&"sweep": duration = sweep_duration
	play_clip(_action, duration)
	weapon.damage = 1 if _action == &"claw" else 2
	for area: EdenAttackSweep in [weapon, charge_area, low_sweep]: area.begin(self, _targets)

func _step_strike(delta: float) -> void:
	match _action:
		&"spit":
			if art.frame >= 2 and not _emitted:
				_emitted = true
				# Lock the aim at release rather than at the start of preparation.
				# The single stream then sweeps a fixed strip, without homing.
				var dx: float = hero.global_position.x - global_position.x
				var reach: float = clampf(dx * facing, stream_reach.x, stream_reach.y)
				_stream_destination = Vector2(clampf(global_position.x + facing * reach, get_parent().global_position.x + 60, get_parent().global_position.x + 1220), get_parent().global_position.y + 624)
				_stream_wait = final_stream_cooldown if phase == 3 else stream_cooldown
				_direct_attacks = 0
				stream_requested.emit(_stream_destination, maxf(0.01, clip_duration - clip_elapsed))
		&"charge":
			var previous: float = position.x
			var distance: float = minf(charge_speed * delta, maximum_charge_distance - absf(position.x - _charge_origin))
			position.x = clampf(position.x + facing * maxf(0, distance), horizontal_limits.x, horizontal_limits.y)
			charge_area.active = true
			charge_area.sweep()
			if is_equal_approx(previous, position.x): clip_elapsed = clip_duration
		&"sweep":
			low_sweep.active = art.frame in [0, 1]
			low_sweep.sweep()
		_:
			weapon.active = art.frame in [2, 3]
			weapon.sweep()
	if clip_elapsed >= clip_duration:
		weapon.cancel()
		charge_area.cancel()
		low_sweep.cancel()
		if _action != &"spit": _direct_attacks += 1
		_since_move += 1
		state = &"recover"
		play_clip(StringName(str(_action) + "_recover"), stream_recovery if _action == &"spit" else recovery_duration)

func _start_movement(dx: float) -> bool:
	var direction: int = 1 if dx >= 0 else -1
	var desired: float = hero.global_position.x - get_parent().global_position.x - direction * (preferred_distance.x + preferred_distance.y) * 0.5
	desired = clampf(desired, position.x - maximum_reposition, position.x + maximum_reposition)
	desired = clampf(desired, horizontal_limits.x, horizontal_limits.y)
	if absf(desired - position.x) < 24: return false
	_move_destination = desired
	_move_velocity = 0
	facing = direction
	$Facing.scale.x = float(facing)
	state = &"move"
	play_clip(&"move", 90.0 / movement_speed)
	return true

func _step_movement(delta: float) -> void:
	var distance: float = _move_destination - position.x
	var desired_speed: float = signf(distance) * minf(movement_speed, sqrt(2 * movement_speed / movement_blend * absf(distance)))
	_move_velocity = move_toward(_move_velocity, desired_speed, movement_speed / movement_blend * delta)
	var step: float = _move_velocity * delta
	if absf(step) >= absf(distance) or absf(distance) <= 1:
		position.x = _move_destination
		_move_velocity = 0
		_since_move = 0
		_choose_action(false)
	else: position.x = clampf(position.x + step, horizontal_limits.x, horizontal_limits.y)

func summons_defeated() -> void:
	summons_active = false

func receive_hit(origin: Vector2 = Vector2.INF, damage: int = 1) -> bool:
	if dead or suspended or not wound.active: return false
	if state != &"exhausted":
		GameAudio.play_effect(&"armor", self)
		guarded.emit(origin)
		return false
	_damage(damage, true)
	return true

func _damage(damage: int, reaction: bool) -> void:
	remaining_hits = maxi(0, remaining_hits - maxi(1, damage))
	GameAudio.enemy_damaged()
	if reaction: flash()
	if remaining_hits == 0 and not dead:
		dead = true
		wound.active = false
		weak_point.active = false
		_cancel_attack()
		summons_active = false
		summons_dismissed.emit()
		_poison_elapsed = -1
		poison_effect.stop()
		poison_effect.hide()
		state = &"petrify"
		play_clip(&"petrify", petrification_duration)
		died.emit()

func receive_poison(_origin: Vector2) -> bool:
	if dead or suspended or not wound.active: return false
	if state != &"exhausted":
		if _poison_hint_wait <= 0:
			_poison_hint_wait = poison_thought_interval
			poison_blocked.emit()
		return false
	if _poison_elapsed >= 0: return false
	_poison_elapsed = 0
	_poison_tick = 1
	_stun_remaining = 1.0
	_pulse_poison()
	return true

func _pulse_poison() -> void:
	poison_effect.show()
	poison_effect.stop()
	poison_effect.play(&"impact")

func _tick_poison(delta: float) -> void:
	if _poison_elapsed < 0: return
	_poison_elapsed += delta
	while _poison_tick <= 6 and _poison_elapsed + 0.00001 >= _poison_tick and not dead:
		_poison_tick += 1
		_damage(1, false)
		if not dead: _pulse_poison()
	if _poison_elapsed >= 6: _poison_elapsed = -1

func restore_tree() -> void:
	dead = true
	remaining_hits = 0
	wound.active = false
	weak_point.active = false
	state = &"tree"
	show()
	play_clip(&"tree_final", 1)

func stop() -> void:
	suspended = true
	wound.active = false
	weak_point.active = false
	_cancel_attack()
	summons_active = false
	summons_dismissed.emit()
	_poison_elapsed = -1
	poison_effect.stop()
	poison_effect.hide()
