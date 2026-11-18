class_name EdenMechanism
extends Area2D
## A single-use garden mechanism. Its drawing never acts as physical terrain.
signal activated(id: StringName)
@export var progress_key: StringName
@export_enum("Pulsador", "Soporte", "Estatua") var kind: int = 0
@export var requires_relic: bool = false
var completed: bool = false
var empowered: bool = false
@onready var art: Node2D = $Art
@onready var timeline: AnimationPlayer = $AnimationPlayer

func _physics_process(_delta: float) -> void:
	if completed or kind != 0: return
	for actor: Node2D in get_overlapping_bodies():
		if actor is Elizabeth and not actor.dead and actor.controls_enabled and actor.is_on_floor():
			_activate()
			break

func receive_hit(_origin: Vector2, _damage: int = 1) -> bool:
	if completed or kind == 0: return false
	if requires_relic and not empowered:
		GameAudio.play_effect(&"armor", self)
		return false
	_activate()
	return true

func empower() -> bool:
	if completed or empowered: return false
	empowered = true
	art.modulate = Color(1.35, 1.28, 0.86)
	GameAudio.play_effect(&"discovery", self, -4)
	return true

func _activate() -> void:
	completed = true
	GameAudio.play_effect(&"stone_break" if kind == 1 else &"bell_crank_install", self, -3)
	timeline.play(&"activate")
	activated.emit(progress_key)

func restore(value: bool, charged: bool = false) -> void:
	completed = value
	empowered = charged or value
	timeline.stop()
	if value:
		timeline.play(&"activate")
		timeline.seek(timeline.get_animation(&"activate").length, true)
		timeline.pause()
	elif requires_relic:
		art.modulate = Color(1.35, 1.28, 0.86) if empowered else Color(0.25, 0.27, 0.30)
