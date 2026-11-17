extends EdenEnemy

@export_group("Dripping")
@export var hazard_scene: PackedScene
@export var drip_interval: float = 2.0
@export var charge_duration: float = 0.65
@export var release_duration: float = 0.1875
@export var puddle_duration: float = 2.0
var _drip_elapsed: float = 0.0
var _released: bool = false
var _hazards: Array[Node] = []
var _puddle: Node2D
@onready var mouth: Marker2D = $Presentation/Facing/Mouth

func _tick_species(delta: float) -> void:
	velocity.x = 0.0
	_drip_elapsed += delta
	match state:
		&"idle":
			var exposure: float = 0.0
			for frame: int in art.sprite_frames.get_frame_count(&"release"):
				exposure += art.sprite_frames.get_frame_duration(&"release", frame)
			var release_delay := release_duration * art.sprite_frames.get_frame_duration(&"release", 0) / maxf(exposure, 1.0)
			if _drip_elapsed >= maxf(0.0, drip_interval - charge_duration - release_delay):
				_enter(&"prepare")
				_play(&"prepare", charge_duration)
		&"prepare":
			if state_elapsed >= charge_duration:
				_enter(&"release")
				_play(&"release", release_duration)
				_released = false
		&"release":
			if not _released and art.frame >= 1:
				_released = true
				_drip_elapsed = maxf(0.0, _drip_elapsed - drip_interval)
				# Delay the tree mutation, but recheck ownership before creation.
				_release_drop.call_deferred(mouth.global_position)
			if state_elapsed >= release_duration:
				_enter(&"idle")

func _release_drop(point: Vector2) -> void:
	if dead or _suspended or not is_inside_tree() or hazard_scene == null or (is_instance_valid(_player) and _player.dead): return
	var drop := hazard_scene.instantiate() as Node2D
	drop.set("source", self)
	drop.set("cleanup_y", cleanup_y)
	_hazard_container().add_child(drop)
	drop.global_position = point
	for index: int in range(_hazards.size() - 1, -1, -1):
		if not is_instance_valid(_hazards[index]): _hazards.remove_at(index)
	_hazards.append(drop)

func _hazard_container() -> Node:
	var level: Node = get_parent()
	while level != null:
		if level.has_node("Projectiles"): return level.get_node("Projectiles")
		level = level.get_parent()
	return get_parent()

func settle_drop(point: Vector2) -> void:
	if dead or _suspended: return
	if is_instance_valid(_puddle):
		_puddle.call("refresh", puddle_duration)
		return
	_puddle = hazard_scene.instantiate() as Node2D
	_puddle.set("source", self)
	_puddle.set("cleanup_y", cleanup_y)
	_hazard_container().add_child(_puddle)
	_puddle.global_position = point
	_puddle.call("become_puddle", puddle_duration)
	_hazards.append(_puddle)

func _cancel_attacks() -> void:
	super._cancel_attacks()
	for hazard: Node in _hazards:
		if is_instance_valid(hazard): hazard.call("cancel")
	_hazards.clear()
	_puddle = null

func _exit_tree() -> void:
	for hazard: Node in _hazards:
		if is_instance_valid(hazard): hazard.call("cancel")

func _committed() -> bool:
	return state == &"release"
