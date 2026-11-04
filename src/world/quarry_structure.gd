@tool
class_name QuarryStructure
extends StaticBody2D

signal broken(progress_key: StringName)
@export var progress_key: StringName
@export_enum("Impacto","Peso") var break_mode: int = 0
@export_range(0.05,2,0.05) var collapse_delay: float = 0.35
@onready var collision: CollisionShape2D = $Collision
@onready var art: Node2D = $Art
@onready var timeline: AnimationPlayer = $AnimationPlayer
var destroyed: bool = false
var _armed: bool = false
var _remaining: float = 0

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or destroyed or break_mode != 1: return
	if not _armed:
		var hero := get_tree().get_first_node_in_group("player") as Elizabeth
		if not is_instance_valid(hero) or not hero.controls_enabled or hero.dead or not hero.is_on_floor(): return
		for i: int in hero.get_slide_collision_count():
			if hero.get_slide_collision(i).get_collider() == self:
				_armed = true
				_remaining = collapse_delay
				if timeline.has_animation(&"strain"): timeline.play(&"strain")
				break
	else:
		_remaining -= delta
		if _remaining <= 0: fracture()

func receive_ground_pound(_origin: Vector2, _damage: int = 2) -> bool:
	if destroyed: return false
	fracture()
	return true

func fracture() -> void:
	if destroyed: return
	GameAudio.play_effect(&"stone_break", self)
	destroyed = true
	collision.set_deferred("disabled",true)
	timeline.play(&"break")
	broken.emit(progress_key)

func set_destroyed(value: bool) -> void:
	destroyed = value
	collision.set_deferred("disabled",value)
	art.visible = not value
	_armed = false
