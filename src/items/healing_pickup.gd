class_name HealingPickup
extends CharacterBody2D

@export_range(1, 20, 1) var charges: int = 1
@export_range(1, 5000, 1) var gravity: float = 1450.0
@export_range(0, 500, 1) var initial_pop: float = 110.0
@export var cleanup_y: float = 1800.0
@onready var detector: Area2D = $Detector


func _ready() -> void:
	velocity.y = -initial_pop


func _physics_process(delta: float) -> void:
	velocity.y = minf(950.0, velocity.y + gravity * delta)
	move_and_slide()
	for candidate: Node2D in detector.get_overlapping_bodies():
		if candidate is Elizabeth and candidate.restore_healing_charges(charges):
			queue_free()
			return
	if global_position.y > cleanup_y:
		queue_free()
