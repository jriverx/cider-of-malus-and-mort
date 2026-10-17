extends Node2D
## Controles de diagnóstico exclusivos de esta pantalla técnica.

@onready var elizabeth: Elizabeth = $Elizabeth
@onready var status: Label = $Interface/Status
@onready var hearts: HeartHUD = $Interface/HeartHUD


func _ready() -> void:
	elizabeth.health_changed.connect(hearts.set_health)
	hearts.set_health(elizabeth.current_health, elizabeth.maximum_health)

func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("preview_damage"):
		elizabeth.take_damage(1)
	if Input.is_action_just_pressed("preview_reset") or elizabeth.position.y > 1100:
		elizabeth.reset_to_spawn()
	status.text = "Estado: %s    ·    Dash aéreo: %d / %d" % [elizabeth.art.animation, elizabeth.air_dashes_used, elizabeth.maximum_air_dashes]
