class_name ForestWater
extends Area2D

@export var water_size: Vector2 = Vector2(1056, 208)
@onready var splash_art: AnimatedSprite2D = $Splash
@onready var ripple_art: AnimatedSprite2D = $Ripples
var _player: Elizabeth
var _surface_time: float = 0.0

func _process(delta: float) -> void:
	_surface_time += delta
	var surface_material: ShaderMaterial = $Surface.material as ShaderMaterial
	if surface_material != null: surface_material.set_shader_parameter("phase", _surface_time)

func _ready() -> void:
	body_entered.connect(func(body: Node2D):
		if body is Elizabeth: _player = body)
	body_exited.connect(func(body: Node2D):
		if body == _player:
			if is_inside_tree() and body.is_inside_tree() and not body.dead and body.water == self:
				body.leave_water()
			_player = null)
	splash_art.animation_finished.connect(splash_art.hide)
	ripple_art.hide()

func water_bounds() -> Rect2:
	return Rect2(global_position, water_size)

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_player) or _player.dead:
		ripple_art.hide()
		return
	if _player.water != self and _player.velocity.y >= 0 and _player.global_position.y > global_position.y + 8:
		if _player.enter_water(self): splash(_player.global_position.x)
	ripple_art.visible = _player.water == self
	if ripple_art.visible:
		ripple_art.position = Vector2(_player.global_position.x - global_position.x, 0)
		if not ripple_art.is_playing(): ripple_art.play(&"ripples")

func splash(world_x: float) -> void:
	splash_art.position = Vector2(clampf(world_x - global_position.x, 0, water_size.x), 0)
	splash_art.show()
	splash_art.stop()
	splash_art.play(&"splash")
