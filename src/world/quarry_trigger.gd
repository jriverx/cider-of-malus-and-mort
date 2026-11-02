class_name QuarryTrigger
extends Area2D

signal triggered(trigger: QuarryTrigger, player: Elizabeth)
@export_enum("Guardado","Pensamiento","Apoyo seguro","Abismo","Arena") var kind: int = 0
@export var trigger_id: StringName
@export_multiline var text: String = ""
@export var once: bool = true
@export var on_reentry: bool = false
@export var requires_ground: bool = true
@export_node_path("Marker2D") var marker_path: NodePath
var activated: bool = false
var _inside: bool = false

func _physics_process(_delta: float) -> void:
	if once and activated: return
	var inside: bool = false
	for body: Node2D in get_overlapping_bodies():
		if not body is Elizabeth or body.dead or not body.controls_enabled: continue
		if requires_ground and not body.is_on_floor(): continue
		inside = true
		if on_reentry and _inside: continue
		activated = true
		triggered.emit(self,body)
	_inside = inside
