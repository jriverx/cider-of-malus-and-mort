@tool
class_name ElizabethRoomLight
extends Node2D

signal cast_started
signal light_switched(room: RoomLightZone)
@export var animation_frames: SpriteFrames
@export var unarmed_animation_frames: SpriteFrames
@export var enabled: bool = true
@export var cast_action: StringName = &"room_light"
@export_range(0.25, 2, 0.05) var cast_duration: float = 0.65
@export_range(0, 12, 0.05) var recovery: float = 0.35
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
@onready var sigil: Sprite2D = get_node_or_null("CastSigil") as Sprite2D

func with_animations(base: SpriteFrames) -> SpriteFrames:
	if animation_frames == null or base == null: return base
	var combined := base.duplicate() as SpriteFrames
	var casts := animation_frames
	if not base.has_animation(&"attack") and unarmed_animation_frames != null:
		casts = unarmed_animation_frames
	for clip: StringName in casts.get_animation_names():
		if combined.has_animation(clip): combined.remove_animation(clip)
		combined.add_animation(clip)
		combined.set_animation_loop(clip, false)
		combined.set_animation_speed(clip, casts.get_animation_speed(clip))
		for i: int in casts.get_frame_count(clip):
			combined.add_frame(clip, casts.get_frame_texture(clip, i), casts.get_frame_duration(clip, i))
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
	_update_sigil()

func available() -> bool:
	return enabled and is_instance_valid(room) and room.contains_actor(hero) and (not room.has_method("can_cast_from") or room.call("can_cast_from", hero))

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
	_update_sigil()

func _update_sigil() -> void:
	if sigil == null: return
	sigil.visible = _pulse > 0 and is_instance_valid(hero)
	if not sigil.visible: return
	var phase := 1.0 - _pulse / 0.4
	sigil.position = Vector2(pulse_offset.x * hero.facing, pulse_offset.y)
	sigil.scale = Vector2.ONE * (30.0 + phase * 12.0) / sigil.texture.get_height()
	sigil.modulate = Color(1, 0.94, 0.75, 1.0 - phase)
