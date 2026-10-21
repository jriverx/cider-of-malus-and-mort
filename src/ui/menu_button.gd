extends Button


func _ready() -> void:
	focus_entered.connect(_highlight_focus)
	focus_exited.connect(func() -> void: remove_theme_stylebox_override("normal"))
	if has_focus():
		_highlight_focus()


func _highlight_focus() -> void:
	# Highlight the normal state without covering the pressed texture.
	add_theme_stylebox_override("normal", get_theme_stylebox("hover"))
