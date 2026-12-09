class_name GreatBlemioArena
extends Node2D

signal return_requested
signal encounter_finished
signal combat_started
@export var boss_scene: PackedScene
@export var room_size := Vector2(1280,720)
@export var embedded: bool = false
@export var exit_distance: float = 96.0
@onready var camera: Camera2D = $Camera2D
@onready var enemies: Node2D = $Enemies
@onready var pickups: Node2D = $Pickups
@onready var projectiles: Node2D = $Projectiles
@onready var title: Label = $Title/Text
@onready var exit_hint: Node2D = $Exit/Hint
var boss: DeliveryBoss
var player: Elizabeth
var active: bool = false
var completed: bool = false
var _intro_finished: bool = false
var _armed: bool = false

func _ready() -> void:
	if embedded:
		$Background.hide()
		$Terrain/LeftWall/Collision.disabled = true
		$Exit.hide()

func start(hero: Elizabeth) -> void:
	if active: return
	player = hero
	active = true
	completed = false
	_intro_finished = false
	_focus()
	if not embedded: player.respawn_at($Arrival.global_position,4,2)
	$Terrain/LeftWall/Collision.set_deferred("disabled",false)
	player.stop_for_presentation()
	boss = boss_scene.instantiate() as DeliveryBoss
	boss.position = $BossSpawn.position
	add_child(boss)
	boss.combat_started.connect(_on_combat_started)
	boss.defeat_finished.connect(_on_finished)
	boss.died.connect(func(): title.hide())
	boss.begin(player)
	$Exit/Art.hide()
	exit_hint.hide()
	title.show()

func _focus() -> void:
	$Background.show()
	camera.limit_left = int(global_position.x)
	camera.limit_right = int(global_position.x+room_size.x)
	camera.limit_top = int(global_position.y)
	camera.limit_bottom = int(global_position.y+room_size.y)
	camera.enabled = true
	camera.make_current()
	camera.reset_smoothing()

func _on_combat_started() -> void:
	_intro_finished = true
	title.hide()
	player.controls_enabled = true
	combat_started.emit()

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(player): return
	if active and player.dead:
		stop()
		return
	if not Input.is_action_pressed("interact"): _armed = true
	exit_hint.visible = not embedded and completed and not player.dead and player.controls_enabled and player.global_position.distance_to($Exit.global_position) < exit_distance

func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused or not _armed or not exit_hint.visible: return
	if event.is_action_pressed("interact") and not event.is_echo():
		_armed = false
		get_viewport().set_input_as_handled()
		return_requested.emit()

func _on_finished() -> void:
	active = false
	completed = true
	if embedded:
		open_passage()
		var fade := create_tween()
		fade.tween_property(boss,"modulate:a",0.0,0.35)
	else: $Exit/Art.show()
	encounter_finished.emit()

func open_passage() -> void:
	$Terrain/LeftWall/Collision.set_deferred("disabled",true)
	$Terrain/RightWall/Collision.set_deferred("disabled",true)

func restore_completed(hero: Elizabeth) -> void:
	player = hero
	completed = true
	active = false
	_intro_finished = true
	$Background.show()
	open_passage()
	$Exit.hide()

func focus_completed(hero: Elizabeth) -> void:
	player = hero
	_focus()

func world_bounds() -> Rect2:
	return Rect2(global_position-Vector2(0,400),room_size+Vector2(0,800))

func stop() -> void:
	active = false
	if is_instance_valid(boss): boss.cancel_attacks()
	for container: Node in [enemies,projectiles,pickups]:
		for child: Node in container.get_children(): child.queue_free()
	exit_hint.hide()
	title.hide()
	camera.offset = Vector2.ZERO
