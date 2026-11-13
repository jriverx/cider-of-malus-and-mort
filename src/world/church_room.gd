@tool
class_name ChurchRoom
extends RoomLightZone
## Authored rooms share the lighting circuit; their candles are painted sprites.
@export var room_title: String = ""
@export_enum("Exterior", "Nave", "Catacumba", "Casa", "Abside") var theme: int = 1
@export var camera_bounds := Rect2()
@export var interior_inset := Vector4(20, 64, 20, 64)
@export_range(0, 0.7, 0.01) var ambient_shadow: float = 0.0
@export var manual_light_enabled: bool = true
@export_range(2, 12, 0.5) var darkness_duration: float = 4.0
var darkness_remaining: float = 0.0
var _encounter_tween: Tween

func contains_actor(actor: Node2D) -> bool:
	# Test the torso, so feet on an upper floor never select the room below it.
	return enabled and is_visible_in_tree() and Rect2(Vector2.ZERO, room_size - Vector2(0, 64)).has_point(to_local(actor.global_position + Vector2(0, -64)))

func set_encounter_light(value: bool, immediate: bool = false) -> void:
	if is_instance_valid(_encounter_tween): _encounter_tween.kill()
	var target: float = 0.08 if value else 0.43
	if immediate: ambient_shadow = target
	else:
		_encounter_tween = create_tween()
		_encounter_tween.tween_property(self, "ambient_shadow", target, 0.65)

func can_cast_from(actor: Node2D) -> bool:
	return manual_light_enabled and contains_actor(actor)

func refresh_enemies() -> void:
	super.refresh_enemies()

func toggle() -> bool:
	if not super.toggle(): return false
	darkness_remaining = darkness_duration if not lit else 0.0
	return true

func _update_darkness() -> void:
	if darkness == null: return
	var top_left := Vector2(interior_inset.x, interior_inset.y)
	var bottom_right := room_size - Vector2(interior_inset.z, interior_inset.w)
	darkness.polygon = PackedVector2Array([top_left, Vector2(bottom_right.x, top_left.y), bottom_right, Vector2(top_left.x, bottom_right.y)])
	var amount := maxf(ambient_shadow, darkness_opacity * (1.0 - _brightness) if enabled else 0.0)
	darkness.color = Color(0.025, 0.03, 0.055, amount)

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if Engine.is_editor_hint(): return
	if not lit and manual_light_enabled and enabled:
		darkness_remaining = maxf(0, darkness_remaining - delta)
		if darkness_remaining <= 0: toggle()
	for fixture: Node2D in $Fixtures.get_children():
		fixture.get_node("Unlit").modulate.a = 1.0 - _brightness
		fixture.get_node("Lit").modulate.a = _brightness * (0.96 + 0.04 * sin(_clock * 3.7 + fixture.position.x))

func _draw() -> void:
	# The level uses generated wall sconces, with no diagrammatic preview lamps.
	pass
