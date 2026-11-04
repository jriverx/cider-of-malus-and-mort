extends Control

signal back_requested
@export var allow_video_settings: bool = true
const PAGES: Array[StringName] = [&"audio", &"video", &"controls", &"tutorials"]
const NAV_ROOT: String = "Panel/Margin/List/Body/Nav/"
const PAGE_ROOT: String = "Panel/Margin/List/Body/Pages/"
@onready var music: HSlider = $Panel/Margin/List/Body/Pages/Audio/Music/Slider
@onready var game: HSlider = $Panel/Margin/List/Body/Pages/Audio/Game/Slider
@onready var music_value: Label = $Panel/Margin/List/Body/Pages/Audio/Music/Value
@onready var game_value: Label = $Panel/Margin/List/Body/Pages/Audio/Game/Value
@onready var mode: OptionButton = $Panel/Margin/List/Body/Pages/Video/Mode/Choice
@onready var resolution: OptionButton = $Panel/Margin/List/Body/Pages/Video/Resolution/Choice
@onready var reference: Control = $Panel/Margin/List/Body/Pages/Reference
var _page: StringName = &"audio"

func _ready() -> void:
	for index: int in PAGES.size():
		get_node(NAV_ROOT + str(PAGES[index]).capitalize()).pressed.connect(_select_page.bind(PAGES[index]))
	get_node(NAV_ROOT + "Back").pressed.connect(navigate_back)
	music.value_changed.connect(func(value: float): GameSettings.set_music_volume(value / 100.0))
	game.value_changed.connect(func(value: float): GameSettings.set_game_volume(value / 100.0))
	mode.item_selected.connect(func(index: int): GameSettings.set_fullscreen(index == 1))
	resolution.item_selected.connect(GameSettings.set_resolution)
	GameSettings.settings_changed.connect(_sync)
	ControlScheme.device_changed.connect(_refresh_device)
	visibility_changed.connect(_sync)
	_select_page(&"audio")
	_sync()

func focus_first() -> void:
	_select_page(&"audio")
	_sync()
	get_node(NAV_ROOT + "Audio").grab_focus()

func _select_page(page: StringName) -> void:
	if page == &"video" and not allow_video_settings: return
	_page = page
	get_node(PAGE_ROOT + "Audio").visible = page == &"audio"
	get_node(PAGE_ROOT + "Video").visible = page == &"video"
	reference.visible = page in [&"controls", &"tutorials"]
	if reference.visible: reference.open(page == &"tutorials")
	for id: StringName in PAGES:
		var button: Button = get_node(NAV_ROOT + str(id).capitalize())
		if id == page: button.add_theme_stylebox_override("normal", button.get_theme_stylebox("pressed"))
		else: button.remove_theme_stylebox_override("normal")
	_refresh_navigation()

func _show_controls() -> void:
	_select_page(&"controls")

func _show_tutorials() -> void:
	_select_page(&"tutorials")

func navigate_back() -> void:
	back_requested.emit()

func _sync() -> void:
	if not is_node_ready(): return
	music.set_value_no_signal(roundf(GameSettings.music_volume * 100.0))
	game.set_value_no_signal(roundf(GameSettings.game_volume * 100.0))
	music_value.text = "%d %%" % music.value
	game_value.text = "%d %%" % game.value
	get_node(NAV_ROOT + "Video").visible = allow_video_settings
	mode.select(int(GameSettings.fullscreen))
	resolution.select(GameSettings.resolution_index)
	resolution.disabled = GameSettings.fullscreen
	if resolution.disabled and resolution.has_focus(): mode.grab_focus()
	_refresh_navigation()
	_refresh_device()

func _refresh_device() -> void:
	if not is_node_ready(): return
	$Panel/Margin/List/Header/Device.text = ControlScheme.device_label()
	$Panel/Margin/List/Footer.text = "Tab: cambiar de control  ·  %s: volver  ·  Los ajustes se guardan automáticamente" % ControlScheme.glyph(&"ui_back")
	if ControlScheme.using_gamepad:
		$Panel/Margin/List/Footer.text = "Cruceta: navegar  ·  Joystick derecho: desplazar  ·  %s: abrir  ·  %s: volver" % [ControlScheme.glyph(&"ui_accept"), ControlScheme.glyph(&"ui_back")]

func _refresh_navigation() -> void:
	var buttons: Array[Button] = []
	for id: StringName in PAGES:
		if id != &"video" or allow_video_settings: buttons.append(get_node(NAV_ROOT + str(id).capitalize()))
	buttons.append(get_node(NAV_ROOT + "Back"))
	var first: Control = music if _page == &"audio" else (mode if _page == &"video" else reference.focus_entry())
	for index: int in buttons.size():
		buttons[index].focus_neighbor_top = buttons[index].get_path_to(buttons[(index - 1 + buttons.size()) % buttons.size()])
		buttons[index].focus_neighbor_bottom = buttons[index].get_path_to(buttons[(index + 1) % buttons.size()])
		if first != null: buttons[index].focus_neighbor_right = buttons[index].get_path_to(first)
	if _page in [&"controls", &"tutorials"]:
		var active: Button = get_node(NAV_ROOT + str(_page).capitalize())
		for path: String in ["List/Controls", "List/Tutorials/DetailScroll"]:
			var scroll: Control = reference.get_node(path)
			scroll.focus_neighbor_left = scroll.get_path_to(active)
			scroll.focus_neighbor_right = scroll.get_path_to(reference.get_node("List/Devices/Preview"))
		var preview: Control = reference.get_node("List/Devices/Preview")
		var family_choice: Control = reference.get_node("List/Devices/Family")
		preview.focus_neighbor_left = preview.get_path_to(active)
		preview.focus_neighbor_right = preview.get_path_to(family_choice)
		family_choice.focus_neighbor_left = family_choice.get_path_to(preview)
		preview.focus_neighbor_top = preview.get_path_to(first)
		family_choice.focus_neighbor_top = family_choice.get_path_to(first)
		for choice: Control in reference.choices.get_children():
			choice.focus_neighbor_left = choice.get_path_to(active)
			choice.focus_neighbor_right = choice.get_path_to(reference.get_node("List/Tutorials/DetailScroll"))

func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		navigate_back()
