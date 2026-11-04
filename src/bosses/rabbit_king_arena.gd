class_name RabbitKingArena
extends Node2D

signal encounter_started
signal encounter_finished
signal entry_finished

@export var boss_scene: PackedScene
@export var insect_scene: PackedScene
@export_range(0, 16, 1) var maximum_insects: int = 4
@export_range(0, 8, 1) var insects_per_exit: int = 2
@export_range(0, 300, 1) var player_drop_clearance: float = 96.0
@export_range(0.05, 2, 0.05) var shake_duration: float = 0.35
@export_range(0, 30, 0.5) var shake_amount: float = 5.0
@export var enemy_cleanup_y: float = 5000.0
@export_group("Presentación")
@export_range(0.1, 3, 0.05) var door_shot_duration: float = 0.65
@export_range(0.1, 2, 0.05) var entry_walk_duration: float = 0.65
@export_range(16, 256, 1) var entry_walk_distance: float = 96.0
@export_multiline var entry_thought: String = "No hay nadie… ¿Dónde estará el rey?"
@export var boss_title: String = "Rey Conejo Maldito"
@export_range(0.1, 8, 0.1) var thought_duration: float = 2.2
@export_range(0.1, 3, 0.05) var entry_fall_duration: float = 0.8
@export_range(0.1, 4, 0.1) var title_duration: float = 1.6
@export_range(0.1, 2, 0.05) var retry_fall_duration: float = 0.6
@export var entry_camera_offset: float = -160.0
@export_range(0.05, 2, 0.05) var camera_return_duration: float = 0.45

@onready var camera: Camera2D = $Camera2D
@onready var insects: Node2D = $Insects
@onready var released: Node2D = $Released
var player: Elizabeth
var boss: RabbitKing
var started: bool = false
var active: bool = false
var completed: bool = false
var presenting: bool = false
var _full_entry: bool = true
var _entry_elapsed: float = 0
var _entry_impacted: bool = false
var _entry_fall_sounded: bool = false
var _entry_camera_start: float = 0
var _camera_return_from: float = 0
var _camera_return_left: float = 0
var _drop_index: int = 0
var _shake_left: float = 0.0
var _shake_elapsed: float = 0.0
var _player_camera: Camera2D
var _entry_gate: BurrowGate
var _camera_original_left: int = 0

func start(hero: Elizabeth, with_entry: bool = false, full_entry: bool = true, entrance: BurrowGate = null) -> bool:
	if started or boss_scene == null or hero == null or hero.dead:
		return false
	started = true
	presenting = with_entry
	_full_entry = full_entry
	active = not with_entry
	player = hero
	_entry_gate = entrance
	_camera_original_left = camera.limit_left
	_player_camera = player.get_node_or_null("Camera2D") as Camera2D
	if _player_camera != null:
		_player_camera.enabled = false
	camera.global_position.x = player.global_position.x
	if with_entry and full_entry and is_instance_valid(entrance):
		camera.limit_left = mini(camera.limit_left, int(entrance.global_position.x - 160))
		camera.global_position.x = entrance.global_position.x + 480
	camera.enabled = true
	camera.make_current()
	camera.reset_smoothing()
	boss = boss_scene.instantiate() as RabbitKing
	boss.player = player
	boss.liberation_parent = released
	boss.position = $KingSpawn.position
	boss.staged_entry = with_entry
	add_child(boss)
	boss.ceiling_exit.connect(_on_ceiling_exit)
	boss.heavy_landing.connect(_on_heavy_landing)
	boss.died.connect(_on_boss_defeated)
	boss.liberation_finished.connect(_on_liberation_finished)
	player.died.connect(_on_player_defeated)
	if with_entry:
		boss.render_entry(&"offscreen", 0)
		_entry_elapsed = 0
		_entry_impacted = false
		_entry_fall_sounded = false
		_entry_camera_start = camera.global_position.x
		$Entry/Thought/Text.text = entry_thought
		$Entry/Title.text = boss_title
	else:
		encounter_started.emit()
	return true

func _physics_process(delta: float) -> void:
	if not presenting: return
	_entry_elapsed += delta
	var lead_time: float = 0.0
	if _full_entry and is_instance_valid(_entry_gate):
		var close_time: float = maxf(door_shot_duration, _entry_gate.closing_duration + 0.1)
		lead_time = close_time + entry_walk_duration
		if _entry_elapsed < lead_time:
			$Entry/Thought.hide()
			$Entry/Title.hide()
			boss.render_entry(&"offscreen", 0)
			player.set_presentation_walk(entry_walk_distance / entry_walk_duration if _entry_elapsed >= close_time else 0.0)
			return
	player.set_presentation_walk(0.0)
	var story_elapsed: float = _entry_elapsed - lead_time
	var wait_time: float = thought_duration if _full_entry else 0.0
	var fall_time: float = entry_fall_duration if _full_entry else retry_fall_duration
	var impact_time: float = boss.hand_strike
	var settle_time: float = title_duration if _full_entry else 0.2
	var after_impact: float = story_elapsed - wait_time - fall_time - impact_time
	$Entry/Thought.visible = _full_entry and story_elapsed < wait_time
	$Entry/Thought.modulate.a = minf(1, minf(story_elapsed, wait_time - story_elapsed) * 5.0)
	$Entry/Title.visible = _full_entry and after_impact >= 0
	$Entry/Title.modulate.a = clampf(minf(after_impact, settle_time - after_impact) * 4, 0, 1)
	var target_x: float = boss.global_position.x + entry_camera_offset
	camera.global_position.x = lerpf(_entry_camera_start, target_x, smoothstep(0, 0.3, story_elapsed))
	if story_elapsed < wait_time:
		boss.render_entry(&"offscreen", 0)
	elif story_elapsed < wait_time + fall_time:
		if not _entry_fall_sounded:
			_entry_fall_sounded = true
			GameAudio.play_effect(&"king_fall")
		boss.render_entry(&"fall", (story_elapsed - wait_time) / fall_time)
	elif after_impact < 0:
		if boss.render_entry(&"double_slam", (story_elapsed - wait_time - fall_time) / impact_time) and not _entry_impacted:
			_entry_impacted = true
			boss.show_entry_impact()
			GameAudio.play_effect(&"king_landing")
			_shake_left = shake_duration
			_shake_elapsed = 0
	elif after_impact < settle_time:
		boss.render_entry(&"double_recover" if after_impact < 0.45 else &"idle", minf(1, after_impact / 0.45))
	else:
		presenting = false
		$Entry/Thought.hide()
		$Entry/Title.hide()
		entry_finished.emit()

func begin_combat() -> void:
	if active or not is_instance_valid(boss) or boss.dead: return
	active = true
	player.set_presentation_walk(0.0)
	camera.limit_left = _camera_original_left
	_camera_return_from = camera.global_position.x
	_camera_return_left = camera_return_duration
	boss.finish_entry()
	encounter_started.emit()

func _process(delta: float) -> void:
	if not active and not presenting:
		return
	if active and is_instance_valid(player):
		_camera_return_left = maxf(0, _camera_return_left - delta)
		var progress: float = 1.0 - _camera_return_left / camera_return_duration
		camera.global_position.x = lerpf(_camera_return_from, player.global_position.x, smoothstep(0, 1, progress)) if _camera_return_left > 0 else player.global_position.x
	_shake_left = maxf(0.0, _shake_left - delta)
	if _shake_left > 0:
		_shake_elapsed += delta
		var strength: float = shake_amount * _shake_left / shake_duration
		camera.offset = Vector2(sin(_shake_elapsed * 97), cos(_shake_elapsed * 73)) * strength
	else:
		camera.offset = Vector2.ZERO

func _on_ceiling_exit() -> void:
	if active and not player.dead and is_instance_valid(boss) and not boss.dead:
		_drop_insects()

func _on_heavy_landing() -> void:
	if not active or player.dead or not is_instance_valid(boss) or boss.dead:
		return
	_shake_left = shake_duration
	_shake_elapsed = 0.0
	for insect: PillbugEnemy in insects.get_children():
		insect.begin_arena_fall()

func _drop_insects() -> void:
	if insect_scene == null:
		return
	var points: Array[Node] = $CeilingPoints.get_children()
	if points.is_empty():
		return
	var available: int = maxi(0, maximum_insects - insects.get_child_count())
	for _i: int in mini(insects_per_exit, available):
		for _attempt: int in points.size():
			var point: Marker2D = points[_drop_index % points.size()] as Marker2D
			_drop_index += 1
			if absf(point.global_position.x - player.global_position.x) < player_drop_clearance:
				continue
			var occupied: bool = false
			for other: Node2D in insects.get_children():
				if other.global_position.distance_to(point.global_position) < 80.0:
					occupied = true
			if occupied:
				continue
			var insect := insect_scene.instantiate() as PillbugEnemy
			insect.cleanup_y = enemy_cleanup_y
			insect.position = point.position
			insects.add_child(insect)
			insect.global_position = point.global_position
			insect.begin_ceiling_drop()
			break

func _clear_insects() -> void:
	for insect: PillbugEnemy in insects.get_children():
		insect.arena_exiting = true
		insect.collision_layer = 0
		insect.get_node("Contact").active = false
		insect.set_physics_process(false)
		insect.queue_free()
	_shake_left = 0.0
	camera.offset = Vector2.ZERO

func _on_boss_defeated() -> void:
	_clear_insects()

func _on_player_defeated() -> void:
	if is_instance_valid(player): player.set_presentation_walk(0.0)
	camera.limit_left = _camera_original_left
	presenting = false
	$Entry/Thought.hide()
	$Entry/Title.hide()
	_clear_insects()
	if is_instance_valid(boss):
		boss.cancel_attacks()

func _on_liberation_finished(_npc: Node2D) -> void:
	active = false
	completed = true
	camera.enabled = false
	if is_instance_valid(_player_camera):
		_player_camera.enabled = true
		_player_camera.make_current()
		_player_camera.reset_smoothing()
	encounter_finished.emit()
