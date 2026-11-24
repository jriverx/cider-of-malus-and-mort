class_name EdenFinalArena
extends Node2D

signal checkpoint_requested(id: StringName, progress: Dictionary)
signal ending_requested
signal combat_started
@export var hazard_scene: PackedScene
@export var specter_scene: PackedScene
@export var stream_scene: PackedScene
@export var maximum_puddles: int = 2
@export var minimum_clear_floor: float = 400.0
@export var stream_puddle_width: float = 360.0
@export var stream_puddle_duration: float = 4.0
@export var rot_damage: int = 2
@export var recovery_bounds := Rect2(-64, -640, 1408, 1600)
@export_multiline var blocked_poison_thought: String = "Así no le hace nada. Tendré que esperar a que baje la guardia."
@onready var lord: EdenDarkLord = $DarkLord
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
var _summons: Dictionary = {}
var _interact_released: bool = false
var camera_shake := Vector2.ZERO
var _shake_left: float = 0.0
var _impact_seen: bool = false

func _ready() -> void:
	audience.finished.connect(_audience_finished)
	lord.stream_requested.connect(_stream)
	lord.stream_cancelled.connect(_stop_streams)
	lord.summons_requested.connect(_summon)
	lord.summons_dismissed.connect(_clear_minions)
	lord.phase_changed.connect(func(value: int):
		if value == 2: _clear_hazards())
	lord.died.connect(_lord_defeated)
	lord.tree_ready.connect(_show_apple)
	apple.hide()
	prompt.hide()
	title.text = ""
	lord.hit_presented.connect(_hit_fragments)
	lord.guarded.connect(_guard_reaction)
	lord.poison_blocked.connect(_poison_thought)

func begin(player: Elizabeth, saved_progress: Dictionary) -> void:
	hero = player
	progress = saved_progress.duplicate(true)
	active = true
	if progress.get("dark_lord_defeated", false):
		lord.restore_tree()
		_show_apple()
	else:
		if progress.get("boss_intro_seen", false):
			_start_lord()
		else:
			state = &"audience"
			lord.show()
			lord.hero = hero
			hero.facing = 1 if lord.global_position.x > hero.global_position.x else -1
			lord.facing = -hero.facing
			lord.get_node("Facing").scale.x = float(lord.facing)
			lord.state = &"audience"
			lord.play_clip(&"idle", 1.8)
			audience.begin(hero)
		# Preserve the existing arena-entry checkpoint ID for saved games.
		checkpoint_requested.emit(&"eden_guardians_entry", progress)
	if state == &"dark": $Music.play()

func _audience_finished() -> void:
	if not active or hero.dead: return
	progress["boss_intro_seen"] = true
	checkpoint_requested.emit(&"eden_guardians_entry", progress)
	_start_lord()
	$Music.play()

func _physics_process(delta: float) -> void:
	if not active or hero == null: return
	if hero.dead:
		cancel()
		return
	if state == &"audience": return
	elapsed += delta
	_shake_left = maxf(0.0, _shake_left - delta)
	camera_shake = Vector2(sin(_shake_left * 127), cos(_shake_left * 111)) * 3 if _shake_left > 0 else Vector2.ZERO
	if lord.state == &"attack" and lord.weapon.active:
		if not _impact_seen:
			_shake_left = 0.15
			_impact_seen = true
	else: _impact_seen = false
	if not Input.is_action_pressed(&"interact"): _interact_released = true
	if elapsed > 2.0: title.modulate.a = move_toward(title.modulate.a, 0.0, delta * 2)
	if state == &"dark" and lord.summons_active: _check_summons()
	if state == &"tree":
		var near: bool = hero.global_position.distance_to(apple.global_position + Vector2(0, 56)) <= 96
		prompt.visible = near and not progress.get("apple_collected", false)
		if near and _interact_released and Input.is_action_just_pressed(&"interact") and _can_interact():
			_interact_released = false
			progress["apple_collected"] = true
			apple.hide()
			prompt.hide()
			checkpoint_requested.emit(&"eden_dark_lord_defeated", progress)
			_begin_ending()
	# The physical walls contain normal movement, including jumps at either end.
	# Recover only beyond them, never from a strip inside the playable floor.
	if not recovery_bounds.has_point(to_local(hero.global_position)):
		hero.respawn_at($Arrival.global_position, hero.current_hearts, hero.current_healing_charges)
		hero.controls_enabled = true

func _can_interact() -> bool:
	return hero.is_on_floor() and hero.controls_enabled and hero.action == &"" and hero.stun_remaining <= 0 and hero.healing_remaining <= 0

func _set_title(text: String) -> void:
	elapsed = 0
	title.text = text
	title.modulate.a = 1

func hazards_allowed(ticket: int) -> bool:
	return active and ticket == generation and state == &"dark" and not hero.dead

func _spawn_hazard(kind: int, point: Vector2, velocity: Vector2, ticket: int) -> EdenHazard:
	if not hazards_allowed(ticket): return null
	var node := hazard_scene.instantiate() as EdenHazard
	node.kind = kind
	node.damage = rot_damage if kind == 1 else 1
	# Configure ownership before _ready, then assign its global transform after parenting.
	node.source = self
	node.player = hero
	node.generation = ticket
	node.velocity = velocity
	hazards.add_child(node)
	node.global_position = point
	return node

func _stream(destination: Vector2, duration: float) -> void:
	if state != &"dark": return
	_create_stream.call_deferred(destination, duration, generation)

func _create_stream(destination: Vector2, duration: float, ticket: int) -> void:
	if not hazards_allowed(ticket) or lord.dead or lord._stun_remaining > 0 or lord.state != &"attack": return
	_stop_streams()
	var stream := stream_scene.instantiate() as EdenRotStream
	stream.source = self
	stream.caster = lord
	stream.generation = ticket
	stream.destination = destination
	stream.duration = duration
	stream.damage = rot_damage
	hazards.add_child(stream)

func _stop_streams() -> void:
	for node: Node in hazards.get_children():
		if node is EdenRotStream: node.cancel()

func settle_rot(point: Vector2, ticket: int, targets: Dictionary = {}) -> void:
	if not hazards_allowed(ticket): return
	var width: float = clampf(stream_puddle_width, 120.0, 800.0)
	point.x = clampf(point.x, global_position.x + 32 + width * 0.5, global_position.x + 1248 - width * 0.5)
	var intervals: Array[Vector2] = []
	for node: Node in hazards.get_children():
		if node is EdenHazard and node.puddle and not node.dead:
			intervals.append(Vector2(node.position.x - node.puddle_width * 0.5, node.position.x + node.puddle_width * 0.5))
	if intervals.size() >= maximum_puddles: return
	var local: Vector2 = to_local(point)
	intervals.append(Vector2(local.x - width * 0.5, local.x + width * 0.5))
	intervals.sort_custom(func(a: Vector2, b: Vector2): return a.x < b.x)
	var cursor: float = 32
	var largest: float = 0
	for segment: Vector2 in intervals:
		largest = maxf(largest, segment.x - cursor)
		cursor = maxf(cursor, segment.y)
	largest = maxf(largest, 1248 - cursor)
	if largest < minimum_clear_floor: return
	var puddle := _spawn_hazard(1, point, Vector2.ZERO, ticket)
	if puddle != null:
		puddle.damage = 1
		puddle.puddle_width = width
		puddle.puddle_duration = stream_puddle_duration
		puddle.hit_targets = targets
		puddle.become_puddle(point)

func _clear_hazards() -> void:
	generation += 1
	for node: Node in hazards.get_children(): node.cancel()

func _start_lord() -> void:
	state = &"dark"
	combat_started.emit()
	_set_title("Señor Oscuro")
	lord.begin(hero)

func _summon() -> void:
	if not active or lord.dead: return
	_clear_hazards()
	_clear_minions()
	for index: int in 2:
		_summons[index] = {"defeated": false, "node": null, "pending": true, "generation": generation}
		_create_minion.call_deferred(index, generation)

func _create_minion(index: int, ticket: int) -> void:
	if not active or ticket != generation or lord.dead or hero.dead or not lord.summons_active or not _summons.has(index): return
	var chosen: Vector2 = Vector2.ZERO
	var found: bool = false
	for marker: Node2D in $SummonPoints.get_children():
		if absf(marker.global_position.x - hero.global_position.x) < 192: continue
		var occupied: bool = false
		for node: Node in minions.get_children():
			if not node.get("dead") and absf(node.global_position.x - marker.global_position.x) < 140: occupied = true
		if occupied: continue
		chosen = marker.global_position
		found = true
		break
	if not found:
		_summons[index].pending = false
		return
	var enemy := specter_scene.instantiate() as EdenEnemy
	(enemy.get_node("HealingDrop") as HealingDrop).probability = 1.0
	enemy.initial_direction = 1 if hero.global_position.x > chosen.x else -1
	minions.add_child(enemy)
	enemy.global_position = chosen
	enemy.initialize_spawn()
	enemy.cleanup_y = global_position.y + 1000
	_summons[index].node = weakref(enemy)
	_summons[index].pending = false
	enemy.died.connect(func():
		if _summons.has(index) and _summons[index].generation == ticket: _summons[index].defeated = true)
	enemy.modulate.a = 0
	var tween := create_tween()
	tween.tween_property(enemy, "modulate:a", 1.0, 0.45)

func _check_summons() -> void:
	var defeated: int = 0
	for index: int in _summons:
		var record: Dictionary = _summons[index]
		if record.defeated:
			defeated += 1
			continue
		var enemy: Node2D = record.node.get_ref() if record.node != null else null
		if is_instance_valid(enemy):
			if not Rect2(global_position - Vector2(0, 200), Vector2(1280, 1000)).has_point(enemy.global_position):
				enemy.global_position = $SummonPoints.get_child(index).global_position
				enemy.initialize_spawn()
		elif not record.pending:
			record.pending = true
			_create_minion.call_deferred(index, generation)
	if defeated == 2: lord.summons_defeated()

func _lord_defeated() -> void:
	if not active: return
	_clear_hazards()
	_clear_minions()
	progress["dark_lord_defeated"] = true
	checkpoint_requested.emit(&"eden_dark_lord_defeated", progress)
	state = &"transformation"
	$Music.stop()
	_set_title("")

func _show_apple() -> void:
	state = &"tree"
	completed = true
	apple.global_position = lord.global_position + Vector2(lord.facing * 210, -140)
	apple.visible = not progress.get("apple_collected", false)
	if apple.visible:
		var release := create_tween()
		release.tween_property(apple, "position:y", 598.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if progress.get("apple_collected", false) and not progress.get("ending_seen", false): _begin_ending.call_deferred()

func _begin_ending() -> void:
	state = &"ending"
	hero.stop_for_presentation()
	ending_requested.emit()
	$Ending.open()

func _clear_minions() -> void:
	for enemy: Node in minions.get_children():
		enemy.set("_suspended", true)
		enemy.collision_layer = 0
		enemy.process_mode = Node.PROCESS_MODE_DISABLED
		enemy.hide()
		enemy.queue_free()
	_summons.clear()

func cancel() -> void:
	active = false
	audience.cancel()
	_clear_hazards()
	_clear_minions()
	lord.stop()
	$Music.stop()
	prompt.hide()
	camera_shake = Vector2.ZERO
	$Interface/Thought.hide()

func _guard_reaction(_origin: Vector2) -> void:
	if not is_instance_valid(hero) or not active: return
	hero.recoil_from_guard(lord.global_position, lord.shield_recoil_duration)
	var spark := Sprite2D.new()
	spark.texture = preload("res://assets/effects/eden_final/fragments.png")
	spark.modulate = Color(1.4, 1.4, 1.5)
	spark.scale = Vector2.ONE * 0.22
	add_child(spark)
	spark.global_position = hero.global_position + Vector2(hero.facing * 55, -65 if hero.crouched else -100)
	var fade := create_tween()
	fade.tween_property(spark, "modulate:a", 0.0, 0.20)
	fade.tween_callback(spark.queue_free)

func _poison_thought() -> void:
	if not active: return
	$Interface/Thought.text = blocked_poison_thought
	$Interface/Thought.modulate.a = 0
	$Interface/Thought.show()
	var fade := create_tween()
	fade.tween_property($Interface/Thought, "modulate:a", 1.0, 0.20)
	fade.tween_interval(4.6)
	fade.tween_property($Interface/Thought, "modulate:a", 0.0, 0.35)

func _hit_fragments() -> void:
	var effect := Sprite2D.new()
	effect.texture = preload("res://assets/effects/eden_final/fragments.png")
	effect.scale = Vector2.ONE * 0.38
	add_child(effect)
	effect.global_position = hero.global_position + Vector2(hero.facing * 60, -75)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(effect, "position:y", effect.position.y - 28, 0.3)
	tween.tween_property(effect, "modulate:a", 0.0, 0.3)
	tween.chain().tween_callback(effect.queue_free)
