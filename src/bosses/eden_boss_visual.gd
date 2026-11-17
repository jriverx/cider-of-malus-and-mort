class_name EdenBossVisual
extends Node2D

signal action_finished
signal hit_presented
@onready var art: AnimatedSprite2D = $Facing/Art
@onready var poses: AnimationPlayer = $Poses
var clip: StringName = &"idle"
var clip_elapsed: float = 0.0
var clip_duration: float = 1.0
var _flash_left: float = 0.0

func _ready() -> void:
	poses.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	play_clip(&"idle", 1.8)

func play_clip(next: StringName, duration: float) -> void:
	clip = next
	clip_elapsed = 0.0
	clip_duration = maxf(duration, 0.01)
	if art.sprite_frames.has_animation(clip):
		art.animation = clip
		art.pause()
	if poses.has_animation(clip):
		poses.play(clip, -1, poses.get_animation(clip).length / clip_duration)
		poses.advance(0)
	else: poses.stop()
	draw_frame()

func advance_clip(delta: float) -> void:
	clip_elapsed += delta
	poses.advance(delta)
	draw_frame()
	_flash_left = maxf(0.0, _flash_left - delta)
	art.self_modulate = Color(1.8, 1.8, 1.8) if _flash_left > 0 else Color.WHITE
	art.position.x = sin(_flash_left * 240.0) * 2.0 if _flash_left > 0 else 0.0

func draw_frame() -> void:
	if not art.sprite_frames.has_animation(clip): return
	var total: float = 0.0
	var count: int = art.sprite_frames.get_frame_count(clip)
	for index: int in count: total += art.sprite_frames.get_frame_duration(clip, index)
	var phase: float = fmod(clip_elapsed / clip_duration, 1.0) if art.sprite_frames.get_animation_loop(clip) else minf(clip_elapsed / clip_duration, 0.999999)
	var target: float = phase * total
	for index: int in count:
		var exposure: float = art.sprite_frames.get_frame_duration(clip, index)
		if target < exposure or index == count - 1:
			art.set_frame_and_progress(index, clampf(target / exposure, 0.0, 0.99999))
			return
		target -= exposure

func flash() -> void:
	_flash_left = 0.08
	hit_presented.emit()
