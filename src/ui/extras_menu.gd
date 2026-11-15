class_name ExtrasMenu
extends Control

signal back_requested
@export var catalog: ExtrasCatalog
@onready var layout: Control = $Layout
@onready var landing: Control = $Layout/List/Body/Landing
@onready var concepts: Control = $Layout/List/Body/Concepts
@onready var concept_list: VBoxContainer = $Layout/List/Body/Concepts/Scroll/List
@onready var preview_title: Label = $Layout/List/Body/Concepts/Preview/Title
@onready var preview_image: TextureRect = $Layout/List/Body/Concepts/Preview/Image
@onready var preview_details: Label = $Layout/List/Body/Concepts/Preview/Details
@onready var open_button: Button = $Layout/List/Body/Concepts/Preview/Open
@onready var characters: CharacterGallery = $Layout/List/Body/Characters
@onready var viewer: DocumentViewer = $DocumentViewer
@onready var back_button: Button = $Layout/List/Footer/Controls.get_action_button(&"back")
@onready var breadcrumb: Label = $Layout/List/Header/Breadcrumb
@onready var controls: MenuHints = $Layout/List/Footer/Controls
@onready var art_button: Button = $Layout/List/Body/Landing/Choices/ConceptArt
@onready var assets_button: Button = $Layout/List/Body/Landing/Choices/Assets
var _section: StringName = &"home"
var _selected: int = 0
var _document_buttons: Array[Button] = []

func _ready() -> void:
	art_button.pressed.connect(_show_section.bind(&"concepts"))
	assets_button.pressed.connect(_show_section.bind(&"characters"))
	art_button.focus_entered.connect(_describe.bind(false))
	assets_button.focus_entered.connect(_describe.bind(true))
	art_button.mouse_entered.connect(_describe.bind(false))
	assets_button.mouse_entered.connect(_describe.bind(true))
	controls.action_requested.connect(_footer_action)
	viewer.back_requested.connect(_close_document)
	open_button.pressed.connect(_open_selected)
	ControlScheme.device_changed.connect(_refresh_controls)
	_build_concepts()
	characters.setup(catalog.characters, controls)
	characters.inspect_requested.connect(_open_character)
	_show_section(&"home")

func _describe(asset_view: bool) -> void:
	$Layout/List/Body/Landing/Description/Title.text = "Ver assets" if asset_view else "Arte conceptual"
	$Layout/List/Body/Landing/Description/Text.text = "Observa de cerca los personajes del juego. Todos están disponibles desde el principio." if asset_view else "Descubre los dibujos, documentos y bocetos que dieron forma a Cider."

func _build_concepts() -> void:
	var sections: Array[String] = []
	for document: ExtraDocument in catalog.documents:
		if document.section not in sections: sections.append(document.section)
	for section: String in sections:
		var heading := Label.new()
		heading.text = section.to_upper()
		heading.add_theme_font_size_override("font_size", 16)
		heading.add_theme_color_override("font_color", Color(0.66, 0.61, 0.53))
		heading.custom_minimum_size.y = 34
		concept_list.add_child(heading)
		for i: int in catalog.documents.size():
			var document: ExtraDocument = catalog.documents[i]
			if document.section != section: continue
			var button := Button.new()
			button.text = document.title.trim_prefix("Storyboard de ")
			button.clip_text = true
			button.toggle_mode = true
			button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			button.custom_minimum_size = Vector2(0, 48)
			button.set_meta("document_index", i)
			concept_list.add_child(button)
			button.focus_entered.connect(_preview_document.bind(i))
			button.mouse_entered.connect(_hover_concept.bind(button))
			button.pressed.connect(_open_document.bind(i))
			_document_buttons.append(button)
	for i: int in _document_buttons.size():
		var button: Button = _document_buttons[i]
		button.focus_neighbor_top = button.get_path_to(_document_buttons[i - 1] if i > 0 else button)
		button.focus_neighbor_bottom = button.get_path_to(_document_buttons[i + 1] if i + 1 < _document_buttons.size() else back_button)
		button.focus_neighbor_right = button.get_path_to(open_button)
		button.focus_previous = button.get_path_to(_document_buttons[i - 1] if i > 0 else back_button)
		button.focus_next = button.get_path_to(_document_buttons[i + 1] if i + 1 < _document_buttons.size() else open_button)

func _show_section(section: StringName) -> void:
	_section = section
	landing.visible = section == &"home"
	concepts.visible = section == &"concepts"
	characters.visible = section == &"characters"
	breadcrumb.text = "ARTE CONCEPTUAL" if section == &"concepts" else ("VER ASSETS" if section == &"characters" else "")
	if section != &"characters": characters.release_preview()
	if section != &"concepts": preview_image.texture = null
	if section == &"home":
		art_button.focus_neighbor_bottom = art_button.get_path_to(assets_button)
		art_button.focus_next = art_button.focus_neighbor_bottom
		assets_button.focus_neighbor_top = assets_button.get_path_to(art_button)
		assets_button.focus_neighbor_bottom = assets_button.get_path_to(back_button)
		assets_button.focus_previous = assets_button.focus_neighbor_top
		assets_button.focus_next = assets_button.focus_neighbor_bottom
		back_button.focus_next = back_button.get_path_to(art_button)
		back_button.focus_previous = back_button.get_path_to(assets_button)
		back_button.focus_neighbor_top = back_button.focus_previous
		back_button.focus_neighbor_left = back_button.get_path_to(art_button)
	elif section == &"concepts":
		_preview_document(_selected)
		open_button.focus_next = open_button.get_path_to(back_button)
		open_button.focus_previous = open_button.get_path_to(_document_buttons[-1])
		back_button.focus_next = back_button.get_path_to(_document_buttons[0])
		back_button.focus_previous = back_button.get_path_to(open_button)
		back_button.focus_neighbor_top = back_button.get_path_to(_document_buttons[-1])
		back_button.focus_neighbor_left = back_button.get_path_to(_document_buttons[0])
	_refresh_controls()
	focus_first.call_deferred()

func focus_first() -> void:
	if _section == &"home": art_button.grab_focus()
	elif _section == &"characters": characters.focus_first()
	else:
		for button: Button in _document_buttons:
			if button.get_meta("document_index") == _selected:
				button.grab_focus()
				open_button.focus_neighbor_left = open_button.get_path_to(button)
				break

func _preview_document(index: int) -> void:
	if _section != &"concepts": return
	_selected = index
	for button: Button in _document_buttons:
		button.set_pressed_no_signal(button.get_meta("document_index") == index)
	var document: ExtraDocument = catalog.documents[index]
	preview_title.text = document.title
	preview_image.texture = document.thumbnail
	preview_details.text = "Abrir la colección para ver sus imágenes"

func _hover_concept(button: Button) -> void:
	if is_visible_in_tree() and not ControlScheme.using_gamepad: button.grab_focus()

func _open_selected() -> void:
	_open_document(_selected)

func _open_document(index: int) -> void:
	_selected = index
	layout.hide()
	preview_image.texture = null
	viewer.open_document(catalog.documents[index])

func _open_character(index: int) -> void:
	var collection := ExtraDocument.new()
	collection.title = "Ver assets"
	for entry: ExtraCharacter in catalog.characters:
		var page := ExtraPage.new()
		page.title = entry.title
		page.pixel_size = entry.region.size
		page.tiles = [entry.texture_path]
		page.tile_rects = [Rect2i(-entry.region.position, entry.canvas_size)]
		collection.pages.append(page)
	layout.hide()
	viewer.open_document(collection)
	viewer.set_page(index)

func _close_document() -> void:
	var selected_character: int = viewer.page_index
	viewer.close_document()
	layout.show()
	if _section == &"characters": characters.select(selected_character)
	else: _preview_document(_selected)
	focus_first()

func _back() -> void:
	if viewer.visible: _close_document()
	elif _section != &"home":
		var previous_section: StringName = _section
		_show_section(&"home")
		(assets_button if previous_section == &"characters" else art_button).grab_focus.call_deferred()
	else: back_requested.emit()

func _refresh_controls() -> void:
	if _section == &"characters": controls.set_bindings([&"navigate", &"inspect", &"zoom_in", &"zoom_out", &"pan_right", &"reset", &"back"])
	elif _section == &"concepts": controls.set_bindings([&"navigate", &"inspect", &"back"])
	else: controls.set_bindings([&"navigate", &"back"])
	_wire_footer_navigation()

func _wire_footer_navigation() -> void:
	var buttons: Array[Button] = controls.action_buttons()
	var first: Control = art_button
	var last: Control = assets_button
	if _section == &"concepts":
		first = _document_buttons[0]
		last = open_button
		open_button.focus_next = open_button.get_path_to(buttons[0])
	elif _section == &"characters":
		first = characters.grid.get_child(0)
		last = characters.grid.get_child(characters.grid.get_child_count() - 1)
	else: assets_button.focus_next = assets_button.get_path_to(buttons[0])
	if _section == &"characters": last.focus_next = last.get_path_to(buttons[0])
	for i: int in buttons.size():
		buttons[i].focus_previous = buttons[i].get_path_to(buttons[i - 1] if i > 0 else last)
		buttons[i].focus_next = buttons[i].get_path_to(buttons[i + 1] if i + 1 < buttons.size() else first)
		buttons[i].focus_neighbor_top = buttons[i].get_path_to(first)

func _footer_action(action: StringName) -> void:
	match action:
		&"back": _back()
		&"inspect":
			if _section == &"characters": characters._inspect(characters._selected)
			elif _section == &"concepts": _open_selected()
		&"zoom_in": characters.set_zoom(characters._zoom * 1.2)
		&"zoom_out": characters.set_zoom(characters._zoom / 1.2)
		&"reset": characters.reset_view()

func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_action_pressed("ui_cancel") or event.is_echo(): return
	get_viewport().set_input_as_handled()
	_back()
