class_name ForestHUD
extends CanvasLayer

signal continue_requested
signal thought_started(id: String)

@export_group("Autoguardado")
@export_range(1.0, 4.0, 0.05) var save_indicator_duration: float = 2.1
@export_range(0.3, 2.5, 0.05) var save_blink_period: float = 1.4

@onready var message_panel: PanelContainer = $Message
@onready var message_label: Label = $Message/Text
@onready var notice: Control = $AutosaveNotice
@onready var save_icon: Control = $SaveIndicator
@onready var notice_icon: TextureRect = $AutosaveNotice/Center/Panel/List/Icon
@onready var save_error: Label = $SaveError
var hint: String = ""
var suppressed: bool = false
var _queue: Array[Dictionary] = []
var _thought: String = ""
var _thought_id: String = ""
var _remaining: float = 0.0
var _save_left: float = 0.0
var _save_elapsed: float = 0.0
var _notice_elapsed: float = 0.0
var _error_left: float = 0.0
var _pickup_left: float = 0.0

func show_lesson(id: StringName) -> void:
	PlayerGuide.request_lesson(id, self)

func _lesson_for_hint(text: String) -> StringName:
	if text.is_empty(): return &""
	var lower: String = text.to_lower()
	if "doble salto" in lower: return &"double_jump_practice"
	if "losas" in lower: return &"breakable"
	if "escalera" in lower or "trepar" in lower: return &"ladder"
	if "nadar" in lower: return &"swim"
	if "agacharte" in lower or "gatear" in lower: return &"crouch"
	if "dash" in lower: return &"dash"
	if "atacar" in lower: return &"attack"
	if "corazón" in lower or "curar" in lower: return &"heal"
	if "saltar" in lower: return &"jump"
	if "caminar" in lower: return &"walk"
	return &""

func _ready() -> void:
	message_panel.modulate.a = 0.0
	save_icon.hide()
	save_error.hide()
	$AutosaveNotice/Center/Panel/List/Continue.pressed.connect(func(): continue_requested.emit())
	SaveManager.save_finished.connect(_on_save_finished)
	$HeartHUD.minimum_size_changed.connect(_layout_vitals.call_deferred)
	$HeartHUD.resized.connect(_layout_vitals.call_deferred)
	$Healing.resized.connect(_layout_vitals.call_deferred)
	_layout_vitals.call_deferred()

func _layout_vitals() -> void:
	# New heart rewards grow the life row; healing and its +1 follow its edge.
	$HeartHUD.size.x = $HeartHUD.get_combined_minimum_size().x
	$Healing.position.x = $HeartHUD.position.x + $HeartHUD.size.x + 24.0
	$HealingGain.position.x = $Healing.position.x + $Healing.size.x + 8.0
	$PoisonReadiness.position = Vector2($HeartHUD.position.x, $HeartHUD.position.y + $HeartHUD.size.y + 12.0)

func show_notice() -> void:
	_notice_elapsed = 0.0
	notice_icon.modulate.a = 1.0
	notice.show()
	$AutosaveNotice/Center/Panel/List/Continue.grab_focus()

func queue_thought(id: String, text: String) -> void:
	if id == _thought_id: return
	for pending: Dictionary in _queue:
		if pending.id == id: return
	_queue.append({"id": id, "text": text})

func clear_messages() -> void:
	_queue.clear()
	_thought = ""
	_thought_id = ""
	hint = ""
	_remaining = 0.0

func _process(delta: float) -> void:
	if _save_left > 0.0: _save_elapsed += delta
	_save_left = maxf(0.0, _save_left - delta)
	_error_left = maxf(0.0, _error_left - delta)
	_pickup_left = maxf(0.0, _pickup_left - delta)
	$HealingGain.visible = _pickup_left > 0
	$HealingGain.modulate.a = minf(1.0, _pickup_left * 3.0)
	save_icon.visible = _save_left > 0.0
	save_error.visible = _error_left > 0.0
	if save_icon.visible: save_icon.modulate.a = _save_blink_alpha(_save_elapsed)
	if notice.visible:
		_notice_elapsed += delta
		notice_icon.modulate.a = _save_blink_alpha(_notice_elapsed)
		return
	var lesson: StringName = _lesson_for_hint(hint)
	if lesson != &"" and not suppressed: show_lesson(lesson)
	if suppressed:
		message_panel.modulate.a = move_toward(message_panel.modulate.a, 0.0, delta * 8.0)
		return
	# Control lessons have their own paused card, never cover story text twice.
	if lesson != &"": hint = ""
	if hint.is_empty():
		if _remaining <= 0.0 and not _queue.is_empty():
			var item: Dictionary = _queue.pop_front()
			_thought = item.text
			_thought_id = item.id
			_remaining = clampf(2.0 + _thought.length() / 20.0, 5.0, 8.0)
			thought_started.emit(item.id)
		if _remaining > 0.0:
			_remaining = maxf(0.0, _remaining - delta)
		else:
			_thought = ""
			_thought_id = ""
	var text: String = hint if not hint.is_empty() else _thought
	if not text.is_empty(): message_label.text = ControlScheme.format_text(text)
	message_panel.modulate.a = move_toward(message_panel.modulate.a, 0.0 if text.is_empty() else 1.0, delta * 4.0)

func _save_blink_alpha(elapsed: float) -> float:
	return lerpf(0.15, 1.0, (1.0 + cos(TAU * elapsed / save_blink_period)) * 0.5)

func _on_save_finished(success: bool) -> void:
	if success:
		if _save_left <= 0.0: _save_elapsed = 0.0
		_save_left = maxf(_save_left, save_indicator_duration)
		save_icon.modulate.a = _save_blink_alpha(_save_elapsed)
		_error_left = 0.0
	else:
		_save_left = 0.0
		_error_left = 4.0
	save_icon.visible = _save_left > 0.0
	save_error.visible = _error_left > 0.0

func set_healing(current: int, _maximum: int) -> void:
	$Healing/Count.text = "× %d" % current

func show_healing_pickup(count: int) -> void:
	$HealingGain.text = "+%d" % count
	_pickup_left = 1.0
	show_lesson(&"healing_pickup")

func show_equipment(equipped: bool) -> void:
	$Healing.visible = equipped

func set_quest(accepted: bool, defeated: int, total: int, food: bool, completed: bool) -> void:
	$Quest.visible = accepted
	if completed: $Quest.text = "Busca al cerrajero del palacio"
	elif defeated >= total and food: $Quest.text = "Vuelve con el conejo"
	else:
		var tasks: Array[String] = []
		if defeated < total: tasks.append("Despeja las galerías: %d/%d" % [defeated,total])
		if not food: tasks.append("Busca las zanahorias sanas")
		$Quest.text = "\n".join(tasks)

func set_objective(text: String) -> void:
	$Quest.visible = not text.is_empty()
	$Quest.text = text
