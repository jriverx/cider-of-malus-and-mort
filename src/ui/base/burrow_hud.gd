extends CanvasLayer
## Interfaz discreta: avisos contextuales, nunca instrucciones sobre el terreno.
const UI = preload("res://src/ui/ui_theme.gd")
const MAP = preload("res://src/ui/kingdom_minimap.gd")

const HeartRow = preload("res://src/ui/heart_row.gd")

var world: Node2D
var root: Control
var objective: Label
var hearts_display: Control
var stamina_bar: ProgressBar
var stamina_label: Label
var prompt: Label
var tiplabel: Label
var tip_panel: PanelContainer
var minimap: Control
var map_panel: PanelContainer
var _notice := ""
var _notice_remaining := 0.0
var _show_map := true


func _ready() -> void:
	for property in ["root","objective","hearts_display","stamina_bar","stamina_label","prompt","tiplabel","tip_panel","minimap","map_panel"]:
		set(property, get_node("%"+property.to_pascal_case()))
	for control in root.find_children("*","Control",true,false): control.mouse_filter = Control.MOUSE_FILTER_IGNORE

func setup(level: Node2D) -> void:
	world = level
	if is_instance_valid(minimap):
		minimap.world = level


func set_minimap_visible(value: bool) -> void:
	_show_map = value
	if is_instance_valid(map_panel):
		map_panel.visible = value


func show_notice(text: String, duration: float = 4.0) -> void:
	_notice = text
	_notice_remaining = duration


func _process(delta: float) -> void:
	if not is_instance_valid(world) or not is_instance_valid(world.player):
		return
	_notice_remaining = maxf(0.0, _notice_remaining - delta)
	var heart_count: int = clampi(int(world.hearts), 0, 3)
	if hearts_display.hearts != heart_count:
		hearts_display.hearts = heart_count
		hearts_display.queue_redraw()
	stamina_bar.value = world.player.stamina
	stamina_label.text = "RECUPERANDO" if world.player.exhausted else "ENERGÍA"
	var tutorial_active: bool = world.tip_remaining > 0 and not String(world.current_tip).is_empty()
	# Un tip del tutorial tiene prioridad; no apilar avisos mientras se aprende.
	tiplabel.text = String(world.current_tip) if tutorial_active else (_notice if _notice_remaining > 0 else "")
	tip_panel.visible = not tiplabel.text.is_empty()
	prompt.text = world.interaction_hint()
	UI.anchor_rect(prompt, Control.PRESET_CENTER_BOTTOM, Rect2(-278, -145 if tip_panel.visible else -76, 556, 28))
	if map_panel.visible:
		minimap.queue_redraw()


