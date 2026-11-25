extends Button
## Pointer hover and keyboard/controller focus are mutually exclusive highlights.
var _pointer_mode: bool = true
var _rest: StyleBox
var _selected: StyleBox

func _ready() -> void:
	_rest = get_theme_stylebox("normal")
	_selected = get_theme_stylebox("hover")
	focus_entered.connect(_refresh_highlight)
	focus_exited.connect(_refresh_highlight)
	mouse_exited.connect(_pointer_exited)
	_refresh_highlight()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree(): return
	if event is InputEventMouseMotion and event.relative.length_squared() > 1.0:
		_pointer_mode = true
		if has_focus(): release_focus()
	elif event is InputEventMouseButton and event.pressed:
		_pointer_mode = true
	elif event is InputEventKey and event.pressed and not event.echo:
		_pointer_mode = false
	elif event is InputEventJoypadButton and event.pressed:
		_pointer_mode = false
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.25:
		_pointer_mode = false
	else: return
	_refresh_highlight()

func _pointer_exited() -> void:
	if _pointer_mode and has_focus(): release_focus()

func _refresh_highlight() -> void:
	if _selected == null: return
	# A cursor left over a different button must not duplicate the Tab/pad focus.
	add_theme_stylebox_override("hover", _selected if _pointer_mode or has_focus() else _rest)
	add_theme_stylebox_override("normal", _selected if has_focus() and not _pointer_mode else _rest)
