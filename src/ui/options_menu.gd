extends Control

signal back_requested

@export var allow_video_settings: bool = true

@onready var music: HSlider = $Center/Settings/Music/Slider
@onready var game: HSlider = $Center/Settings/Game/Slider
@onready var music_value: Label = $Center/Settings/Music/Value
@onready var game_value: Label = $Center/Settings/Game/Value
@onready var video: VBoxContainer = $Center/Settings/Video
@onready var mode: OptionButton = $Center/Settings/Video/Mode/Choice
@onready var resolution: OptionButton = $Center/Settings/Video/Resolution/Choice


func _ready() -> void:
	visibility_changed.connect(_sync)
	$Center/Settings/Back.pressed.connect(func() -> void: back_requested.emit())
	music.value_changed.connect(_music_changed)
	game.value_changed.connect(_game_changed)
	mode.item_selected.connect(func(index: int) -> void: GameSettings.set_fullscreen(index == 1))
	resolution.item_selected.connect(GameSettings.set_resolution)
	GameSettings.settings_changed.connect(_sync)
	_sync()


func focus_first() -> void:
	_sync()
	music.grab_focus()


func _sync() -> void:
	if not is_node_ready():
		return
	music.set_value_no_signal(roundf(GameSettings.music_volume * 100.0))
	game.set_value_no_signal(roundf(GameSettings.game_volume * 100.0))
	music_value.text = "%d %%" % music.value
	game_value.text = "%d %%" % game.value
	video.visible = allow_video_settings
	mode.select(int(GameSettings.fullscreen))
	resolution.select(GameSettings.resolution_index)
	resolution.disabled = GameSettings.fullscreen
	if resolution.disabled and resolution.has_focus():
		mode.grab_focus()


func _music_changed(value: float) -> void:
	GameSettings.set_music_volume(value / 100.0)


func _game_changed(value: float) -> void:
	GameSettings.set_game_volume(value / 100.0)


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		back_requested.emit()
