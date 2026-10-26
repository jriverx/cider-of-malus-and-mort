class_name ExtrasMenu
extends Control

signal back_requested
@export var catalog: ExtrasCatalog
@export var card_scene: PackedScene
@onready var catalog_panel: Control = $Catalog
@onready var grid: GridContainer = $Catalog/Margin/List/Scroll/Grid
@onready var viewer: DocumentViewer = $DocumentViewer
@onready var back_button: Button = $Catalog/Margin/List/Back
var _selected: int = 0

func _ready() -> void:
	back_button.pressed.connect(func(): back_requested.emit())
	viewer.back_requested.connect(_back_to_catalog)
	if catalog != null:
		for index: int in catalog.documents.size():
			var card := card_scene.instantiate() as ExtrasCard
			grid.add_child(card)
			card.setup(catalog.documents[index])
			card.pressed.connect(_open_document.bind(index))
	_configure_focus()
	focus_first.call_deferred()

func _configure_focus() -> void:
	var cards: Array[Node] = grid.get_children()
	for i: int in cards.size():
		var card: Control = cards[i]
		card.focus_neighbor_left = card.get_path_to(cards[i-1] if i % 2 == 1 else card)
		card.focus_neighbor_right = card.get_path_to(cards[i+1] if i % 2 == 0 and i+1 < cards.size() else card)
		card.focus_neighbor_top = card.get_path_to(cards[i-2] if i >= 2 else back_button)
		card.focus_neighbor_bottom = card.get_path_to(cards[i+2] if i+2 < cards.size() else back_button)
		card.focus_next = card.get_path_to(cards[i+1] if i+1 < cards.size() else back_button)
		card.focus_previous = card.get_path_to(cards[i-1] if i>0 else back_button)
	if not cards.is_empty():
		back_button.focus_next = back_button.get_path_to(cards[0])
		back_button.focus_previous = back_button.get_path_to(cards[-1])
		back_button.focus_neighbor_top = back_button.get_path_to(cards[-1])
		back_button.focus_neighbor_bottom = back_button.get_path_to(cards[0])

func focus_first() -> void:
	if grid.get_child_count() > 0: (grid.get_child(_selected) as Button).grab_focus()
	else: back_button.grab_focus()

func _open_document(index: int) -> void:
	_selected = index
	catalog_panel.hide()
	viewer.open_document(catalog.documents[index])

func _back_to_catalog() -> void:
	viewer.close_document()
	catalog_panel.show()
	focus_first()

func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_action_pressed("ui_cancel") or event.is_echo(): return
	get_viewport().set_input_as_handled()
	if viewer.visible: _back_to_catalog()
	else: back_requested.emit()
