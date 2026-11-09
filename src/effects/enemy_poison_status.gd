class_name EnemyPoisonStatus
extends Node2D

signal tick_applied(damage: int)
@export_range(1,20,1) var tick_damage: int = 1
@export_range(1,30,1) var duration: int = 6
@export_range(0,5,0.05) var paralysis_duration: float = 1.0
@onready var host: CharacterBody2D = get_parent() as CharacterBody2D
@onready var effect: AnimatedSprite2D = $Effect
var elapsed: float = 0
var paralysis_left: float = 0
var active: bool = false
var _next_tick: int = 1
var _origin := Vector2.ZERO

func _ready() -> void:
	process_physics_priority = -30
	effect.hide()
	effect.animation_finished.connect(effect.hide)

func apply(origin: Vector2) -> bool:
	if host.get("dead") == true or host.get("_suspended") == true or active: return false
	active = true
	elapsed = 0
	_next_tick = 1
	paralysis_left = paralysis_duration
	_origin = origin
	host.call("_enter",&"idle")
	var art := host.get("art") as AnimatedSprite2D
	var clip: StringName = host.call("poison_pose_animation") if host.has_method("poison_pose_animation") else &"hurt"
	if art != null and art.sprite_frames.has_animation(clip):
		art.play(clip)
		art.frame = art.sprite_frames.get_frame_count(clip)-1
		art.pause()
	_pulse()
	return true

func is_paralyzed() -> bool:
	return active and paralysis_left > 0

func _physics_process(delta: float) -> void:
	if not active: return
	var player := get_tree().get_first_node_in_group("player") as Elizabeth
	if host.get("dead") == true or (is_instance_valid(player) and player.dead):
		clear()
		return
	elapsed += delta
	if paralysis_left > 0:
		paralysis_left = maxf(0,paralysis_left-delta)
		if paralysis_left <= 0: host.call("_enter",&"idle")
	while active and _next_tick <= duration and elapsed+0.00001 >= _next_tick:
		_next_tick += 1
		if host.call("receive_hit",_origin,tick_damage,false):
			tick_applied.emit(tick_damage)
			_pulse()
		if host.get("dead") == true:
			clear()
			return
	if elapsed+0.00001 >= duration:
		active = false
		paralysis_left = 0

func _pulse() -> void:
	effect.show()
	effect.stop()
	effect.play(&"impact")

func clear() -> void:
	active = false
	paralysis_left = 0
	effect.stop()
	effect.hide()
