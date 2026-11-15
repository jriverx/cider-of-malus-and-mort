extends CanvasLayer
## Paused, one-time lessons; input is released before the world can resume.
signal lesson_opened(id: StringName)
signal lesson_closed(id: StringName)
@onready var overlay: Control = $Overlay
@onready var title_label: Label = $Overlay/Center/Panel/Margin/List/Title
@onready var body_label: Label = $Overlay/Center/Panel/Margin/List/Content/Body
@onready var artwork: TextureRect = $Overlay/Center/Panel/Margin/List/Content/Illustration/Art
@onready var keys: HBoxContainer = $Overlay/Center/Panel/Margin/List/Keys
@onready var confirm: Button = $Overlay/Center/Panel/Margin/List/Continue
var opened: bool = false
var _closing: bool = false
var _armed: bool = false
var _id: StringName = &""
var _queue: Array[Dictionary] = []
var _persist: bool = true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	overlay.hide()
	confirm.pressed.connect(_request_close)
	ControlScheme.device_changed.connect(_refresh_keys)
	SceneFlow.loading_started.connect(_on_loading)

func request_lesson(id: StringName, owner: Node, persist: bool = true) -> void:
	if ControlLesson.get_lesson(id).is_empty() or (persist and SaveManager.tutorial_seen(id)) or _id == id: return
	for item: Dictionary in _queue:
		if item.id == id: return
	_queue.append({"id": id, "owner": weakref(owner), "persist": persist})

func _process(_delta: float) -> void:
	if opened:
		if not ControlScheme.held_navigation(): _armed = true
		return
	if _queue.is_empty() or get_tree().paused or SceneFlow.blocks_pause(): return
	var owner: Node = _queue[0].owner.get_ref()
	if not is_instance_valid(owner):
		_queue.pop_front()
		return
	if owner.has_method("can_show_lesson") and not owner.call("can_show_lesson", _queue[0].id): return
	var hero: Node = ControlScheme.player()
	if hero == null or hero.dead or not hero.controls_enabled or hero.is_in_dialogue() or hero.is_stunned(): return
	if (_queue[0].persist and owner.get("suppressed") == true) or owner.get_node("AutosaveNotice").visible: return
	if hero._immune_left > 0.0 or hero.action in [&"heal", &"attack", &"attack_air", &"attack_crouch", &"dash", &"room_light"]: return
	var item: Dictionary = _queue.pop_front()
	if not item.persist or not SaveManager.tutorial_seen(item.id):
		_persist = item.persist
		_open(item.id)

func _open(id: StringName) -> void:
	_id = id
	var data: Dictionary = ControlLesson.get_lesson(id)
	title_label.text = data.title
	body_label.text = data.text
	ControlLesson.set_illustration(artwork, id, ControlScheme.player(), SaveManager.snapshot())
	_refresh_keys()
	opened = true
	_armed = false
	get_tree().root.set_meta("player_guide_open", true)
	# Let music opt out before the world's pause notification reaches it.
	lesson_opened.emit(id)
	get_tree().paused = true
	overlay.show()
	confirm.grab_focus()

func _refresh_keys() -> void:
	if not is_node_ready() or _id == &"": return
	body_label.text = ControlScheme.lesson_text(_id)
	for child: Node in keys.get_children():
		keys.remove_child(child)
		child.queue_free()
	var actions: Array = ControlLesson.get_lesson(_id).get("actions", [])
	for index: int in actions.size():
		var glyph := InputGlyph.new()
		glyph.input_action = actions[index]
		glyph.glyph_height = 44
		keys.add_child(glyph)
		if index < actions.size() - 1:
			var separator := Label.new()
			separator.text = ControlLesson.separator(_id, index)
			keys.add_child(separator)
	confirm.text = "Continuar  ·  %s" % ControlScheme.glyph(&"ui_accept")

func _input(event: InputEvent) -> void:
	if not opened: return
	ControlScheme.observe_input(event)
	if event is InputEventKey or event is InputEventJoypadButton:
		# Block combat, interaction and Escape from reaching any other modal.
		if not event.is_action("ui_accept") and not event.is_action("ui_focus_next") and not event.is_action("ui_focus_prev"):
			get_viewport().set_input_as_handled()
		if event.is_action_pressed("ui_cancel"):
			if _armed and not event.is_echo(): _request_close()

func _request_close() -> void:
	if not opened or not _armed or _closing: return
	_closing = true
	var closing_id: StringName = _id
	while ControlScheme.held_navigation(): await get_tree().process_frame
	await get_tree().process_frame
	if not opened or _id != closing_id or SceneFlow.loading_active: return
	if _persist: SaveManager.mark_tutorial_seen(_id)
	var completed: StringName = _id
	overlay.hide()
	opened = false
	_closing = false
	_id = &""
	get_tree().root.set_meta("player_guide_open", false)
	get_viewport().gui_release_focus()
	get_tree().paused = false
	lesson_closed.emit(completed)

func _on_loading(_path: String) -> void:
	_queue.clear()
	_closing = false
	_armed = false
	if opened:
		overlay.hide()
		opened = false
		_id = &""
		get_tree().root.set_meta("player_guide_open", false)
