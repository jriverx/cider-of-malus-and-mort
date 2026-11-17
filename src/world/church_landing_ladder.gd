@tool
extends QuarryLadder
## Finish the climb onto a checked landing, leaving the shaft open for descent.
@export_node_path("Marker2D") var top_landing_path: NodePath = ^"TopLanding"
@export_range(0.1, 0.6, 0.01) var dismount_duration: float = 0.28
@export_range(0, 16, 1) var step_height: float = 8.0
var _exiting: Elizabeth
var _start := Vector2.ZERO
var _destination := Vector2.ZERO
var _elapsed: float = 0.0
var _was_processing: bool = true

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint(): return
	if is_instance_valid(_exiting):
		_step_exit(delta)
		return
	super._physics_process(delta)
	if not unlocked: return
	var landing := get_node_or_null(top_landing_path) as Marker2D
	if landing == null: return
	for body: Node2D in get_overlapping_bodies():
		var hero := body as Elizabeth
		if hero == null or hero.active_ladder != self or hero.dead or not hero.controls_enabled: continue
		if Input.is_action_pressed(hero.down_action): continue
		var limits := climbing_limits(hero.standing_collision.get_rect().size.y)
		if hero.global_position.y > limits.x + 0.5: continue
		var ray := PhysicsRayQueryParameters2D.create(landing.global_position - Vector2(0, 8), landing.global_position + Vector2(0, 16), 1, [hero.get_rid()])
		var floor_hit := get_world_2d().direct_space_state.intersect_ray(ray)
		if floor_hit.is_empty() or floor_hit.normal.y > -0.7: continue
		var destination := Vector2(landing.global_position.x, floor_hit.position.y - 0.5)
		if hero.test_move(hero.global_transform, destination - hero.global_position): continue
		_exiting = hero
		_start = hero.global_position
		_destination = destination
		_elapsed = 0.0
		_was_processing = hero.is_physics_processing()
		hero._leave_ladder()
		hero._jump_buffer = 0.0
		hero.set_physics_process(false)
		return

func _step_exit(delta: float) -> void:
	if _exiting.dead or not _exiting.controls_enabled or _exiting.is_stunned() or _exiting._is_hurt():
		_finish_exit(false)
		return
	_elapsed += delta
	var phase := clampf(_elapsed / dismount_duration, 0.0, 1.0)
	var point := _start.lerp(_destination, smoothstep(0.0, 1.0, phase))
	point.y -= sin(phase * PI) * step_height
	var collision := _exiting.move_and_collide(point - _exiting.global_position)
	if phase > 0.35:
		_exiting._set_facing(1 if _destination.x > _start.x else -1)
		_exiting._show_one_shot_pose(&"land")
	if collision != null or phase >= 1.0: _finish_exit(true)

func _finish_exit(show_idle: bool) -> void:
	if is_instance_valid(_exiting):
		_exiting.set_physics_process(_was_processing)
		_exiting.velocity = Vector2.ZERO
		if show_idle: _exiting._show_static(&"idle")
	_exiting = null

func _exit_tree() -> void:
	_finish_exit(false)
	super._exit_tree()
