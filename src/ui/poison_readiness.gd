extends Control
## The painted icon fills as the spell recharges; it never consumes input.
@onready var hero: Node = get_parent().get_parent().get_node_or_null("Elizabeth")
@onready var icon: TextureProgressBar = $Icon
var available: bool = true
var fraction: float = 1.0
var _pulse: float = 0.0

func _process(delta: float) -> void:
	visible = is_instance_valid(hero) and hero.can_poison and not hero.dead
	if not visible: return
	_pulse += delta
	available = hero.venom.remaining <= 0.0 and not hero.venom.active
	fraction = 1.0 - clampf(hero.venom.remaining / maxf(hero.venom.cooldown, 0.01), 0.0, 1.0)
	icon.value = fraction * 100.0
	modulate.a = 1.0 if available else 0.6 + 0.15 * (0.5 + 0.5 * cos(_pulse * TAU * 1.25))
