extends Node
## Music owns separate voices and crossfades; it never steals a gameplay voice.
@export var exploration_music: AudioStream
@export var underground_music: AudioStream
@export var battle_music: AudioStream
@export_range(-40, 0, 0.1) var music_volume_db: float = -13.0
## Measured trims keep the different recordings at the same background level.
@export_range(-12, 12, 0.1) var exploration_trim_db: float = 0.0
@export_range(-12, 12, 0.1) var underground_trim_db: float = 0.0
@export_range(-12, 12, 0.1) var battle_trim_db: float = 0.0
@export_range(0.1, 3.0, 0.1) var crossfade_duration: float = 1.2
@onready var _a: AudioStreamPlayer = $A
@onready var _b: AudioStreamPlayer = $B
var _current: AudioStreamPlayer
var _selected: AudioStream
var _fade: Tween
var _tutorial_music: bool = false

func _ready() -> void:
	PlayerGuide.lesson_opened.connect(_on_lesson_opened)
	PlayerGuide.lesson_closed.connect(_on_lesson_closed)
	SceneFlow.loading_started.connect(_on_loading)
	for node: Node in get_parent().find_children("*", "", true, false):
		if node is LoreReader:
			node.reading_opened.connect(_on_reading_opened)
			node.closed.connect(_on_reading_closed)

func _on_reading_opened() -> void:
	_process(0.0)
	_set_tutorial_music(true)

func _on_reading_closed() -> void:
	_set_tutorial_music(false)

func _on_lesson_opened(_id: StringName) -> void:
	# A lesson can open before this node's first process frame.
	_process(0.0)
	_set_tutorial_music(true)

func _on_lesson_closed(_id: StringName) -> void:
	_set_tutorial_music(false)

func _on_loading(_path: String) -> void:
	_set_tutorial_music(false)

func _set_tutorial_music(enabled: bool) -> void:
	_tutorial_music = enabled
	for voice: AudioStreamPlayer in [_a, _b]:
		voice.process_mode = Node.PROCESS_MODE_ALWAYS if enabled else Node.PROCESS_MODE_INHERIT
		if enabled: voice.stream_paused = false
	if is_instance_valid(_fade):
		_fade.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS if enabled else Tween.TWEEN_PAUSE_BOUND)

func _process(_delta: float) -> void:
	var level: Node = get_parent()
	var desired: AudioStream = exploration_music
	var arena: Node
	if level.get("quest") != null:
		if level.quest.sector != &"forest": desired = underground_music
		arena = level.royal.arena
	else: arena = level.get("arena")
	if is_instance_valid(arena) and not arena.completed and (arena.active or arena.get("presenting") == true): desired = battle_music
	if desired != null and desired != _selected: _crossfade(desired)

func _crossfade(stream: AudioStream) -> void:
	if is_instance_valid(_fade): _fade.kill()
	_selected = stream
	var previous: AudioStreamPlayer = _current
	# Finish interrupted fades without leaving a second voice running.
	for voice: AudioStreamPlayer in [_a, _b]:
		if voice != previous: voice.stop()
	if stream == null:
		_current = null
		if previous == null: return
		_fade = create_tween()
		if _tutorial_music: _fade.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_fade.tween_property(previous, "volume_linear", 0.0, crossfade_duration)
		_fade.tween_callback(previous.stop)
		return
	_current = _b if _current == _a else _a
	_current.stop()
	_current.stream = stream
	var trim: float = battle_trim_db if stream == battle_music else (underground_trim_db if stream == underground_music else exploration_trim_db)
	var target_db: float = music_volume_db + trim
	_current.volume_linear = 0.0 if previous != null else db_to_linear(target_db)
	_current.play()
	if previous == null: return
	_fade = create_tween().set_parallel(true)
	if _tutorial_music: _fade.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_fade.tween_property(_current, "volume_linear", db_to_linear(target_db), crossfade_duration)
	_fade.tween_property(previous, "volume_linear", 0.0, crossfade_duration)
	_fade.chain().tween_callback(previous.stop)

func _exit_tree() -> void:
	_a.stop()
	_b.stop()
