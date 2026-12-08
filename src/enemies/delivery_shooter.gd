class_name DeliveryShooter
extends EdenEnemy
## New supplied species share damage/status handling, not the former attacks.
@export_enum("fish", "eye") var species: String = "fish"
@export var walk_speed: float = 45.0
@export var patrol_distance: float = 220.0
@export var attack_distance: float = 340.0
@export var preparation_time: float = 0.55
@export var recovery_time: float = 1.2
@export var projectile_speed: float = 290.0
@export var projectiles_path: NodePath
@export var projectile_bounds := Rect2(-4096, -4096, 32768, 32768)
var _released: bool = false
var _shots: Array[WeakRef] = []
var _aim := Vector2.ZERO
var _cooldown: float = 0.6

func _physics_process(delta: float) -> void:
	var limit := get_node_or_null("EncounterLimit") as EncounterLimit
	if limit != null and limit.step_recovery(delta): return
	super._physics_process(delta)

func _tick_species(delta: float) -> void:
	_cooldown = maxf(0, _cooldown - delta)
	_shots = _shots.filter(func(shot: WeakRef) -> bool: return is_instance_valid(shot.get_ref()))
	match state:
		&"idle", &"walk":
			var target: bool = _target()
			if target:
				var difference := _player.global_position - global_position
				if absf(difference.x) > 12: _set_facing(int(signf(difference.x)))
				if _cooldown <= 0 and (species != "fish" or _shots.is_empty()) and absf(difference.x) <= attack_distance and absf(difference.y) < 220:
					_aim = _player.global_position + Vector2(0,-64)
					velocity.x = 0
					_enter(&"prepare")
					_play(&"prepare", preparation_time)
					return
			if species == "eye":
				velocity.x = 0
				var gaze: StringName = &"watch_left" if target else &"idle"
				if art.animation != gaze: _play(gaze)
				return
			if not target and absf(global_position.x - _origin.x) > patrol_distance:
				_set_facing(-1 if global_position.x > _origin.x else 1)
			var next := global_position + Vector2(facing * 40,0)
			var limit := get_node_or_null("EncounterLimit") as EncounterLimit
			var allowed: bool = limit == null or limit.allows_point(next)
			if not _floor_ahead(40) or not allowed or is_on_wall():
				velocity.x = 0
				if not target: _set_facing(-facing)
			else: velocity.x = facing * walk_speed
			var clip: StringName = &"walk" if absf(velocity.x) > 1 else &"idle"
			if art.animation != clip: _play(clip)
		&"prepare":
			velocity.x = 0
			if state_elapsed >= preparation_time:
				_released = false
				_enter(&"release")
				_play(&"release", 0.32)
		&"release":
			# Keep the drawn fish in the hand until the last release exposure.
			var release_now: bool = art.frame >= 2 if species == "fish" else state_elapsed >= 0.10
			if not _released and release_now:
				_released = true
				_release.call_deferred()
				return
			if state_elapsed >= 0.32:
				_enter(&"recover")
				_play(&"recover", 0.5)
		&"recover":
			if state_elapsed >= recovery_time:
				_cooldown = 0.25
				_enter(&"idle")

func _set_facing(direction: int) -> void:
	if direction == 0: return
	facing = 1 if direction > 0 else -1
	# Both source sheets face left; the eye's directional idle is also authored.
	facing_node.scale.x = -float(facing)

func _target() -> bool:
	var limit := get_node_or_null("EncounterLimit") as EncounterLimit
	if limit != null and is_instance_valid(_player) and not limit.allows_detection(_player, detection_distance): return false
	return super._target()

func _release() -> void:
	if dead or _suspended or not is_instance_valid(_player) or _player.dead or state != &"release": return
	var projectile := DeliveryProjectile.new()
	projectile.appearance = species
	projectile.acceleration_y = 90.0 if species == "fish" else 0.0
	var reach := minf(77.0, absf(_aim.x - global_position.x) * 0.8) if species == "fish" else 61.0
	var origin := global_position + Vector2(facing * reach, -138 if species == "fish" else -67)
	projectile.configure(self, _player, origin, _aim, projectile_speed)
	var container: Node = get_node_or_null(projectiles_path) if not projectiles_path.is_empty() else null
	if container == null: container = get_tree().current_scene
	_shots.append(weakref(projectile))
	projectile.spawn_in(container)

func _committed() -> bool:
	return state == &"release"

func cancel_projectiles() -> void:
	for reference: WeakRef in _shots:
		var shot: Node = reference.get_ref()
		if is_instance_valid(shot): shot.cancel()
	_shots.clear()

func _cancel_attacks() -> void:
	super._cancel_attacks()
	cancel_projectiles()

func _exit_tree() -> void:
	cancel_projectiles()
