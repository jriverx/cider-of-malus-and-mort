extends AudioStreamPlayer2D
## Only the grounded attack roll approaching Elizabeth makes a rolling sound.
@export_range(0.1, 50, 0.1) var minimum_speed: float = 5.0
## Skip the supplied clip's quiet lead-in and tail without changing the file.
@export_range(0, 30, 0.05) var clip_start: float = 1.0
@export_range(0.05, 30, 0.05) var clip_end: float = 2.1
@onready var actor: PillbugEnemy = get_parent() as PillbugEnemy

func _ready() -> void:
	if stream is AudioStreamWAV:
		var loop := stream.duplicate() as AudioStreamWAV
		clip_start = clampf(clip_start, 0.0, maxf(0.0, loop.get_length() - 0.05))
		clip_end = clampf(clip_end, clip_start + 0.05, loop.get_length())
		loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
		loop.loop_begin = roundi(clip_start * loop.mix_rate)
		loop.loop_end = roundi(clip_end * loop.mix_rate)
		stream = loop
	actor.died.connect(stop)
	var heroes: Array[Node] = get_tree().get_nodes_in_group("player")
	var current: Node = ControlScheme.player()
	if current != null and not heroes.has(current): heroes.append(current)
	for hero: Node in heroes:
		hero.died.connect(stop)

func _physics_process(_delta: float) -> void:
	var rolling: bool = not actor.dead and not actor.arena_exiting and actor.is_visible_in_tree() and actor.state == &"roll" and actor.is_on_floor() and absf(actor.actual_motion.x) > minimum_speed and not EncounterLimit.is_recovering_host(actor) and actor._has_player()
	if rolling:
		rolling = (actor._player.global_position.x - actor.global_position.x) * actor.actual_motion.x > 0.0
	if rolling and not playing:
		play(clip_start)
	elif not rolling and playing:
		stop()
