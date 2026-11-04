@tool
class_name RabbitKing
extends Node2D

signal died
signal phase_changed(phase: int)
signal liberation_finished(npc: Node2D)
signal ceiling_exit
signal ground_impact
signal heavy_landing

@export_group("Resistencia")
@export_range(1, 1000, 1) var hits_to_defeat: int = 60
@export_range(0.05, 0.95, 0.05) var second_phase_fraction: float = 0.5
@export_group("Primera fase")
@export_range(0.05, 5, 0.05) var idle_time: float = 0.4
@export_range(0.05, 5, 0.05) var hand_preparation: float = 0.65
@export_range(0.05, 5, 0.05) var hand_strike: float = 0.30
@export_range(0.05, 10, 0.05) var recovery_time: float = 1.8
@export_range(0.05, 5, 0.05) var bite_preparation: float = 0.6
@export_range(0.05, 5, 0.05) var bite_time: float = 0.4
@export_group("Segunda fase")
@export_range(0.05, 5, 0.05) var exhaustion_time: float = 1.0
@export_range(0.05, 5, 0.05) var jump_preparation: float = 0.65
@export_range(0.05, 5, 0.05) var exit_time: float = 0.65
@export_range(0.05, 30, 0.05) var offscreen_time: float = 6.0
@export_range(0.05, 5, 0.05) var descent_time: float = 0.65
@export_range(0.05, 10, 0.05) var exhausted_recovery: float = 2.5
@export_range(720, 2400, 10) var exit_height: float = 1200.0
## Cero aleatoriza cada encuentro; otros valores permiten repetir una prueba.
@export var action_seed: int = 0
@export_group("Ondas y liberación")
@export var wave_scene: PackedScene
@export_range(1, 1500, 1) var wave_speed: float = 360.0
@export_range(1, 3000, 1) var wave_distance: float = 1280.0
@export var liberated_scene: PackedScene
@export var external_npc_interaction: bool = false
@export var staged_entry: bool = false
@export_range(0.05, 5, 0.05) var defeat_time: float = 1.0
@export_range(0.05, 5, 0.05) var soul_time: float = 1.0
@export_range(0.1, 5, 0.05) var liberation_appearance_time: float = 1.0
@export_group("Animaciones")
@export var animation_clips: Array[RabbitKingClip] = []
@export_range(2, 8, 1) var cached_clip_limit: int = 5
@export_range(48, 200, 1) var cached_frame_limit: int = 100
@export var preview_clip: StringName = &"idle":
	set(value):
		preview_clip = value
		if is_node_ready(): _activate_clip(value)
@export_group("Presentación")
@export var artwork_scale: float = 0.65:
	set(value):
		artwork_scale = maxf(0.05, value)
		if is_node_ready(): $Presentation.scale = Vector2.ONE * artwork_scale
@export var frame_origin: Vector2 = Vector2(768, 960):
	set(value):
		frame_origin = value
		if is_node_ready(): art.offset = -frame_origin
@export_range(-32, 32, 0.5) var ground_offset: float = 8.0:
	set(value):
		ground_offset = value
		if is_node_ready(): presentation.position.y = ground_offset - exit_height * vertical_fraction

@onready var art: AnimatedSprite2D = $Presentation/Facing/HitVisual/Art
@onready var presentation: Node2D = $Presentation
@onready var facing: Node2D = $Presentation/Facing
@onready var left_hand: RabbitKingPart = $Presentation/Facing/HitVisual/LeftHand
@onready var right_hand: RabbitKingPart = $Presentation/Facing/HitVisual/RightHand
@onready var head: RabbitKingPart = $Presentation/Facing/HitVisual/Head
@onready var mouth: Area2D = $Presentation/Facing/HitVisual/Mouth
@onready var poses: AnimationPlayer = $PoseTracks
@onready var hit_reaction: AnimationPlayer = $HitReaction
@onready var release_tracks: AnimationPlayer = $ReleaseTracks
@onready var impact: AnimatedSprite2D = $Impact
@onready var soul: AnimatedSprite2D = $Soul
@onready var waves: Node2D = $Waves
@onready var liberation_audio: AudioStreamPlayer = $LiberationAudio

var player: Elizabeth
var liberation_parent: Node
var remaining_hits: int = 60
var dead: bool = false
var phase: int = 1
var state: StringName = &"idle"
var hit_position: Vector2 = Vector2.INF
var released_king: Node2D
var _elapsed: float = 0.0
var _duration: float = 0.4
var _pattern: int = 0
var _phase_pending: bool = false
var _impacted: bool = false
var _hit_players: Dictionary = {}
var _cancelled: bool = false
var _attack_side: int = -1
var _random := RandomNumberGenerator.new()
var _next_phase_attack: int = -1
var _active_clip: StringName = &"idle"
var _pose_time: float = 0.0
var _frames_cache: Dictionary = {}
var _pending_frames: Dictionary = {}
var _recent_clips: Array[StringName] = []
var _wanted_clips: Array[StringName] = []
var _predicted_defeat: StringName = &"defeat_front"
var _defeat_clip: StringName = &"defeat_front"
var _defeat_entry: float = 0.0
var _defeat_frame: int = 0
var _defeat_texture: Texture2D
var vertical_fraction: float = 0.0:
	set(value):
		vertical_fraction = value
		if is_node_ready(): presentation.position.y = ground_offset - exit_height * value

func _ready() -> void:
	presentation.scale = Vector2.ONE * artwork_scale
	presentation.position.y = ground_offset - exit_height * vertical_fraction
	art.offset = -frame_origin
	facing.scale = Vector2.ONE
	_frames_cache[&"idle"] = art.sprite_frames
	_recent_clips.append(&"idle")
	if Engine.is_editor_hint():
		_activate_clip(preview_clip)
		return
	remaining_hits = hits_to_defeat
	if action_seed == 0: _random.randomize()
	else: _random.seed = action_seed
	if player == null:
		player = get_tree().current_scene.find_child("Elizabeth", true, false) as Elizabeth if get_tree().current_scene != null else null
	if player != null: player.died.connect(cancel_attacks)
	for effect: AnimatedSprite2D in [$Impact, $LeftDust, $RightDust, $LeftCracks, $RightCracks]:
		effect.animation_finished.connect(effect.hide)
	_enter(&"offscreen" if staged_entry else &"idle", idle_time)

func _process(_delta: float) -> void:
	if not Engine.is_editor_hint(): _poll_frames()

func _frames_path(clip: StringName) -> String:
	for item: RabbitKingClip in animation_clips:
		if item != null and item.clip_name == clip: return item.sprite_frames_path
	return ""

func _touch_clip(clip: StringName) -> void:
	_recent_clips.erase(clip)
	_recent_clips.append(clip)

func _cached_frames_count() -> int:
	var total: int = 0
	for clip: StringName in _frames_cache:
		var frames: SpriteFrames = _frames_cache[clip] as SpriteFrames
		total += frames.get_frame_count(clip)
	return total

func _trim_frames() -> void:
	while _frames_cache.size() > cached_clip_limit or _cached_frames_count() > cached_frame_limit:
		var removed: bool = false
		for clip: StringName in _recent_clips.duplicate():
			if clip == _active_clip or clip in _wanted_clips: continue
			_frames_cache.erase(clip)
			_recent_clips.erase(clip)
			removed = true
			break
		if not removed: break

func _poll_frames() -> void:
	for clip: StringName in _pending_frames.keys():
		var path: String = _pending_frames[clip]
		var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			var frames: SpriteFrames = ResourceLoader.load_threaded_get(path) as SpriteFrames
			_pending_frames.erase(clip)
			if frames != null:
				_frames_cache[clip] = frames
				_touch_clip(clip)
		elif status == ResourceLoader.THREAD_LOAD_FAILED:
			_pending_frames.erase(clip)
			push_error("No se pudo cargar la animación del rey: " + path)
	_trim_frames()

func _request_clip(clip: StringName) -> void:
	if _frames_cache.has(clip) or _pending_frames.has(clip): return
	var path: String = _frames_path(clip)
	if path.is_empty(): return
	if DisplayServer.get_name() == "headless":
		_frames_cache[clip] = load(path) as SpriteFrames
		_touch_clip(clip)
		return
	if ResourceLoader.load_threaded_request(path, "SpriteFrames", true) == OK:
		_pending_frames[clip] = path

func _activate_clip(clip: StringName) -> void:
	if clip == _active_clip and art.animation == clip: return
	var frames: SpriteFrames
	if _frames_cache.has(clip):
		frames = _frames_cache[clip] as SpriteFrames
	elif _pending_frames.has(clip):
		frames = ResourceLoader.load_threaded_get(_pending_frames[clip]) as SpriteFrames
		_pending_frames.erase(clip)
	else:
		var path: String = _frames_path(clip)
		if path.is_empty(): return
		frames = load(path) as SpriteFrames
	if frames == null or not frames.has_animation(clip):
		push_error("Falta la animación del rey: " + str(clip))
		return
	_frames_cache[clip] = frames
	_active_clip = clip
	_touch_clip(clip)
	art.stop()
	if dead and clip == _defeat_clip and _defeat_texture != null:
		frames = frames.duplicate() as SpriteFrames
		frames.set_frame(clip, _defeat_frame, _defeat_texture)
	art.sprite_frames = frames
	art.animation = clip
	art.flip_h = false
	_trim_frames()

func _exit_tree() -> void:
	# Recoger las solicitudes evita retener texturas al reiniciar con R.
	for path: String in _pending_frames.values(): ResourceLoader.load_threaded_get(path)
	_pending_frames.clear()
	_frames_cache.clear()

func _defeat_start() -> Dictionary:
	var best: Dictionary = {"clip": &"defeat_front", "time": 0.0, "frame": 0}
	var score: float = INF
	for clip: StringName in [&"defeat_front", &"defeat_left", &"defeat_right", &"defeat_tired"]:
		var pose: Animation = poses.get_animation(clip)
		if pose == null: continue
		var track: int = pose.find_track(NodePath("Presentation/Facing/HitVisual/Head:position"), Animation.TYPE_VALUE)
		if track < 0: continue
		for i: int in range(pose.track_get_key_count(track)):
			var time: float = pose.track_get_key_time(track, i)
			if time > pose.length * 0.60: break
			var point: Vector2 = pose.track_get_key_value(track, i)
			var distance: float = point.distance_squared_to(head.position)
			if distance < score:
				score = distance
				best = {"clip": clip, "time": time, "frame": i}
	return best

func _prefetch_visuals() -> void:
	var side: String = "left" if _attack_side < 0 else "right"
	var wanted: Array[StringName] = []
	match state:
		&"idle": wanted.assign([&"raise_left", &"defeat_front"])
		&"raise": wanted.assign([StringName("slam_" + side), StringName("recover_" + side)])
		&"slam": wanted.assign([StringName("recover_" + side), &"idle"])
		&"recover": wanted.assign([&"idle", &"bite_prepare_left", &"bite_prepare_right"])
		&"bite_prepare": wanted.assign([StringName("bite_" + side), StringName("bite_recover_" + side)])
		&"bite": wanted.assign([StringName("bite_recover_" + side)])
		&"bite_recover": wanted.assign([&"raise_right" if _pattern == 1 else &"raise_left"])
		&"exhaustion": wanted.assign([&"tired", &"jump_prepare", &"defeat_tired"])
		&"jump_prepare": wanted.assign([&"jump", &"fall"])
		&"jump", &"offscreen": wanted.assign([&"fall", &"double_slam", &"double_recover"])
		&"fall": wanted.assign([&"double_slam", &"double_recover", &"tired"])
		&"double_slam": wanted.assign([&"double_recover", &"tired", &"defeat_tired"])
		&"exhausted_recovery": wanted.assign([&"tired", &"jump_prepare", &"defeat_tired"])
	if phase == 2 and state in [&"recover", &"bite_recover", &"exhausted_recovery"]:
		wanted.clear()
		if state == &"recover": wanted.append(&"idle")
		elif state == &"exhausted_recovery": wanted.append(&"tired")
		match _next_phase_attack:
			0: wanted.append_array([&"bite_prepare_left", &"bite_prepare_right"])
			1: wanted.append_array([&"raise_left", &"raise_right"])
			2: wanted.append(&"jump_prepare")
	if phase == 1 and remaining_hits <= ceili(hits_to_defeat * (second_phase_fraction + 0.15)):
		if _phase_pending and state in [&"recover", &"bite_recover"]: wanted.assign([&"exhaustion"])
		elif &"exhaustion" not in wanted: wanted.append(&"exhaustion")
	if not dead:
		_predicted_defeat = _defeat_start().clip
		if _predicted_defeat not in wanted: wanted.append(_predicted_defeat)
	_wanted_clips = wanted
	for clip: StringName in wanted: _request_clip(clip)
	_trim_frames()

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or _cancelled or staged_entry: return
	if not dead and (not is_instance_valid(player) or player.dead): return
	_elapsed = minf(_duration, _elapsed + delta)
	_render_pose()
	if not dead: _attack_window()
	if _elapsed >= _duration: _advance()

func render_entry(clip: StringName, progress: float) -> bool:
	if not staged_entry: return false
	left_hand.vulnerable = false
	right_hand.vulnerable = false
	head.vulnerable = false
	presentation.visible = clip != &"offscreen"
	if not presentation.visible: return false
	_activate_clip(clip)
	var pose: Animation = poses.get_animation(clip)
	if pose == null: return false
	if poses.assigned_animation != clip:
		poses.play(clip)
		poses.pause()
	_pose_time = clampf(progress, 0, 1) * (pose.length - 0.000001)
	poses.seek(_pose_time, true)
	return clip == &"double_slam" and pose.has_marker(&"impact") and _pose_time >= pose.get_marker_time(&"impact")

func show_entry_impact() -> void:
	_ground_effects($LeftImpact.global_position, false)
	_ground_effects($RightImpact.global_position, true)

func finish_entry() -> void:
	staged_entry = false
	vertical_fraction = 0
	_enter(&"idle", idle_time)

func _enter(next: StringName, duration: float) -> void:
	state = next
	if next == &"fall": GameAudio.play_effect(&"king_fall", self)
	_elapsed = 0.0
	_duration = maxf(0.001, duration)
	_impacted = false
	if phase == 2 and not dead and next in [&"recover", &"bite_recover", &"exhausted_recovery"]:
		_next_phase_attack = _random.randi_range(0, 2)
	var hands: bool = next in [&"idle", &"recover", &"bite_recover", &"exhaustion", &"exhausted_recovery"]
	left_hand.vulnerable = hands and not dead
	right_hand.vulnerable = hands and not dead
	head.vulnerable = next == &"bite_recover" and not dead
	if next == &"defeat":
		release_tracks.play(&"defeat")
		release_tracks.pause()
	_render_pose()
	_prefetch_visuals()

func _clip() -> StringName:
	var side: String = "left" if _attack_side < 0 else "right"
	match state:
		&"raise", &"slam", &"bite_prepare", &"bite", &"bite_recover": return StringName(str(state) + "_" + side)
		&"recover":
			var settle: StringName = StringName("recover_" + side)
			return settle if _elapsed < minf(_duration, poses.get_animation(settle).length) else &"idle"
		&"exhausted_recovery": return &"double_recover" if _elapsed < minf(_duration, poses.get_animation(&"double_recover").length) else &"tired"
		&"defeat": return _defeat_clip
		&"offscreen", &"soul", &"released", &"cancelled": return _active_clip
	return state

func _render_pose() -> void:
	presentation.visible = state not in [&"offscreen", &"soul", &"released"]
	if not presentation.visible or state == &"cancelled": return
	var clip: StringName = _clip()
	var pose: Animation = poses.get_animation(clip)
	if pose == null: return
	var changed: bool = clip != _active_clip
	preview_clip = clip
	if poses.assigned_animation != clip:
		poses.play(clip)
		poses.pause()
	_pose_time = _elapsed / _duration * pose.length
	if state == &"idle": _pose_time = fmod(_elapsed, pose.length)
	elif state == &"recover":
		if clip == &"idle":
			var settle: float = poses.get_animation(StringName("recover_left" if _attack_side < 0 else "recover_right")).length
			_pose_time = fmod(maxf(0.0, _elapsed - settle), pose.length)
		else: _pose_time = _elapsed / minf(_duration, pose.length) * pose.length
	elif state == &"exhausted_recovery":
		if clip == &"tired": _pose_time = fmod(maxf(0.0, _elapsed - poses.get_animation(&"double_recover").length), pose.length)
		else: _pose_time = _elapsed / minf(_duration, pose.length) * pose.length
	elif state == &"defeat":
		_pose_time = minf(pose.length, _defeat_entry + _elapsed / _duration * pose.length)
		release_tracks.seek(_elapsed / _duration, true)
	poses.seek(clampf(_pose_time, 0.0, pose.length - 0.000001), true)
	if not dead and (changed or _defeat_start().clip != _predicted_defeat): _prefetch_visuals()

func _advance() -> void:
	match state:
		&"idle": _begin_pattern()
		&"raise": _enter(&"slam", hand_strike)
		&"slam": _enter(&"recover", recovery_time)
		&"bite_prepare": _enter(&"bite", bite_time)
		&"bite": _enter(&"bite_recover", recovery_time)
		&"recover", &"bite_recover":
			if _phase_pending:
				_phase_pending = false
				phase = 2
				phase_changed.emit(phase)
				_enter(&"exhaustion", exhaustion_time)
			elif phase == 2: _choose_second_phase_attack()
			else:
				_pattern = (_pattern + 1) % 4
				_begin_pattern()
		&"exhaustion": _begin_jump()
		&"exhausted_recovery": _choose_second_phase_attack()
		&"jump_prepare": _enter(&"jump", exit_time)
		&"jump":
			_enter(&"offscreen", offscreen_time)
			ceiling_exit.emit()
		&"offscreen": _enter(&"fall", descent_time)
		&"fall": _enter(&"double_slam", hand_strike)
		&"double_slam": _enter(&"exhausted_recovery", exhausted_recovery)
		&"defeat":
			_enter(&"soul", soul_time)
			soul.show()
			var units: float = 0.0
			for frame: int in soul.sprite_frames.get_frame_count(&"soul"):
				units += soul.sprite_frames.get_frame_duration(&"soul", frame)
			soul.speed_scale = units / soul.sprite_frames.get_animation_speed(&"soul") / soul_time
			soul.play(&"soul")
		&"soul": _release_king()

func _begin_pattern() -> void:
	_hit_players = {}
	if _pattern % 2 == 0:
		_attack_side = -1 if _pattern == 0 else 1
		_enter(&"raise", hand_preparation)
	else:
		_attack_side = -1 if player.global_position.x < global_position.x else 1
		_enter(&"bite_prepare", bite_preparation)

func _begin_jump() -> void:
	_hit_players = {}
	_enter(&"jump_prepare", jump_preparation)

func _choose_second_phase_attack() -> void:
	var choice: int = _next_phase_attack if _next_phase_attack >= 0 else _random.randi_range(0, 2)
	_next_phase_attack = -1
	_hit_players = {}
	# La posición se observa al empezar la preparación, no al precargar sus dibujos.
	_attack_side = -1 if player.global_position.x < global_position.x else 1
	match choice:
		0: _enter(&"bite_prepare", bite_preparation)
		1: _enter(&"raise", hand_preparation)
		2: _begin_jump()

func _attack_window() -> void:
	if state not in [&"slam", &"bite", &"double_slam"]: return
	var pose: Animation = poses.get_animation(_active_clip)
	if pose == null or not pose.has_marker(&"contact_start") or not pose.has_marker(&"contact_end"): return
	var contact_start: float = pose.get_marker_time(&"contact_start")
	var contact_end: float = pose.get_marker_time(&"contact_end")
	var active: bool = _pose_time >= contact_start and _pose_time < contact_end
	if state == &"bite":
		if active:
			if not _impacted:
				_impacted = true
				GameAudio.play_effect(&"king_bite", self)
			_strike_area(mouth)
		return
	if pose.has_marker(&"impact") and _pose_time >= pose.get_marker_time(&"impact") and not _impacted:
		_impacted = true
		ground_impact.emit()
		GameAudio.play_effect(&"king_landing" if state == &"double_slam" else &"ground_wave", self)
		if state == &"slam":
			var hand: RabbitKingPart = left_hand if _attack_side < 0 else right_hand
			var origin: Vector2 = Vector2(hand.global_position.x, global_position.y)
			_spawn_wave(origin, -1)
			_spawn_wave(origin, 1)
			_ground_effects(origin, _attack_side > 0)
		else:
			var left: Vector2 = $LeftImpact.global_position
			var right: Vector2 = $RightImpact.global_position
			_spawn_wave(left, -1)
			_spawn_wave(right, 1)
			_ground_effects(left, false)
			_ground_effects(right, true)
			heavy_landing.emit()
	if active:
		if state == &"double_slam":
			_strike_area(left_hand)
			_strike_area(right_hand)
		else: _strike_area(left_hand if _attack_side < 0 else right_hand)

func _strike_area(area: Area2D) -> void:
	if dead or _cancelled: return
	var shape: CollisionShape2D = area.get_node("Collision")
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape.shape
	query.transform = shape.global_transform
	query.collision_mask = 2
	for result: Dictionary in get_world_2d().direct_space_state.intersect_shape(query, 16):
		var target: Node2D = result.collider
		if target is Elizabeth and not _hit_players.has(target.get_instance_id()):
			if target.receive_hit(area.global_position): _hit_players[target.get_instance_id()] = true

func _spawn_wave(origin: Vector2, heading: int) -> void:
	if wave_scene == null or dead: return
	var wave: StatueShockwave = wave_scene.instantiate() as StatueShockwave
	waves.add_child(wave)
	wave.global_position = origin
	wave.speed = wave_speed
	wave.maximum_distance = wave_distance
	wave.launch(self, heading, _hit_players)

func _ground_effects(origin: Vector2, right: bool) -> void:
	var dust: AnimatedSprite2D = $RightDust if right else $LeftDust
	var cracks: AnimatedSprite2D = $RightCracks if right else $LeftCracks
	for effect: AnimatedSprite2D in [dust, cracks]:
		effect.global_position = origin
		effect.show()
		effect.stop()
		effect.play()

func receive_hit(_hit_origin: Vector2 = Vector2.INF, damage: int = 1) -> bool:
	if dead or _cancelled or staged_entry or not (left_hand.vulnerable or right_hand.vulnerable or head.vulnerable): return false
	var previous_hits: int = remaining_hits
	remaining_hits = maxi(0, remaining_hits - maxi(1, damage))
	GameAudio.enemy_damaged()
	hit_reaction.stop()
	hit_reaction.play(&"hit")
	hit_reaction.advance(0)
	impact.global_position = hit_position if hit_position.is_finite() else left_hand.global_position
	impact.show()
	impact.stop()
	impact.play(&"impact")
	if remaining_hits <= 0:
		var entry: Dictionary = _defeat_start()
		_defeat_clip = entry.clip
		_defeat_entry = entry.time
		_defeat_frame = entry.frame
		_defeat_texture = art.sprite_frames.get_frame_texture(art.animation, art.frame)
		dead = true
		_stop_risks()
		if liberation_audio.stream != null:
			liberation_audio.pitch_scale = liberation_audio.stream.get_length() / (defeat_time + soul_time + liberation_appearance_time)
			liberation_audio.play()
		_enter(&"defeat", defeat_time)
		died.emit()
	elif phase == 1 and remaining_hits <= int(hits_to_defeat * second_phase_fraction):
		_phase_pending = true
	var preload_threshold: int = ceili(hits_to_defeat * (second_phase_fraction + 0.15))
	if not dead and phase == 1 and ((previous_hits > preload_threshold and remaining_hits <= preload_threshold) or _phase_pending):
		_prefetch_visuals()
	return true

func _stop_risks() -> void:
	left_hand.vulnerable = false
	right_hand.vulnerable = false
	head.vulnerable = false
	for wave: Node in waves.get_children():
		wave.set("active", false)
		wave.queue_free()

func cancel_attacks() -> void:
	if dead: return
	_cancelled = true
	_stop_risks()
	state = &"cancelled"
	art.stop()
	poses.pause()
	_wanted_clips.clear()
	_trim_frames()

func _release_king() -> void:
	_enter(&"released", 99999)
	soul.hide()
	if liberated_scene == null or is_instance_valid(released_king): return
	released_king = liberated_scene.instantiate() as Node2D
	released_king.set("player", player)
	released_king.set("external_interaction", external_npc_interaction)
	released_king.set("appearance_duration", liberation_appearance_time)
	var parent: Node = liberation_parent if is_instance_valid(liberation_parent) else get_parent()
	parent.add_child(released_king)
	released_king.global_position = global_position
	released_king.connect("appeared", _on_liberated)

func _on_liberated() -> void:
	liberation_finished.emit(released_king)
	queue_free()
