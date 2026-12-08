class_name SpectralSpiderArena
extends Node2D

signal encounter_finished
@export var boss_scene: PackedScene
@export var combat_width: float = 2304.0
@export var exit_corridor_width: float = 512.0
@export var camera_follow_speed: float = 5.0
@export_file("*.tscn") var exit_destination: String = "res://scenes/ui/main_menu.tscn"
@export var exit_objective: String = "Continúa hasta la salida"
@onready var camera: Camera2D = $Camera2D
@onready var enemies: Node2D = $Enemies
@onready var projectiles: Node2D = $Projectiles
@onready var title: Label = $Title/Text
var boss: DeliveryBoss
var player: Elizabeth
var active: bool = false
var completed: bool = false
var _shake: float = 0.0

func start(hero: Elizabeth) -> void:
	if active: return
	player = hero
	active = true
	_focus()
	player.stop_for_presentation()
	boss = boss_scene.instantiate() as DeliveryBoss
	boss.position = $BossSpawn.position
	boss.horizontal_limits = Vector2(192,combat_width-192)
	add_child(boss)
	boss.ground_impact.connect(func(_point: Vector2): _on_landing())
	boss.combat_started.connect(_on_combat_started)
	boss.died.connect(func(): title.hide())
	boss.defeat_finished.connect(_on_finished)
	boss.begin(player)
	$Exit.enabled = false
	$Exit.destination_scene_path = exit_destination
	$Dust.hide()
	title.text = "Reina Araña"
	title.show()

func _focus() -> void:
	camera.limit_left = int(global_position.x)
	camera.limit_right = int(global_position.x+combat_width)
	camera.limit_top = int(global_position.y)
	camera.limit_bottom = int(global_position.y+720)
	camera.enabled = true
	camera.make_current()
	camera.reset_smoothing()

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player): return
	if active and player.dead:
		stop()
		return
	var width: float = combat_width + (exit_corridor_width if completed else 0.0)
	var target_x: float = to_local(player.global_position).x
	if active and is_instance_valid(boss): target_x += clampf((boss.global_position.x-player.global_position.x)*0.5,-280,280)
	camera.position.x = lerpf(camera.position.x,clampf(target_x,640,width-640),1.0-exp(-camera_follow_speed*delta))
	_shake = maxf(0,_shake-delta)
	camera.offset = Vector2(sin(_shake*83),cos(_shake*71))*_shake*12
	if player.global_position.y > global_position.y+1050:
		player.respawn_at($Arrival.global_position,player.current_hearts,player.current_healing_charges)

func _on_combat_started() -> void:
	player.controls_enabled = true
	title.hide()

func _on_landing() -> void:
	_shake = 0.25
	$Dust.global_position = boss.global_position
	$Dust.show()
	$Dust.play(&"dust")

func is_departing() -> bool:
	return $Exit.transitioning

func _on_finished() -> void:
	active = false
	completed = true
	$Terrain/RightWall/Collision.set_deferred("disabled",true)
	camera.limit_right = int(global_position.x+combat_width+exit_corridor_width)
	$Exit.enabled = true
	title.hide()
	encounter_finished.emit()

func stop() -> void:
	active = false
	if is_instance_valid(boss): boss.cancel_attacks()
	for container: Node in [enemies,projectiles]:
		for child: Node in container.get_children(): child.queue_free()
	_shake = 0
	camera.offset = Vector2.ZERO
	title.hide()
	$Exit.enabled = false
