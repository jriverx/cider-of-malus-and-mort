class_name BlemioWarriorWave
extends StatueShockwave

var _cancelled: bool = false
var _start: Vector2

func prepare(source: Node2D, heading: int, hit_players: Dictionary, start: Vector2) -> void:
	_source = source
	direction = heading
	_hit_players = hit_players
	_start = start

func spawn_in(container: Node2D) -> void:
	if _cancelled or not is_instance_valid(container) or not is_instance_valid(_source) or _source.is_queued_for_deletion() or not _source.can_deal_contact_damage():
		queue_free()
		return
	container.add_child(self)
	global_position = _start
	launch(_source, direction, _hit_players)

func _physics_process(delta: float) -> void:
	if not active: return
	if EncounterLimit.is_path_protected(self,global_position,global_position+Vector2(direction*speed*delta,0)):
		cancel()
		return
	if not is_instance_valid(_source) or not _source.can_deal_contact_damage():
		cancel()
		return
	# Keep the reused low wave reliable even with a longer physics tick.
	var steps: int = maxi(1, ceili(delta * 60))
	for index: int in steps:
		super._physics_process(delta / steps)
		if not active: break

func cancel() -> void:
	_cancelled = true
	active = false
	collision_mask = 0
	if is_inside_tree(): queue_free()
