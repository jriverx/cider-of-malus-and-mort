class_name EdenSerpent
extends EdenBossVisual

@export var preparation_duration: float = 0.70
@export var bite_duration: float = 0.25
@export var recovery_duration: float = 1.80
@export var initial_direction: int = 1
@onready var head: EdenBossPart = $Facing/Head
@onready var attack: EdenAttackSweep = $Facing/Bite
var state: StringName = &"idle"
var hero: Elizabeth
var dead: bool = false
var facing: int = 1

func _ready() -> void:
	super._ready()
	facing = initial_direction
	$Facing.scale.x = float(facing)
	attack.begin(self)

func begin_bite(player: Elizabeth) -> void:
	if dead: return
	hero = player
	var dx: float = hero.global_position.x - global_position.x
	if absf(dx) > 24: facing = 1 if dx > 0 else -1
	$Facing.scale.x = float(facing)
	state = &"prepare"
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
		&"prepare":
			if clip_elapsed >= preparation_duration:
				state = &"bite"
				play_clip(&"bite", bite_duration)
				attack.begin(self)
				GameAudio.play_effect(&"king_bite", self, -2.0)
		&"bite":
			attack.active = art.frame in [2, 3]
			attack.sweep()
			if clip_elapsed >= bite_duration:
				attack.cancel()
				state = &"recover"
				head.active = true
				play_clip(&"recover", recovery_duration)
		&"recover":
			if clip_elapsed >= recovery_duration:
				head.active = false
				state = &"idle"
				play_clip(&"idle", 1.8)
				action_finished.emit()
		&"withdraw", &"return":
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
	play_clip(&"withdraw", 0.45)

func come_back() -> void:
	show()
	state = &"return"
	play_clip(&"return", 0.45)

func defeat() -> void:
	dead = true
	show()
	head.active = false
	attack.cancel()
	state = &"defeat"
	play_clip(&"defeat", 0.9)

func occupied_rect() -> Rect2:
	return Rect2(global_position - Vector2(140, 200), Vector2(280, 200))
