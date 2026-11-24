@tool
class_name GreatBlemio
extends Node2D

signal died
signal phase_changed(phase: int)
signal summon_requested
signal rock_requested(origin: Vector2, aim: Vector2)
signal cancel_projectiles_requested
signal ground_impact(point: Vector2)
signal defeat_finished

@export_group("Combate")
@export_range(3, 1000, 1) var hits_to_defeat: int = 60
@export var phase_two_hits: int = 40
@export var phase_three_hits: int = 20
@export var random_seed: int = 0
@export var slam_preparation: float = 0.9
@export var slam_duration: float = 0.25
@export var slam_recovery: float = 1.5
@export var throw_preparation: float = 0.7
@export var throw_duration: float = 0.25
@export var throw_recovery: float = 1.4
@export var sweep_preparation: float = 0.85
@export var sweep_duration: float = 0.6
@export var sweep_recovery: float = 1.6
@export var roar_preparation: float = 0.85
@export var roar_duration: float = 0.65
## Maximum cover time after summoning; surviving minions remain in combat.
@export_range(0.5, 20, 0.1) var summon_cover_duration: float = 6.0
@export var decision_pause: float = 0.35
@export var minimum_attacks_between_roars: int = 2
@export_range(1, 8, 1) var distant_rock_weight: int = 3
@export var slam_damage: int = 2
@export var sweep_damage: int = 1
@export_group("Presentación")
@export var intro_duration: float = 2.5
@export var defeat_duration: float = 2.0
@export var emergence_depth: float = 128.0
@export var emergence_shadow := Color(0.12, 0.14, 0.12, 0)
@export var maximum_lean: float = 80.0
@export var slam_first_active_frame: int = 2
@export var slam_last_active_frame: int = 3
@export var throw_release_frame: int = 2
@export var sweep_first_active_frame: int = 1
@export var sweep_last_active_frame: int = 6
@export var sweep_height: float = 124.0
@export var sweep_size := Vector2(88, 40)
@export var impact_size := Vector2(110, 90)
@export var horizontal_limits := Vector2(-512, 512)
@export_group("Audio")
@export var preparation_sound: AudioStream
@export var movement_sound: AudioStream
@export_range(-40, 12, 0.5) var preparation_gain_db: float = 2.5
@export_range(-40, 12, 0.5) var movement_gain_db: float = -1.5

@onready var presentation: Node2D = $Presentation
@onready var visual: Node2D = $Presentation/Visual
@onready var facing: Node2D = $Presentation/Visual/Facing
@onready var art: AnimatedSprite2D = $Presentation/Visual/Facing/Art
@onready var core: GreatBlemioCore = $Presentation/Visual/Core
@onready var impact_point: Marker2D = $Presentation/Visual/Facing/ImpactPoint
@onready var throw_point: Marker2D = $Presentation/Visual/Facing/ThrowPoint
@onready var sweep_point: Marker2D = $Presentation/Visual/Facing/SweepPoint
@onready var timeline: AnimationPlayer = $Timeline
@onready var reaction: AnimationPlayer = $HitReaction
@onready var dust: AnimatedSprite2D = $Dust
@onready var fragments: AnimatedSprite2D = $Fragments
@onready var attack_audio: AudioStreamPlayer2D = $AttackAudio
@onready var impact_audio: AudioStreamPlayer2D = $ImpactAudio

var player: Elizabeth
var remaining_hits: int = 60
var dead: bool = false
var phase: int = 1
var state: StringName = &"staged"
var pose_amount: float = 0
var active: bool = false
var _elapsed: float = 0
var _duration: float = 0
var _clock: float = 0
var _rng := RandomNumberGenerator.new()
var _from_lean: float = 0
var _to_lean: float = 0
var _chosen_lean: float = 0
var _side: int = -1
var _attack_x: float = 0
var _attack: StringName = &""
var _event_issued: bool = false
var minions_present: bool = false
var _first_roar: bool = false
var _normals_since_roar: int = 2
var _last_attack: StringName
var _repeats: int = 0
var _hit_players: Dictionary = {}
var _cancelled: bool = false

func _ready() -> void:
	if Engine.is_editor_hint(): return
	remaining_hits = hits_to_defeat
	if random_seed == 0: _rng.randomize()
	else: _rng.seed = random_seed
	core.collision_layer = 0
	_apply_pose()

func begin(hero: Elizabeth) -> void:
	player = hero
	active = true
	_enter(&"intro", intro_duration)
	dust.position = Vector2.ZERO
	dust.show()
	dust.play(&"dust")

func vulnerable() -> bool:
	return active and not dead and not _cancelled and state not in [&"staged", &"intro", &"roar_prepare", &"roar", &"waiting"]

func can_attack() -> bool:
	return active and not dead and not _cancelled and is_instance_valid(player) and not player.dead and state not in [&"intro", &"roar_prepare", &"roar", &"waiting"]

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or _cancelled: return
	_clock += delta
	if dead:
		if state != &"defeat": return
		_elapsed += delta
		_seek()
		_apply_pose()
		if _elapsed >= _duration:
			state = &"finished"
			defeat_finished.emit()
		return
	if not active: return
	if not is_instance_valid(player) or player.dead:
		cancel_attacks()
		return
	if state == &"waiting":
		_elapsed += delta
		_seek()
		_apply_pose()
		if _elapsed >= _duration: _finish_summon_cover()
		return
	var previous: float = _elapsed
	var old_center: Vector2 = _damage_center()
	_elapsed += delta
	_seek()
	_apply_pose()
	if state == &"slam":
		var first: float = _frame_start(&"slam", slam_first_active_frame)
		var last: float = _frame_start(&"slam", slam_last_active_frame+1)
		_attack_damage(previous, old_center, impact_size, slam_damage, first, last)
		if not _event_issued and _elapsed >= _duration * first:
			_event_issued = true
			_impact()
	elif state == &"throw" and not _event_issued and _elapsed >= _duration * _frame_start(&"throw", throw_release_frame):
		_event_issued = true
		_play_attack_sound(movement_sound, maxf(0.05, _duration - _elapsed))
		rock_requested.emit(throw_point.global_position, player.body.global_position)
	elif state == &"sweep":
		if not _event_issued and _elapsed >= _duration * _frame_start(&"sweep", sweep_first_active_frame):
			_event_issued = true
			_play_attack_sound(movement_sound, maxf(0.05, _duration - _elapsed))
		_attack_damage(previous, old_center, sweep_size, sweep_damage, _frame_start(&"sweep", sweep_first_active_frame), _frame_start(&"sweep", sweep_last_active_frame+1))
	if dead or _cancelled: return
	if _elapsed >= _duration: _next_state()

func _damage_center() -> Vector2:
	if state == &"sweep":
		return Vector2(sweep_point.global_position.x, global_position.y-sweep_height)
	return impact_point.global_position

func _frame_start(clip: StringName, index: int) -> float:
	var frames: SpriteFrames = art.sprite_frames
	var count: int = frames.get_frame_count(clip)
	var before: float = 0
	var total: float = 0
	for i: int in count:
		var exposure: float = frames.get_frame_duration(clip,i)
		total += exposure
		if i < index: before += exposure
	return before/maxf(total,0.001)

func _clip() -> StringName:
	if state == &"recover": return StringName(String(_attack)+"_recover")
	if state in [&"staged",&"intro",&"finished",&"idle"]: return &"defeat" if dead else &"idle"
	if state == &"waiting": return &"cover"
	return state

func _seek() -> void:
	var clip: StringName = _clip()
	if not timeline.has_animation(clip): clip = &"idle"
	art.animation = clip
	art.pause()
	timeline.play(clip)
	timeline.pause()
	var fraction: float = clampf(_elapsed/maxf(_duration, 0.001), 0, 1)
	if clip == &"idle":
		var length: float = 0
		for i: int in art.sprite_frames.get_frame_count(clip):
			length += art.sprite_frames.get_frame_duration(clip,i)/art.sprite_frames.get_animation_speed(clip)
		fraction = fposmod(_clock/maxf(length,0.001),1)
	timeline.seek(fraction, true)

func _enter(next: StringName, duration: float) -> void:
	_from_lean = presentation.position.x
	_to_lean = _chosen_lean if next in [&"slam_prepare",&"slam"] else 0.0
	if next == &"defeat": _to_lean = _from_lean
	state = next
	_elapsed = 0
	_duration = maxf(duration, 0.001)
	_event_issued = false
	pose_amount = 0
	if next in [&"slam",&"sweep"]: _hit_players = {}
	_seek()
	_apply_pose()
	if next in [&"slam_prepare", &"throw_prepare", &"sweep_prepare"]:
		_play_attack_sound(preparation_sound, _duration)
	elif next == &"slam": _play_attack_sound(movement_sound, _duration)
	if next == &"roar": _play_attack_sound(preparation_sound, _duration)
	core.collision_layer = 8 if vulnerable() else 0

func _play_attack_sound(stream: AudioStream, duration: float) -> void:
	if stream == null: return
	attack_audio.stream = stream
	attack_audio.volume_db = preparation_gain_db if stream == preparation_sound else movement_gain_db
	attack_audio.pitch_scale = stream.get_length() / maxf(0.05, duration)
	attack_audio.play()

func _apply_pose() -> void:
	var amount: float = clampf(pose_amount, 0, 1)
	var sink: float = 0
	if state in [&"staged", &"intro"]: sink = emergence_depth * (1-smoothstep(0, 0.7, clampf(_elapsed/maxf(_duration,0.001),0,1))) if state == &"intro" else emergence_depth
	presentation.position = Vector2(lerpf(_from_lean,_to_lean,amount),sink+(0 if dead else sin(_clock*1.5)*1.5))
	sweep_point.position.y = -sweep_height-presentation.position.y
	presentation.modulate = emergence_shadow.lerp(Color.WHITE, smoothstep(0, 0.75, clampf(_elapsed/maxf(_duration,0.001),0,1))) if state == &"intro" else Color.WHITE

func _prepare(action: StringName) -> void:
	_attack = action
	_side = -1 if player.global_position.x < global_position.x else 1
	facing.scale.x = 1 if _side < 0 else -1
	_attack_x = clampf(to_local(player.global_position).x, horizontal_limits.x, horizontal_limits.y)
	_chosen_lean = 0
	if action == &"slam":
		var origin: float = _slam_anchor(_side).x
		_chosen_lean = clampf(_attack_x-origin,-maximum_lean,maximum_lean)
		_attack_x = origin+_chosen_lean
	if action == &"roar":
		_first_roar = false
		cancel_projectiles_requested.emit()
		_enter(&"roar_prepare", roar_preparation)
	elif action == &"slam": _enter(&"slam_prepare", slam_preparation)
	elif action == &"throw": _enter(&"throw_prepare", throw_preparation)
	else: _enter(&"sweep_prepare", sweep_preparation)

func _next_state() -> void:
	match state:
		&"intro": _enter(&"idle", decision_pause)
		&"idle": _choose_attack()
		&"slam_prepare": _enter(&"slam", slam_duration)
		&"throw_prepare": _enter(&"throw", throw_duration)
		&"sweep_prepare": _enter(&"sweep", sweep_duration)
		&"slam": _enter(&"recover", slam_recovery)
		&"throw": _enter(&"recover", throw_recovery)
		&"sweep": _enter(&"recover", sweep_recovery)
		&"roar_prepare": _enter(&"roar", roar_duration)
		&"roar":
			attack_audio.stop()
			_enter(&"waiting", summon_cover_duration)
			summon_requested.emit()
		&"recover":
			if _attack != &"roar": _normals_since_roar += 1
			_update_phase()
			_enter(&"idle", decision_pause)

func _update_phase() -> void:
	var wanted: int = 3 if remaining_hits <= phase_three_hits else (2 if remaining_hits <= phase_two_hits else 1)
	while phase < wanted:
		phase += 1
		if phase == 3: _first_roar = true
		phase_changed.emit(phase)

func _choose_attack() -> void:
	if _first_roar:
		_prepare(&"roar")
		return
	var reachable: bool = _slam_can_reach_player()
	var choices: Array[StringName] = [&"throw"]
	if reachable: choices.append(&"slam")
	else:
		for _i: int in distant_rock_weight - 1: choices.append(&"throw")
	if phase >= 2 and _sweep_can_reach_player(): choices.append(&"sweep")
	if phase == 3 and not minions_present and _normals_since_roar >= minimum_attacks_between_roars: choices.append(&"roar")
	# Do not force a punch that cannot reach just to avoid repeating a rock.
	var alternatives: Array[StringName] = choices.filter(func(action: StringName): return action != _last_attack)
	if _repeats >= 2 and not alternatives.is_empty(): choices = alternatives
	var choice: StringName = choices[_rng.randi_range(0, choices.size()-1)]
	_repeats = _repeats+1 if choice == _last_attack else 1
	_last_attack = choice
	_prepare(choice)

func _slam_anchor(side: int) -> Vector2:
	var clip: Animation = timeline.get_animation(&"slam")
	var track: int = clip.find_track(NodePath("Presentation/Visual/Facing/ImpactPoint:position"), Animation.TYPE_VALUE)
	var anchor: Vector2 = clip.track_get_key_value(track, clip.track_get_key_count(track)-1) if track >= 0 else impact_point.position
	anchor.x *= 1 if side < 0 else -1
	return visual.transform * anchor

func _player_rect() -> Rect2:
	var half: Vector2 = player.body.shape.get_rect().size * player.body.global_scale.abs() / global_scale.abs() * 0.5
	return Rect2(to_local(player.body.global_position)-half, half*2)

func _slam_can_reach_player() -> bool:
	if not is_instance_valid(player) or player.dead: return false
	var side: int = -1 if player.global_position.x < global_position.x else 1
	var anchor: Vector2 = _slam_anchor(side)
	var target_x: float = clampf(to_local(player.global_position).x, horizontal_limits.x, horizontal_limits.y)
	anchor.x += clampf(target_x-anchor.x, -maximum_lean, maximum_lean)
	return Rect2(anchor-impact_size*0.5, impact_size).intersects(_player_rect())

func _sweep_can_reach_player() -> bool:
	if not is_instance_valid(player) or player.dead: return false
	var clip: Animation = timeline.get_animation(&"sweep")
	var track: int = clip.find_track(NodePath("Presentation/Visual/Facing/SweepPoint:position"), Animation.TYPE_VALUE)
	if track < 0: return false
	var minimum: float = INF
	var maximum: float = -INF
	for i: int in clip.track_get_key_count(track):
		var point: Vector2 = visual.transform * (clip.track_get_key_value(track,i) as Vector2)
		minimum = minf(minimum, point.x)
		maximum = maxf(maximum, point.x)
	# The same animation is reflected toward the side observed at preparation.
	if player.global_position.x >= global_position.x:
		var old_minimum: float = minimum
		minimum = -maximum
		maximum = -old_minimum
	return Rect2(Vector2(minimum-sweep_size.x*0.5,-sweep_height-sweep_size.y*0.5), Vector2(maximum-minimum+sweep_size.x,sweep_size.y)).intersects(_player_rect())

func minions_cleared() -> void:
	if not minions_present: return
	minions_present = false
	if active and not dead and not _cancelled and state == &"waiting":
		_finish_summon_cover()

func _finish_summon_cover() -> void:
	_normals_since_roar = 0
	_enter(&"recover", slam_recovery)

func _impact() -> void:
	if not can_attack(): return
	var point: Vector2 = to_global(Vector2(_attack_x, 0))
	var ray := PhysicsRayQueryParameters2D.create(point+Vector2(0,-24), point+Vector2(0,32), 1)
	var ground: Dictionary = get_world_2d().direct_space_state.intersect_ray(ray)
	if ground.is_empty() or ground.normal.y > -0.55 or absf(ground.position.y-point.y) > 6: return
	dust.global_position = ground.position
	dust.show()
	dust.play(&"dust")
	impact_audio.play()
	ground_impact.emit(ground.position)

func _attack_damage(previous: float, old_center: Vector2, size: Vector2, damage: int, start: float, end: float) -> void:
	if not can_attack() or previous >= _duration*end or _elapsed < _duration*start: return
	var center: Vector2 = _damage_center()
	# Complete sprites change poses discretely. Sweep the whole step between them.
	var a: Vector2 = old_center
	var b: Vector2 = center
	var points := PackedVector2Array()
	for position: Vector2 in [a,b]:
		for corner: Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
			points.append(position+corner*size*0.5)
	var hull: PackedVector2Array = Geometry2D.convex_hull(points)
	if hull[0].is_equal_approx(hull[-1]): hull.remove_at(hull.size()-1)
	var shape := ConvexPolygonShape2D.new()
	shape.points = hull
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.collision_mask = 2
	for result: Dictionary in get_world_2d().direct_space_state.intersect_shape(query, 16):
		var hero: Node2D = result.collider
		if not hero is Elizabeth or hero.dead or _hit_players.has(hero.get_instance_id()): continue
		if hero.receive_hit(center, damage): _hit_players[hero.get_instance_id()] = true

func receive_hit(_origin: Vector2 = Vector2.INF, damage: int = 1) -> bool:
	if not vulnerable(): return false
	remaining_hits = maxi(0, remaining_hits-maxi(1,damage))
	GameAudio.enemy_damaged()
	reaction.stop()
	reaction.play(&"hit")
	reaction.advance(0)
	fragments.global_position = core.global_position
	fragments.show()
	fragments.play(&"impact")
	if remaining_hits == 0:
		dead = true
		active = false
		core.collision_layer = 0

		attack_audio.stop()
		impact_audio.stop()
		_enter(&"defeat", defeat_duration)
		died.emit()
	return true

func cancel_attacks() -> void:
	_cancelled = true
	active = false
	core.collision_layer = 0

	attack_audio.stop()
	impact_audio.stop()
	timeline.pause()
	cancel_projectiles_requested.emit()
