@tool
class_name MandrakeEnemy
extends Area2D

signal died

const FLOWER_PALETTES = [
	preload("res://assets/materials/red_foliage.tres"),
	preload("res://assets/materials/mandrake_wine.tres"),
	preload("res://assets/materials/mandrake_terracotta.tres")
]


@export_group("Golpes")
@export_range(1, 100, 1) var hits_to_defeat: int = 2:
	set(value):
		hits_to_defeat = maxi(1, value)
		remaining_hits = mini(remaining_hits, hits_to_defeat)
@export_range(0.05, 2, 0.01) var hurt_recovery: float = 0.25
@export_range(1, 1600, 1) var lose_distance: float = 640.0

@export_group("Ciclo")
@export_range(0.05, 3, 0.01) var warning_time: float = 0.25
@export_range(0.05, 3, 0.01) var emerge_time: float = 0.35
@export_range(0.05, 3, 0.01) var hover_time: float = 0.40
@export_range(0.05, 5, 0.01) var scream_time: float = 1.5
@export_range(0.05, 5, 0.01) var tired_time: float = 2.0
@export_range(0.05, 3, 0.01) var bury_time: float = 0.35
@export_range(0.05, 5, 0.01) var buried_recovery: float = 0.75
@export_range(0, 160, 1) var float_height: float = 48.0
@export_range(0.05, 5, 0.01) var stun_duration: float = 2.0
@export_range(1, 5000, 1) var defeat_gravity: float = 1450.0
@export_range(0.1, 3, 0.01) var buried_defeat_time: float = 0.6
@export_range(0.1, 3, 0.01) var exposed_defeat_time: float = 0.8

@export_group("Presentación")
@export_enum("Rosa viejo", "Granate", "Terracota") var flower_tone: int = 0:
	set(value):
		flower_tone = clampi(value, 0, 2)
		_refresh_visual()
@export var animation_frames: SpriteFrames:
	set(value):
		animation_frames = value
		_refresh_visual()
@export_range(0.05, 2, 0.01) var artwork_scale: float = 0.45:
	set(value):
		artwork_scale = maxf(0.05, value)
		_refresh_visual()
@export var frame_origin: Vector2 = Vector2(256, 448):
	set(value):
		frame_origin = value
		_refresh_visual()

@onready var art: AnimatedSprite2D = $Lift/Visual/Art
@onready var detector: Area2D = $Detector
@onready var buried_body: CollisionShape2D = $BuriedBody
@onready var exposed_body: CollisionShape2D = $ExposedBody
@onready var scream_shape: CollisionShape2D = $ScreamZone/Collision
@onready var waves: AnimatedSprite2D = $ScreamZone/Waves
@onready var soil: AnimatedSprite2D = $Soil
@onready var impact: AnimatedSprite2D = $Lift/Impact
@onready var scream_audio: AudioStreamPlayer2D = $ScreamAudio
@onready var _body_origin: Vector2 = $ExposedBody.position

var remaining_hits: int = 2
var dead: bool = false
var state: StringName = &"buried"
var _phase_left: float = 0.0
var _phase_duration: float = 0.0
var _lift: float = 0.0
var _start_lift: float = 0.0
var _death_speed: float = 0.0
var _death_animation_finished: bool = false
var _exposed: bool = false
var _tracked_player: Elizabeth
var _hit_players: Dictionary = {}


func _ready() -> void:
	_refresh_visual()
	waves.hide()
	soil.hide()
	impact.hide()
	if Engine.is_editor_hint():
		return
	remaining_hits = hits_to_defeat
	art.animation_finished.connect(_on_animation_finished)
	soil.animation_finished.connect(soil.hide)
	impact.animation_finished.connect(impact.hide)
	_enter_buried(0.0)


func _refresh_visual() -> void:
	if not is_inside_tree() or art == null:
		return
	$Lift/Visual.scale = Vector2.ONE * artwork_scale
	art.material = FLOWER_PALETTES[flower_tone]
	art.centered = false
	art.offset = -frame_origin
	if animation_frames != null:
		art.sprite_frames = animation_frames


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if dead:
		if state == &"defeat_exposed":
			_death_speed += defeat_gravity * delta
			_set_lift(maxf(0.0, _lift - _death_speed * delta))
		if _death_animation_finished and _lift <= 0:
			queue_free()
		return
	if is_instance_valid(_tracked_player) and _tracked_player.dead:
		_tracked_player = null
		if _exposed and state != &"bury":
			_enter_bury()
		elif not _exposed and state != &"buried":
			_enter_buried(buried_recovery)
	_phase_left = maxf(0.0, _phase_left - delta)
	match state:
		&"buried":
			if _phase_left <= 0:
				var target: Elizabeth = _target_in_range()
				if target != null:
					_tracked_player = target
					_enter_phase(&"warn", warning_time)
		&"warn":
			if _target_in_range() == null:
				_enter_buried(buried_recovery)
			elif _phase_left <= 0:
				_set_exposed(true)
				_enter_phase(&"emerge", emerge_time)
				_play_effect(soil, &"soil")
		&"emerge":
			_set_lift(lerpf(_start_lift, float_height, _phase_progress()))
			if _phase_left <= 0:
				_set_lift(float_height)
				_enter_phase(&"hover", hover_time)
		&"hover":
			if _phase_left <= 0:
				_enter_phase(&"scream", scream_time)
				_hit_players.clear()
				_play_effect(waves, &"waves")
				_play_scream_audio()
		&"scream":
			if _phase_left <= 0:
				_enter_tired()
			else:
				_apply_scream()
		&"tired":
			if _phase_left <= 0:
				_enter_bury()
		&"bury":
			_set_lift(lerpf(_start_lift, 0.0, _phase_progress()))
			if _phase_left <= 0:
				_enter_buried(buried_recovery)
		&"hurt_buried":
			if _phase_left <= 0:
				_enter_buried(buried_recovery)
		&"hurt_exposed":
			if _phase_left <= 0:
				_enter_tired()


func _play_scream_audio() -> void:
	if scream_audio.stream == null: return
	# Use the same duration as the damaging state, including Inspector edits.
	scream_audio.pitch_scale = scream_audio.stream.get_length() / maxf(0.05, scream_time)
	scream_audio.play()

func _target_in_range() -> Elizabeth:
	var tracked_limit := get_node_or_null("EncounterLimit") as EncounterLimit
	if is_instance_valid(_tracked_player) and not _tracked_player.dead and not EncounterLimit.is_protected(_tracked_player) and global_position.distance_to(_tracked_player.global_position) <= lose_distance:
		if tracked_limit == null or tracked_limit.allows_tracking(_tracked_player): return _tracked_player
	for body: Node2D in detector.get_overlapping_bodies():
		if body is Elizabeth and not body.dead and not EncounterLimit.is_protected(body):
			if tracked_limit != null and not tracked_limit.allows_target(body): continue
			return body as Elizabeth
	return null


func _phase_progress() -> float:
	return clampf(1.0 - _phase_left / maxf(_phase_duration, 0.001), 0, 1)


func _enter_phase(next: StringName, duration: float) -> void:
	state = next
	_phase_left = duration
	_phase_duration = duration
	_start_lift = _lift
	_play_clip(next, 0.0 if next in [&"hover", &"tired"] else duration)


func _enter_buried(wait: float) -> void:
	_stop_scream()
	_set_lift(0.0)
	_set_exposed(false)
	state = &"buried"
	_phase_left = wait
	art.stop()
	art.animation = &"buried"
	art.frame = 0
	art.speed_scale = 1.0


func _enter_tired() -> void:
	_stop_scream()
	_enter_phase(&"tired", tired_time)


func _enter_bury() -> void:
	_stop_scream()
	_enter_phase(&"bury", bury_time)
	_play_effect(soil, &"soil")


func _stop_scream() -> void:
	waves.stop()
	waves.hide()
	scream_audio.stop()


func _set_lift(height: float) -> void:
	_lift = height
	$Lift.position.y = -height
	exposed_body.position = _body_origin - Vector2(0, height)


func _set_exposed(value: bool) -> void:
	_exposed = value
	buried_body.set_deferred("disabled", value)
	exposed_body.set_deferred("disabled", not value)


func _apply_scream() -> void:
	if dead or state != &"scream" or scream_shape.disabled or scream_shape.shape == null:
		return
	MandrakeScream.apply_hits(self, $ScreamZone, scream_shape, $Lift/Mouth, _hit_players, stun_duration, waves.sprite_frames)


func can_deal_contact_damage() -> bool:
	if dead or not _exposed:
		return false
	if art.animation == &"emerge" and art.frame == 0:
		return false
	return art.animation != &"bury" or art.frame < art.sprite_frames.get_frame_count(&"bury") - 1


func receive_hit(_hit_origin: Vector2 = Vector2.INF, damage: int = 1) -> bool:
	if dead or remaining_hits <= 0:
		return false
	remaining_hits = maxi(0, remaining_hits - maxi(1, damage))
	GameAudio.enemy_damaged()
	$HitResponse.flash()
	_play_effect(impact, &"impact")
	if remaining_hits == 0:
		_stop_scream()
		dead = true
		collision_layer = 0
		_death_animation_finished = false
		_death_speed = 0.0
		_enter_phase(&"defeat_exposed" if _exposed else &"defeat_buried", exposed_defeat_time if _exposed else buried_defeat_time)
		died.emit()
	elif $HitResponse.try_stagger():
		_stop_scream()
		_enter_phase(&"hurt_exposed" if _exposed else &"hurt_buried", hurt_recovery)
	return true


func _play_clip(clip: StringName, duration: float = 0.0) -> void:
	if art.sprite_frames == null or not art.sprite_frames.has_animation(clip):
		return
	art.stop()
	art.speed_scale = 1.0
	# The supplied scream includes emergence; this state starts already exposed.
	var first: int = maxi(0, art.sprite_frames.get_frame_count(clip) - 3) if clip == &"scream" else 0
	if duration > 0:
		var units: float = 0.0
		for frame in range(first, art.sprite_frames.get_frame_count(clip)):
			units += art.sprite_frames.get_frame_duration(clip, frame)
		art.speed_scale = units / maxf(art.sprite_frames.get_animation_speed(clip), 0.01) / duration
	art.play(clip)
	art.frame = first


func _play_effect(effect: AnimatedSprite2D, clip: StringName) -> void:
	effect.show()
	effect.stop()
	effect.play(clip)


func _on_animation_finished() -> void:
	if dead and art.animation in [&"defeat_buried", &"defeat_exposed"]:
		_death_animation_finished = true
