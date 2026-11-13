class_name ChurchGhost
extends Node2D

signal conversation_completed
@export_multiline var messages: Array[String] = []
@onready var art: AnimatedSprite2D = $Visual/Art
@onready var dialogue: PanelContainer = $Dialogue/Panel
@onready var text: Label = $Dialogue/Panel/Text
var talking: bool = false
var _index: int = 0
var _hero: Elizabeth
var _clock: float = 0

func _ready() -> void:
	dialogue.hide()
	ControlScheme.device_changed.connect(_refresh_text)

func begin(hero: Elizabeth) -> void:
	if messages.is_empty() or not hero.begin_dialogue(self): return
	_hero = hero
	_index = 0
	talking = true
	show()
	art.play(&"idle")
	dialogue.show()
	_refresh_text()

func advance() -> void:
	if not talking: return
	_index += 1
	if _index >= messages.size():
		talking = false
		dialogue.hide()
		_hero.end_dialogue(self)
		conversation_completed.emit()
	else: _refresh_text()

func depart() -> void:
	art.play(&"depart")
	await art.animation_finished
	hide()

func _refresh_text() -> void:
	if talking: text.text = ControlScheme.format_text(messages[_index])

func _physics_process(delta: float) -> void:
	_clock += delta
	$Visual.position.y = sin(_clock * 2) * 3
	if is_instance_valid(_hero): art.flip_h = _hero.global_position.x > global_position.x

func _exit_tree() -> void:
	if is_instance_valid(_hero): _hero.end_dialogue(self)
