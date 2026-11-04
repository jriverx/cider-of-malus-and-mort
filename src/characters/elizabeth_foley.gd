extends Node

signal sound_played(event: StringName, stream: AudioStream)

@export var death_sounds: Array[AudioStream] = []
## Playback gains preserve the supplied files without changing their samples.
@export var death_gain_db := PackedFloat32Array([-8.0])
@export_range(0, 0.3, 0.01) var sword_start_offset: float = 0.12
@export_enum("grass", "stone", "wood") var surface_material: String = "grass"
@export_range(-12, 0, 0.5) var footstep_gain_db: float = -3.0
@onready var hero: Elizabeth = get_parent() as Elizabeth
@onready var death: AudioStreamPlayer = $Death
@onready var ladder: AudioStreamPlayer = $Ladder
@onready var steps: AudioStreamPlayer = $Steps
@onready var _splash_gain_db: float = $Splash.volume_db
var _grounded: bool = true
var _air_time: float = 0.0
var _last_death: int = -1
var _step: int = 0

func _ready() -> void:
	await hero.ready
	hero.jumped.connect(_on_jump)
	hero.dashed.connect(_on_dash)
	hero.sword_swung.connect(_on_sword)
	hero.damage_received.connect(_on_damage)
	hero.healing_started.connect(_on_healing_started)
	hero.healing_finished.connect(_on_healing_finished)
	hero.healing_charge_received.connect(_on_heart)
	hero.heart_capacity_increased.connect(_on_heart)
	hero.died.connect(_on_death)
	hero.respawned.connect(_on_respawn)
	hero.ground_pound.impacted.connect(_on_vertical_impact)
	hero.venom.released.connect(_on_poison)
	hero.art.frame_changed.connect(_on_frame)
	hero.water_entered.connect(_on_water_entered)
	hero.water_left.connect(_on_water_left)
	SceneFlow.defeat_shown.connect(_on_defeat_screen)
	SceneFlow.loading_started.connect(_on_loading)

func _physics_process(delta: float) -> void:
	var climbing: bool = hero.controls_enabled and not hero.dead and not hero.is_stunned() and hero.active_ladder != null and absf(hero.actual_motion.y) > hero.movement_threshold and hero.art.animation == &"climb"
	if climbing and not ladder.playing:
		_play(ladder, &"ladder")
	elif not climbing and ladder.playing:
		ladder.stop()
	var grounded: bool = hero.is_on_floor()
	if not hero.controls_enabled or hero.dead or hero.is_swimming():
		_air_time = 0
	elif not grounded and absf(hero.actual_motion.y) > 40:
		_air_time += delta
	if grounded and not _grounded and _air_time > 0.12 and not hero.ground_pound.is_active():
		_play($Landing, &"landing")
	if grounded: _air_time = 0
	_grounded = grounded

func _on_jump() -> void:
	if not hero.dead: _play($Jump, &"jump")

func _on_dash() -> void:
	if not hero.dead: _play($Dash, &"dash")

func _on_sword() -> void:
	if not hero.dead: _play($Sword, &"sword", sword_start_offset)

func _on_damage(_damage: int) -> void:
	# The final accepted hit keeps its impact alongside the death voice.
	$Healing.stop()
	_play($Damage, &"damage")

func _on_vertical_impact(_point: Vector2) -> void:
	if not hero.dead: _play($VerticalAttack, &"vertical_attack")

func _on_poison() -> void:
	if not hero.dead: _play($Poison, &"poison")

func _on_healing_started() -> void:
	_play($Healing, &"healing")

func _on_healing_finished(completed: bool) -> void:
	# A completed heal may finish its natural tail; an interruption cancels it.
	if not completed: $Healing.stop()

func _on_heart(_count: int) -> void:
	if not hero.dead: _play($Heart, &"heart")

func _on_water_entered() -> void:
	$Splash.volume_db = _splash_gain_db
	_play($Splash, &"splash")

func _on_water_left() -> void:
	$Splash.volume_db = _splash_gain_db
	_play($Splash, &"splash")

func _on_frame() -> void:
	if hero.dead or (not hero.controls_enabled and is_zero_approx(hero._presentation_walk_speed)): return
	if hero.art.animation in [&"run", &"crawl"] and hero.art.frame in [0, 4] and hero.is_on_floor() and hero.active_ladder == null and not hero.is_swimming() and absf(hero.actual_motion.x) > 5:
		var count: int = 4 if surface_material == "grass" else 3
		var id := StringName("%s_%d" % [surface_material, _step % count])
		if not GameAudio.EFFECTS.has(id): return
		steps.stream = GameAudio.EFFECTS[id][0]
		steps.volume_db = float(GameAudio.EFFECTS[id][1]) + footstep_gain_db - (7.0 if hero.art.animation == &"crawl" else 0.0)
		_play(steps, &"step")
		_step += 1
	elif hero.art.animation == &"swim" and hero.art.frame in [0, 4] and hero.is_swimming() and absf(hero.actual_motion.x) > 5:
		_play($Strokes, &"stroke")

func _on_death() -> void:
	_stop_all()
	if death_sounds.is_empty(): return
	var index: int = randi_range(0, death_sounds.size() - 1)
	if death_sounds.size() > 1 and index == _last_death:
		index = (index + 1) % death_sounds.size()
	_last_death = index
	death.stream = death_sounds[index]
	if index < death_gain_db.size(): death.volume_db = death_gain_db[index]
	_play(death, &"death")

func _on_defeat_screen() -> void:
	if not hero.dead: return
	# Finish the supplied death sound under the loss menu. An ordinary Escape
	# pause still pauses it while the defeat animation is playing.
	death.process_mode = Node.PROCESS_MODE_ALWAYS
	death.stream_paused = false
	$Damage.process_mode = Node.PROCESS_MODE_ALWAYS
	$Damage.stream_paused = false

func _on_loading(_path: String) -> void:
	_stop_all()

func _on_respawn() -> void:
	_stop_all()
	death.process_mode = Node.PROCESS_MODE_INHERIT
	$Damage.process_mode = Node.PROCESS_MODE_INHERIT
	_grounded = true
	_air_time = 0
	_step = 0

func _stop_all() -> void:
	for child: Node in get_children():
		if child is AudioStreamPlayer: child.stop()

func _play(output: AudioStreamPlayer, event: StringName, from_position: float = 0) -> void:
	if output.stream == null or not output.is_inside_tree(): return
	output.play(from_position)
	sound_played.emit(event, output.stream)
