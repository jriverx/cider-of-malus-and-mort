@tool
class_name AggressiveMandrakeEnemy
extends CharacterBody2D

signal died

const FLOWER_PALETTES = [
	preload("res://assets/materials/red_foliage.tres"),
	preload("res://assets/materials/mandrake_wine.tres"),
	preload("res://assets/materials/mandrake_terracotta.tres")
]


@export_group("Golpes")
@export_range(1, 100, 1) var hits_to_defeat: int = 3:
	set(value):
		hits_to_defeat = maxi(1, value)
		remaining_hits = mini(remaining_hits, hits_to_defeat)
@export_range(0.05, 2, 0.01) var hurt_recovery: float = 0.25
@export_range(1, 1600, 1) var lose_distance: float = 640.0
@export_range(0.05, 5, 0.01) var stun_duration: float = 2.0

@export_group("Saltos")
@export_range(0, 1000, 1) var maximum_hop_distance: float = 180.0
@export_range(0, 500, 1) var desired_player_distance: float = 96.0
@export_range(1, 1500, 1) var maximum_horizontal_speed: float = 600.0
@export_range(1, 1500, 1) var jump_speed: float = 440.0
@export_range(1, 5000, 1) var gravity: float = 1450.0
@export_range(1, 3000, 1) var maximum_fall_speed: float = 950.0
@export var cleanup_y: float = 1800.0

@export_group("Ciclo")
@export_range(0.05, 3, 0.01) var warning_time: float = 0.25
@export_range(0.05, 3, 0.01) var emerge_time: float = 0.35
@export_range(0.05, 3, 0.01) var hover_time: float = 0.40
@export_range(0.05, 5, 0.01) var scream_time: float = 1.5
@export_range(0.05, 5, 0.01) var tired_time: float = 2.0
@export_range(0.05, 3, 0.01) var landing_recovery: float = 0.20
@export_range(0.05, 3, 0.01) var bury_time: float = 0.35
@export_range(0.05, 5, 0.01) var buried_recovery: float = 0.75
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

@onready var art: AnimatedSprite2D = $Visual/Art
@onready var detector: Area2D = $Detector
@onready var buried_body: CollisionShape2D = $BuriedBody
@onready var exposed_body: CollisionShape2D = $ExposedBody
@onready var ground_probe: RayCast2D = $GroundProbe
@onready var scream_shape: CollisionShape2D = $ScreamZone/Collision
@onready var waves: AnimatedSprite2D = $ScreamZone/Waves
@onready var soil: AnimatedSprite2D = $Soil
@onready var impact: AnimatedSprite2D = $Impact
@onready var scream_audio: AudioStreamPlayer2D = $ScreamAudio
@onready var _scream_offset: Vector2 = $ScreamZone.position

var remaining_hits: int = 3
var dead: bool = false
var state: StringName = &"buried"
var _phase_left: float = 0.0
var _aim_x: float = 0.0
var _hop_target_x: float = 0.0
var _hop_speed: float = 0.0
var _ground_point: Vector2
var _exposed: bool = false
var _tracked_player: Elizabeth
var _hit_players: Dictionary = {}
var _death_animation_finished: bool = false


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
	$Visual.scale = Vector2.ONE * artwork_scale
	art.material = FLOWER_PALETTES[flower_tone]
	art.centered = false
	art.offset = -frame_origin
	if animation_frames != null:
		art.sprite_frames = animation_frames


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if $EncounterLimit.step_recovery(delta): return
	if global_position.y > cleanup_y:
		queue_free()
		return
	if dead:
		_step_defeat(delta)
		return
	if is_instance_valid(_tracked_player) and _tracked_player.dead:
		_tracked_player = null
		if state in [&"jump", &"hover", &"scream", &"tired", &"hurt_exposed"]:
			_enter_fall()
		elif state in [&"warn", &"emerge"]:
			_cancel_preparation()
	_phase_left = maxf(0.0, _phase_left - delta)
	match state:
		&"buried":
			if _phase_left <= 0 and is_on_floor():
				var target: Elizabeth = _target_in_range()
				if target != null:
					_tracked_player = target
					_aim_x = target.global_position.x
					art.flip_h = _aim_x > global_position.x
					_enter_phase(&"warn", warning_time)
		&"warn":
			if _target_in_range() == null:
				_cancel_preparation()
			elif _phase_left <= 0:
				_set_exposed(true)
				_enter_phase(&"emerge", emerge_time)
				_play_effect(soil, &"soil")
		&"emerge":
			if _target_in_range() == null:
				_cancel_preparation()
			elif _phase_left <= 0:
				_launch_hop()
		&"hover":
			if _phase_left <= 0:
				_enter_phase(&"scream", scream_time)
				_hit_players.clear()
				_play_effect(waves, &"waves")
				_play_scream_audio()
		&"scream":
			if _phase_left <= 0:
				_stop_scream()
				_enter_phase(&"tired", tired_time)
			else:
				MandrakeScream.apply_hits(self, $ScreamZone, scream_shape, $Mouth, _hit_players, stun_duration, waves.sprite_frames)
		&"tired":
			if _phase_left <= 0:
				_enter_fall()
		&"hurt_exposed":
			if _phase_left <= 0:
				if is_on_floor():
					_enter_land()
				else:
					_enter_fall()
		&"hurt_buried":
			if _phase_left <= 0:
				_enter_buried(buried_recovery)
		&"land":
			if _phase_left <= 0:
				_enter_bury()
		&"bury":
			if _phase_left <= 0:
				_enter_buried(buried_recovery)
	if state in [&"hover", &"scream", &"tired"]:
		velocity = Vector2.ZERO
		return
	if state == &"jump":
		# Stop at the committed point even when the player changes direction.
		velocity.x = clampf((_hop_target_x - global_position.x) / delta, -absf(_hop_speed), absf(_hop_speed))
	else:
		velocity.x = 0.0
	_move_with_gravity(delta)
	if state == &"jump":
		if is_on_wall():
			_hop_speed = 0.0
		if is_on_ceiling():
			_enter_fall()
		elif velocity.y >= 0:
			_begin_hover_or_fall()
	if state == &"fall" and is_on_floor():
		_enter_land()


func _play_scream_audio() -> void:
	if scream_audio.stream == null: return
	scream_audio.pitch_scale = scream_audio.stream.get_length() / maxf(0.05, scream_time)
	scream_audio.play()

func _target_in_range() -> Elizabeth:
	var tracked_limit := get_node_or_null("EncounterLimit") as EncounterLimit
	if is_instance_valid(_tracked_player) and not _tracked_player.dead and not EncounterLimit.is_protected(_tracked_player) and global_position.distance_to(_tracked_player.global_position) <= lose_distance:
		if tracked_limit == null or tracked_limit.allows_tracking(_tracked_player): return _tracked_player
	for body: Node2D in detector.get_overlapping_bodies():
		if body is Elizabeth and not body.dead and not EncounterLimit.is_protected(body):
			var limit: EncounterLimit = get_node_or_null("EncounterLimit") as EncounterLimit
			if limit != null and not limit.allows_target(body): continue
			return body as Elizabeth
	return null


func _launch_hop() -> void:
	var separation: float = _aim_x - global_position.x
	var distance: float = minf(maximum_hop_distance, maxf(0.0, absf(separation) - desired_player_distance))
	_hop_target_x = global_position.x + signf(separation) * distance
	_hop_target_x = $EncounterLimit.clamp_destination_x(_hop_target_x, exposed_body.shape.get_rect().size.x * 0.5 + 3.0)
	var ascent_time: float = jump_speed / gravity
	_hop_speed = clampf((_hop_target_x - global_position.x) / ascent_time, -maximum_horizontal_speed, maximum_horizontal_speed)
	velocity = Vector2(_hop_speed, -jump_speed)
	_enter_phase(&"jump", ascent_time)


func _begin_hover_or_fall() -> void:
	ground_probe.force_raycast_update()
	if not ground_probe.is_colliding() or ground_probe.get_collision_normal().y > -0.5:
		_enter_fall()
		return
	_ground_point = ground_probe.get_collision_point()
	$ScreamZone.global_position = _ground_point + _scream_offset
	velocity = Vector2.ZERO
	_enter_phase(&"hover", hover_time)


func _move_with_gravity(delta: float) -> void:
	velocity.y = minf(velocity.y + gravity * delta, maximum_fall_speed)
	move_and_slide()


func _enter_fall() -> void:
	_stop_scream()
	_hop_speed = 0.0
	velocity = Vector2(0.0, maxf(0.0, velocity.y))
	_enter_phase(&"fall", 0.0)

func _begin_encounter_recovery() -> void:
	_enter_fall()


func _enter_land() -> void:
	velocity = Vector2.ZERO
	_enter_phase(&"land", landing_recovery)
	_play_effect(soil, &"soil")


func _cancel_preparation() -> void:
	if _exposed:
		_enter_bury()
	else:
		_enter_buried(buried_recovery)


func _enter_bury() -> void:
	_stop_scream()
	_enter_phase(&"bury", bury_time)
	_play_effect(soil, &"soil")


func _enter_buried(wait: float) -> void:
	_stop_scream()
	_set_exposed(false)
	velocity.x = 0.0
	state = &"buried"
	_phase_left = wait
	art.stop()
	art.animation = &"buried"
	art.frame = 0
	art.speed_scale = 1.0
	$ScreamZone.position = _scream_offset


func _enter_phase(next: StringName, duration: float) -> void:
	state = next
	_phase_left = duration
	_play_clip(next, 0.0 if next in [&"hover", &"tired"] else duration)


func _set_exposed(value: bool) -> void:
	_exposed = value
	buried_body.set_deferred("disabled", value)
	exposed_body.set_deferred("disabled", not value)


func _stop_scream() -> void:
	waves.stop()
	waves.hide()
	scream_audio.stop()


func can_deal_contact_damage() -> bool:
	if dead or not _exposed or EncounterLimit.is_recovering_host(self):
		return false
	if art.animation == &"emerge" and art.frame == 0:
		return false
	return art.animation != &"bury" or art.frame < art.sprite_frames.get_frame_count(&"bury") - 1


func receive_hit(hit_origin: Vector2 = Vector2.INF, damage: int = 1) -> bool:
	if dead or remaining_hits <= 0 or EncounterLimit.is_recovering_host(self):
		return false
	remaining_hits = maxi(0, remaining_hits - maxi(1, damage))
	GameAudio.enemy_damaged()
	$HitResponse.flash()
	_play_effect(impact, &"impact")
	if remaining_hits == 0:
		_stop_scream()
		_hop_speed = 0.0
		velocity = Vector2(0.0, maxf(0.0, velocity.y))
		dead = true
		collision_layer = 0
		_death_animation_finished = false
		if not _exposed:
			_enter_phase(&"defeat_buried", buried_defeat_time)
		elif is_on_floor():
			_enter_phase(&"defeat_exposed", exposed_defeat_time)
		else:
			_enter_phase(&"defeat_air", exposed_defeat_time * 0.5)
		died.emit()
	elif $HitResponse.try_stagger():
		_stop_scream()
		_hop_speed = 0.0
		velocity = Vector2(0.0, maxf(0.0, velocity.y))
		if hit_origin.is_finite(): art.flip_h = hit_origin.x > global_position.x
		_enter_phase(&"hurt_exposed" if _exposed else &"hurt_buried", hurt_recovery)
	return true


func _step_defeat(delta: float) -> void:
	velocity.x = 0.0
	_move_with_gravity(delta)
	if state == &"defeat_air" and is_on_floor():
		_death_animation_finished = false
		_enter_phase(&"defeat_land", exposed_defeat_time * 0.5)
	if _death_animation_finished and is_on_floor():
		queue_free()


func _play_clip(clip: StringName, duration: float = 0.0) -> void:
	if art.sprite_frames == null or not art.sprite_frames.has_animation(clip):
		return
	art.stop()
	art.speed_scale = 1.0
	# Skip the emergence lead-in while the plant is already airborne.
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
	if dead and art.animation in [&"defeat_buried", &"defeat_exposed", &"defeat_land"]:
		_death_animation_finished = true
