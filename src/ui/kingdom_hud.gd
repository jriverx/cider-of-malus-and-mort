extends "res://src/ui/base/burrow_hud.gd"
var zone_label: Label
var inventory: Label
func _ready() -> void:
	super._ready()
	inventory = %Inventory
	zone_label = %ZoneTitle

func _process(delta: float) -> void:
	super._process(delta)
	refresh_progress()

func refresh_progress() -> void:
	if world == null: return
	objective.text = world.run.objective()
	zone_label.text = String(world.layout.title).to_upper()
	if world.run.completed: objective.text = "El reino vuelve a respirar"
	elif world.zone_id == "sanctuary": objective.text = "Libera al Señor Ratón"
	elif world.zone_id == "statues": objective.text = "Vence a los tres guardianes"
	elif world.zone_id == "king": objective.text = "Libera al Rey Conejo"
	hearts_display.hearts = world.hearts
	hearts_display.max_hearts = world.run.max_hearts
	hearts_display.queue_redraw()
	inventory.text = ("Espada templada" if world.run.upgraded else ("Espada del Ratón" if world.run.sword else "Sin espada")) + ("  ·  Llave real" if world.run.key else "")
	map_panel.visible = _show_map and not world.layout.arena
