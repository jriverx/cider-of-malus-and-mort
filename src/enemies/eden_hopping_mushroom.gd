extends EdenEnemy

@export_group("Hops")
@export var hop_interval: float = 1.0
@export var anticipation_duration: float = 0.19
@export var landing_duration: float = 0.16
@export var hop_speed: float = 170.0
@export var hop_impulse: float = 355.0
@export var patrol_distance: float = 240.0
var _cycle_left: float = 0.0
@onready var encounter_limit: EncounterLimit = get_node_or_null("EncounterLimit") as EncounterLimit

func _set_facing(direction: int) -> void:
	super._set_facing(direction)
	# The delivered head and teeth point to the left.
	art.flip_h = true

func _safe_landing(distance: float) -> bool:
	var feet := global_position + Vector2(0, -32)
	if not _line_clear(feet, feet + Vector2(float(facing) * distance, 0)): return false
	if not _floor_ahead(distance): return false
	if encounter_limit == null or not encounter_limit.bounds.has_area(): return true
	var destination := global_position + Vector2(float(facing) * distance, 0)
	return Rect2(encounter_limit.home + encounter_limit.bounds.position, encounter_limit.bounds.size).has_point(destination)

func _safe_stride_fraction() -> float:
	var stride := hop_speed * 2.0 * hop_impulse / gravity
	for fraction: float in [1.0, 0.55, 0.25]:
		if _safe_landing(stride * fraction): return fraction
	return 0.0

func _tick_species(delta: float) -> void:
	_cycle_left = maxf(0.0, _cycle_left - delta)
	match state:
		&"idle":
			velocity.x = 0.0
			if is_on_floor() and _cycle_left <= anticipation_duration:
				# Choose each takeoff from the observed player position. Never steer
				# or reverse a hop already in the air.
				var chasing := _target()
				if chasing:
					var distance_x: float = _player.global_position.x - global_position.x
					if absf(distance_x) > 1.0: _set_facing(int(signf(distance_x)))
				elif absf(global_position.x - _origin.x) >= patrol_distance:
					_set_facing(int(signf(_origin.x - global_position.x)))
				var stride: float = hop_speed * 2.0 * hop_impulse / gravity
				var outside_patrol := absf(global_position.x + float(facing) * stride - _origin.x) > patrol_distance
				var moving_outward := (global_position.x - _origin.x) * float(facing) >= 0.0
				if not chasing and (is_on_wall() or not _safe_landing(stride) or (outside_patrol and moving_outward)):
					_set_facing(-facing)
				if not chasing and _safe_stride_fraction() == 0.0:
					_cycle_left = hop_interval
					return
				_enter(&"compress")
				_play(&"compress", anticipation_duration)
		&"compress":
			velocity.x = 0.0
			if state_elapsed >= anticipation_duration:
				_cycle_left = hop_interval
				if _target():
					var difference: float = _player.global_position.x - global_position.x
					if absf(difference) > 1.0: _set_facing(int(signf(difference)))
				# A full stride can end beyond the ledge after a hit interrupts
				# the last hop. Shorten the next hop without turning away.
				velocity = Vector2(float(facing) * hop_speed * _safe_stride_fraction(), -hop_impulse)
				_enter(&"hop")
				_play(&"launch", 0.125)
		&"hop":
			if is_on_wall(): velocity.x = 0.0
			if is_on_floor() and state_elapsed > 0.08:
				velocity.x = 0.0
				_enter(&"land")
				_play(&"land", landing_duration)
			elif state_elapsed >= 0.125 and art.animation != &"air":
				_play(&"air", maxf(0.15, 2.0 * hop_impulse / gravity - 0.125))
		&"land":
			velocity.x = 0.0
			if state_elapsed >= landing_duration: _enter(&"idle")

func _committed() -> bool:
	return state == &"hop"
