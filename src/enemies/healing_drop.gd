class_name HealingDrop
extends Node

signal dropped(pickup: HealingPickup)

@export_range(0, 1, 0.01) var probability: float = 0.35
@export var pickup_scene: PackedScene = preload("res://scenes/items/healing_pickup.tscn")
## Zero randomizes; another value reproduces a loot test.
@export var random_seed: int = 0
var _rng := RandomNumberGenerator.new()
var _spent: bool = false

func _ready() -> void:
	if random_seed == 0: _rng.randomize()
	else: _rng.seed = random_seed
	get_parent().connect("died", _on_defeated)

func roll() -> bool:
	return probability >= 1.0 or _rng.randf() < probability

func _on_defeated() -> void:
	if _spent: return
	_spent = true
	var source: Node2D = get_parent() as Node2D
	if source.get("arena_exiting") == true or source.get("fell_into_void") == true or pickup_scene == null or not roll(): return
	var sector: Node = source.get_parent()
	while sector != null and not sector.has_node("Pickups"):
		sector = sector.get_parent()
	var container: Node = sector.get_node("Pickups") if sector != null else source.get_parent()
	var limit: float = float(source.get("cleanup_y")) if source.get("cleanup_y") != null else source.global_position.y + 600.0
	var pickup: HealingPickup = pickup_scene.instantiate() as HealingPickup
	pickup.cleanup_y = limit
	pickup.appeared.connect(dropped.emit, CONNECT_ONE_SHOT)
	# The queued work belongs to the pickup, not to the dying enemy.
	pickup.spawn_in.call_deferred(container, source.global_position)
