class_name EdenSerpent
extends EdenBossVisual

@export var preparation_duration: float = 0.65
@export var bite_duration: float = 0.30
@export var recovery_duration: float = 2.0
@export var initial_direction: int = 1
@export var movement_speed: float = 75.0
@export var lunge_distance: float = 140.0
@export var transition_duration: float = 0.30
@export var branch_duration: float = 0.65
@onready var head: EdenBossPart = $Facing/Head
@onready var attack: EdenAttackSweep = $Facing/Bite
var state: StringName = &"idle"
var hero: Elizabeth
var dead: bool = false
var facing: int = 1
var _destination: float = 0.0
var _lunge_start: float = 0.0
var _lunge_end: float = 0.0
var _recovery: float = 2.0
var _floor_y: float = 624.0
var _attack_targets: Dictionary = {}

func _ready() -> void:
	super._ready()
	facing = initial_direction
	$Facing.scale.x = float(facing)
	attack.begin(self)
	_floor_y = position.y

func reposition_to(destination: float, player: Elizabeth) -> void:
	hero = player
	_destination = destination
	head.active = false
	if absf(destination - position.x) < 24:
		state = &"ready"
		return
	facing = 1 if destination > position.x else -1
	$Facing.scale.x = float(facing)
	state = &"uncoil"
	play_clip(&"uncoil", transition_duration)

func begin_bite(player: Elizabeth, recovery: float = 2.0, targets: Dictionary = {}) -> void:
	if dead: return
	hero = player
	var dx: float = hero.global_position.x - global_position.x
	if absf(dx) > 24: facing = 1 if dx > 0 else -1
	$Facing.scale.x = float(facing)
	state = &"prepare"
	_recovery = recovery
	_attack_targets = targets
	_lunge_start = position.x
	_lunge_end = get_parent().limited_position(self, position.x + facing * lunge_distance)
	head.active = false
	attack.cancel()
	play_clip(&"prepare", preparation_duration)
	attack.reset_motion()

func _physics_process(delta: float) -> void:
	if get_parent().get("suspended") == true:
		head.active = false
		attack.cancel()
		return
	if is_instance_valid(hero) and hero.dead:
		head.active = false
		attack.cancel()
		return
	if get_parent().get("stun_remaining") > 0: return
	advance_clip(delta)
	match state:
		&"uncoil":
			if clip_elapsed >= clip_duration:
				state = &"move"
				play_clip(&"crawl", 90.0 / movement_speed)
		&"move":
			position.x = move_toward(position.x, _destination, movement_speed * delta)
			if is_equal_approx(position.x, _destination):
				state = &"coil"
				play_clip(&"coil", transition_duration)
		&"coil":
			if clip_elapsed >= clip_duration: state = &"ready"
		&"prepare":
			if clip_elapsed >= preparation_duration:
				state = &"bite"
				play_clip(&"bite", bite_duration)
				attack.begin(self, _attack_targets)
				GameAudio.play_effect(&"king_bite", self, -2.0)
		&"bite":
			position.x = lerpf(_lunge_start, _lunge_end, smoothstep(0.0, 1.0, clampf(clip_elapsed / bite_duration, 0, 1)))
			attack.active = art.frame in [2, 3]
			attack.sweep()
			if clip_elapsed >= bite_duration:
				attack.cancel()
				state = &"recover"
				head.active = true
				play_clip(&"recover", _recovery)
		&"recover":
			if clip_elapsed >= _recovery:
				head.active = false
				state = &"idle"
				play_clip(&"idle", 1.8)
				action_finished.emit()
		&"withdraw", &"return":
			var progress: float = smoothstep(0.0, 1.0, clampf(clip_elapsed / clip_duration, 0, 1))
			position.y = lerpf(_floor_y, -220.0, progress) if state == &"withdraw" else lerpf(-220.0, _floor_y, progress)
			if clip_elapsed >= clip_duration:
				if state == &"withdraw":
					state = &"hidden"
					hide()
				else:
					state = &"idle"
					play_clip(&"idle", 1.8)
				action_finished.emit()

func withdraw() -> void:
	head.active = false
	attack.cancel()
	state = &"withdraw"
	play_clip(&"withdraw", branch_duration)

func come_back() -> void:
	show()
	state = &"return"
	position.y = -220.0
	play_clip(&"return", branch_duration)

func defeat() -> void:
	dead = true
	position.y = _floor_y
	show()
	head.active = false
	attack.cancel()
	state = &"defeat"
	play_clip(&"defeat", 0.9)

func occupied_rect() -> Rect2:
	return Rect2(global_position - Vector2(140, 200), Vector2(280, 200))
