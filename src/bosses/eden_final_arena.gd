class_name EdenFinalArena
extends Node2D

signal checkpoint_requested(id: StringName, progress: Dictionary)
signal ending_requested
signal combat_started
@export var recovery_bounds := Rect2(-64,-640,1408,1600)
@export_multiline var blocked_poison_thought: String = "Así no le hace nada. Tendré que esperar a que baje la guardia."
@onready var lord: DeliveryBoss = $DarkLord
@onready var hazards: Node2D = $Hazards
@onready var minions: Node2D = $Minions
@onready var apple: Sprite2D = $SacredApple
@onready var title: Label = $Interface/Title
@onready var prompt: Control = $Interface/ApplePrompt
@onready var audience: EdenAudience = $Audience
var hero: Elizabeth
var state: StringName = &"dormant"
var active: bool = false
var completed: bool = false
var progress: Dictionary = {}
var generation: int = 0
var elapsed: float = 0.0
var camera_shake := Vector2.ZERO
var _interact_released: bool = false
var _poison_hint_wait: float = 0.0

func _ready() -> void:
	audience.finished.connect(_audience_finished)
	lord.died.connect(_lord_defeated)
	lord.tree_ready.connect(_show_apple)
	lord.combat_started.connect(func():
		if is_instance_valid(hero): hero.controls_enabled = true)
	lord.guarded.connect(_guard_reaction)
	lord.poison_blocked.connect(_poison_thought)
	apple.hide()
	prompt.hide()
	title.text = ""

func begin(player: Elizabeth, saved_progress: Dictionary) -> void:
	hero = player
	progress = saved_progress.duplicate(true)
	active = true
	if progress.get("dark_lord_defeated",false):
		lord.restore_tree()
		_show_apple()
	elif progress.get("boss_intro_seen",false):
		_start_lord()
	else:
		state = &"audience"
		lord.hero = hero
		lord.state = &"audience"
		lord._face_player()
		lord.play_clip(&"idle",1.8)
		audience.begin(hero)
		checkpoint_requested.emit(&"eden_guardians_entry",progress)

func _audience_finished() -> void:
	if not active or hero.dead: return
	progress["boss_intro_seen"] = true
	checkpoint_requested.emit(&"eden_guardians_entry",progress)
	_start_lord()

func _start_lord() -> void:
	state = &"dark"
	hero.stop_for_presentation()
	combat_started.emit()
	elapsed = 0.0
	title.text = "Señor Oscuro"
	title.modulate.a = 1
	lord.begin(hero)
	$Music.play()

func _physics_process(delta: float) -> void:
	if not active or not is_instance_valid(hero): return
	if hero.dead:
		cancel()
		return
	if state == &"audience": return
	elapsed += delta
	_poison_hint_wait = maxf(0,_poison_hint_wait-delta)
	if not Input.is_action_pressed(&"interact"): _interact_released = true
	if elapsed > 2.0: title.modulate.a = move_toward(title.modulate.a,0,delta*2)
	if state == &"tree":
		var near: bool = hero.global_position.distance_to(apple.global_position+Vector2(0,56)) <= 96
		prompt.visible = near and not progress.get("apple_collected",false)
		if near and _interact_released and Input.is_action_just_pressed(&"interact") and _can_interact():
			_interact_released = false
			progress["apple_collected"] = true
			apple.hide()
			prompt.hide()
			checkpoint_requested.emit(&"eden_dark_lord_defeated",progress)
			_begin_ending()
	if not recovery_bounds.has_point(to_local(hero.global_position)):
		hero.respawn_at($Arrival.global_position,hero.current_hearts,hero.current_healing_charges)
		hero.controls_enabled = true

func _can_interact() -> bool:
	return hero.is_on_floor() and hero.controls_enabled and hero.action == &"" and hero.stun_remaining <= 0 and hero.healing_remaining <= 0

func _lord_defeated() -> void:
	if not active: return
	generation += 1
	progress["dark_lord_defeated"] = true
	checkpoint_requested.emit(&"eden_dark_lord_defeated",progress)
	state = &"transformation"
	$Music.stop()
	title.text = ""

func _show_apple() -> void:
	state = &"tree"
	completed = true
	apple.global_position = lord.global_position+Vector2(lord.facing*160,-140)
	apple.visible = not progress.get("apple_collected",false)
	if apple.visible:
		var release := create_tween()
		release.tween_property(apple,"position:y",598.0,0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if progress.get("apple_collected",false) and not progress.get("ending_seen",false): _begin_ending.call_deferred()

func _begin_ending() -> void:
	state = &"ending"
	hero.stop_for_presentation()
	ending_requested.emit()
	$Ending.open()

func _guard_reaction(_origin: Vector2) -> void:
	if active and is_instance_valid(hero): hero.recoil_from_guard(lord.global_position,lord.shield_recoil_duration)

func _poison_thought() -> void:
	if not active or _poison_hint_wait > 0: return
	_poison_hint_wait = 8.0
	$Interface/Thought.text = blocked_poison_thought
	$Interface/Thought.modulate.a = 1
	$Interface/Thought.show()
	var fade := create_tween()
	fade.tween_interval(4)
	fade.tween_property($Interface/Thought,"modulate:a",0.0,0.4)

func cancel() -> void:
	active = false
	generation += 1
	audience.cancel()
	lord.cancel_attacks()
	for container: Node in [hazards,minions]:
		for node: Node in container.get_children(): node.queue_free()
	$Music.stop()
	prompt.hide()
	camera_shake = Vector2.ZERO
	$Interface/Thought.hide()

# Legacy effect scenes remain loadable in the asset library; this encounter
# never authorizes the old rot attack or emits the old summoning events.
func hazards_allowed(_ticket: int) -> bool:
	return false

func settle_rot(_point: Vector2, _ticket: int, _targets: Dictionary = {}) -> void:
	pass
