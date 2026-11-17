class_name EdenDarkLord
extends EdenBossVisual

signal died
signal phase_changed(phase: int)
signal spit_requested(origin: Vector2, target: Vector2, count: int)
signal summons_requested
signal tree_ready
@export var hits_to_defeat: int = 180
@export var second_phase_threshold: int = 90
@export var seed_value: int = 19
@export var preparation_duration: float = 0.75
@export var spit_duration: float = 0.375
@export var staff_duration: float = 0.375
@export var claw_duration: float = 0.25
@export var recovery_duration: float = 1.35
@export var exhausted_recovery: float = 1.80
@export var petrification_duration: float = 3.0
@export var tree_growth_duration: float = 3.0
@onready var wound: EdenBossPart = $Facing/Wound
@onready var weapon: EdenAttackSweep = $Facing/Weapon
@onready var mouth: Marker2D = $Facing/Mouth
var remaining_hits: int = 180
var dead: bool = false
var suspended: bool = false
var phase: int = 1
var state: StringName = &"dormant"
var hero: Elizabeth
var facing: int = 1
var _action: StringName = &"spit"
var _emitted: bool = false
var _completed_attacks: int = 0
var _rng := RandomNumberGenerator.new()
var _poison_elapsed: float = -1.0
var _poison_tick: int = 1
var _stun_remaining: float = 0.0

func _ready() -> void:
	super._ready()
	remaining_hits = hits_to_defeat
	_rng.seed = seed_value
	wound.active = false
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
	if not dead:
		_tick_poison(delta)
		if not dead and _stun_remaining > 0:
			_stun_remaining = maxf(0, _stun_remaining - delta)
			return
	advance_clip(delta)
	match state:
		&"intro":
			if clip_elapsed >= clip_duration:
				wound.active = true
				_choose_action()
		&"prepare":
			if clip_elapsed >= clip_duration:
				state = &"attack"
				_emitted = false
				var duration: float = spit_duration if _action == &"spit" else (staff_duration if _action == &"staff" else claw_duration)
				play_clip(_action, duration)
				weapon.begin(self)
		&"attack":
			if _action == &"spit":
				if art.frame >= 2 and not _emitted:
					_emitted = true
					spit_requested.emit(mouth.global_position, hero.global_position - Vector2(0, 70), 2 if phase == 3 else 4)
			else:
				weapon.active = art.frame in [2, 3]
				weapon.sweep()
			if clip_elapsed >= clip_duration:
				weapon.cancel()
				state = &"recover"
				play_clip(StringName(str(_action) + "_recover"), 0.85 if phase == 3 else recovery_duration)
		&"recover":
			if clip_elapsed >= clip_duration:
				_completed_attacks += 1
				if phase == 1 and remaining_hits <= second_phase_threshold:
					phase = 2
					phase_changed.emit(phase)
					wound.active = false
					_poison_elapsed = -1.0
					_stun_remaining = 0.0
					state = &"summon"
					play_clip(&"summon", 1.0)
				elif phase == 3 and _completed_attacks % 2 == 0:
					state = &"rest"
					play_clip(&"exhausted", exhausted_recovery)
				else: _choose_action()
		&"summon":
			if clip_elapsed >= clip_duration:
				state = &"waiting"
				play_clip(&"exhausted", 1.5)
				summons_requested.emit()
		&"rest":
			if clip_elapsed >= clip_duration: _choose_action()
		&"petrify":
			if clip_elapsed >= clip_duration:
				state = &"growing"
				play_clip(&"tree_grow", tree_growth_duration)
		&"growing":
			if clip_elapsed >= clip_duration:
				state = &"tree"
				play_clip(&"tree_final", 1)
				tree_ready.emit()

func _choose_action() -> void:
	if dead or suspended or not is_instance_valid(hero) or hero.dead: return
	var dx: float = hero.global_position.x - global_position.x
	facing = 1 if dx >= 0 else -1
	$Facing.scale.x = float(facing)
	var choices: Array[StringName] = [&"spit", &"staff", &"claw"]
	# The short claw is used only within its drawn reach.
	if absf(dx) > 260: choices.erase(&"claw")
	_action = choices[_rng.randi_range(0, choices.size() - 1)]
	weapon.damage = 1 if _action == &"claw" else 2
	state = &"prepare"
	play_clip(StringName(str(_action) + "_prepare"), preparation_duration * (0.8 if phase == 3 else 1.0))
	weapon.reset_motion()

func summons_defeated() -> void:
	if dead or state != &"waiting": return
	phase = 3
	phase_changed.emit(phase)
	wound.active = true
	_completed_attacks = 0
	state = &"rest"
	play_clip(&"exhausted", 1.0)

func receive_hit(_origin: Vector2 = Vector2.INF, damage: int = 1) -> bool:
	if dead or suspended or not wound.active: return false
	_damage(damage, true)
	return true

func _damage(damage: int, reaction: bool) -> void:
	remaining_hits = maxi(0, remaining_hits - maxi(1, damage))
	GameAudio.enemy_damaged()
	if reaction: flash()
	if remaining_hits == 0 and not dead:
		dead = true
		wound.active = false
		weapon.cancel()
		_poison_elapsed = -1
		state = &"petrify"
		play_clip(&"petrify", petrification_duration)
		died.emit()

func receive_poison(_origin: Vector2) -> bool:
	if dead or suspended or not wound.active or _poison_elapsed >= 0: return false
	_poison_elapsed = 0
	_poison_tick = 1
	_stun_remaining = 1.0
	return true

func _tick_poison(delta: float) -> void:
	if _poison_elapsed < 0: return
	_poison_elapsed += delta
	while _poison_tick <= 6 and _poison_elapsed >= _poison_tick and not dead:
		_poison_tick += 1
		_damage(1, false)
	if _poison_elapsed >= 6: _poison_elapsed = -1

func restore_tree() -> void:
	dead = true
	remaining_hits = 0
	wound.active = false
	state = &"tree"
	show()
	play_clip(&"tree_final", 1)

func stop() -> void:
	suspended = true
	wound.active = false
	weapon.cancel()
	_poison_elapsed = -1
