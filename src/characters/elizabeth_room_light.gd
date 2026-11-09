@tool
class_name ElizabethRoomLight
extends Node2D

signal cast_started
signal light_switched(room: RoomLightZone)
@export var animation_frames: SpriteFrames
@export var enabled: bool = true
@export var cast_action: StringName = &"room_light"
@export_range(0.25, 2, 0.05) var cast_duration: float = 0.65
@export_range(0.1, 3, 0.05) var recovery: float = 0.35
@export var pulse_offset := Vector2(44, -121)
@export var rooms: Array[NodePath] = []
var active: bool = false
var room: RoomLightZone
var _casting_room: RoomLightZone
var _elapsed: float = 0
var _wait: float = 0
var _switched: bool = false
var _pulse: float = 0
@onready var hero: Elizabeth = get_parent() as Elizabeth

func with_animations(base: SpriteFrames) -> SpriteFrames:
	if animation_frames == null or base == null: return base
	var combined := base.duplicate() as SpriteFrames
	for clip: StringName in animation_frames.get_animation_names():
		if combined.has_animation(clip): combined.remove_animation(clip)
		combined.add_animation(clip)
		combined.set_animation_loop(clip, false)
		combined.set_animation_speed(clip, animation_frames.get_animation_speed(clip))
		for i: int in animation_frames.get_frame_count(clip):
			combined.add_frame(clip, animation_frames.get_frame_texture(clip, i), animation_frames.get_frame_duration(clip, i))
	return combined

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint(): return
	_wait = maxf(0, _wait - delta)
	_pulse = maxf(0, _pulse - delta)
	room = null
	if enabled:
		for path: NodePath in rooms:
			var candidate := get_node_or_null(path) as RoomLightZone
			if candidate != null and candidate.contains_actor(hero):
				room = candidate
				break
	queue_redraw()

func available() -> bool:
	return enabled and is_instance_valid(room) and room.contains_actor(hero)

func start() -> bool:
	if not available() or active or _wait > 0 or hero.dead or not hero.controls_enabled: return false
	if hero.is_in_dialogue() or hero.is_stunned() or hero.is_swimming() or not hero.is_on_floor(): return false
	if hero.active_ladder != null or hero.crouched or hero.action != &"": return false
	if PlayerGuide.opened or get_tree().paused or not hero.art.sprite_frames.has_animation(&"room_light"): return false
	active = true
	_switched = false
	_elapsed = 0
	_casting_room = room
	hero.velocity.x = 0
	hero._jump_buffer = 0
	hero._play_action(&"room_light", cast_duration)
	cast_started.emit()
	return true

func step(delta: float) -> void:
	if not is_instance_valid(_casting_room) or not _casting_room.contains_actor(hero):
		cancel()
		return
	_elapsed += delta
	hero.velocity.x = 0
	hero._jump_buffer = 0
	hero._apply_gravity(delta)
	hero._move(delta)
	if not hero.is_on_floor():
		cancel()
		return
	# Emission follows the third drawing and its editable frame exposures.
	var total: float = 0
	var before: float = 0
	for i: int in hero.art.sprite_frames.get_frame_count(&"room_light"):
		var exposure := hero.art.sprite_frames.get_frame_duration(&"room_light", i)
		total += exposure
		if i < 2: before += exposure
	if not _switched and _elapsed >= cast_duration * before / maxf(0.01, total):
		_switched = true
		if _casting_room.toggle():
			_pulse = 0.4
			light_switched.emit(_casting_room)
	if _elapsed >= cast_duration:
		_wait = recovery
		cancel()
		hero._choose_locomotion()

func cancel() -> void:
	if active:
		active = false
		if hero.action == &"room_light": hero._finish_action()
	_casting_room = null
	_pulse = 0
	queue_redraw()

func _draw() -> void:
	if _pulse <= 0 or not is_instance_valid(hero): return
	var point := Vector2(pulse_offset.x * hero.facing, pulse_offset.y)
	var phase := 1.0 - _pulse / 0.4
	var tint := Color(0.95, 0.84, 0.52, (1.0 - phase) * 0.9)
	draw_arc(point, 6 + phase * 34, 0, TAU, 32, tint, 1.5, true)
	draw_circle(point, 4, tint)
	for i: int in 6:
		var d := Vector2.from_angle(i * TAU / 6 + phase)
		draw_line(point + d * (10 + phase * 14), point + d * (15 + phase * 18), tint, 1.5, true)
