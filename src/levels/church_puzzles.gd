class_name ChurchPuzzles
extends Node2D

signal progress_changed(changes: Dictionary)
# dsp9000, Old Church Bell.wav (CC0): https://freesound.org/people/dsp9000/sounds/76405/
@export var bell_sound: AudioStream
@export_multiline var notebook_glare_thought: String = "El reflejo de las lámparas no me deja leer lo que hay al otro lado de la página. Tal vez pueda apagarlas."
var progress: Dictionary = {}
var _controls: Array[ChurchPuzzleControl] = []
var _plates: Array[ChurchPuzzleSlab] = []
@onready var _hud: ForestHUD = get_node("../../Interface")
@onready var _reader: LoreReader = get_node("../../Reader")
@onready var _hero: Elizabeth = get_node("../../Elizabeth")
@onready var panel: ChurchSwitchPanel = $Sequences/Panel

func _ready() -> void:
	for candidate: Node in get_tree().get_nodes_in_group("church_puzzle_controls"):
		if is_ancestor_of(candidate): _controls.append(candidate)
	for candidate: Node in get_tree().get_nodes_in_group("church_puzzle_slabs"):
		if is_ancestor_of(candidate):
			_plates.append(candidate)
			candidate.struck.connect(_on_plate.bind(candidate))
	for solver: ChurchPuzzleSequence in [$Sequences/Slabs, $Sequences/Archive, $Sequences/Bell]:
		solver.changed.connect(_refresh_sequence.bind(solver.puzzle_id))
		solver.failed.connect(_on_sequence_error.bind(solver.puzzle_id))
		solver.completed.connect(_on_sequence_complete.bind(solver.puzzle_id))
	panel.changed.connect(_refresh_panel)
	panel.completed.connect(_on_panel_complete)
	panel.failed.connect(_on_sequence_error.bind(2))
	$Mechanism.light_changed.connect(_light_changed)
	$NaveRear.light_changed.connect(_light_changed)
	for door: ChurchInteractable in _doors():
		door.get_node("Gate").opened.connect(door.get_node("LockMark").hide)

func _doors() -> Array[ChurchInteractable]:
	return [$ArchiveDoor, $SacristyDoor, $WestEntry, $EastEntry, $CourtyardExit]

func flag(key: String) -> bool:
	return progress.get(key, false) == true

func restore(saved: Dictionary) -> void:
	progress = saved
	$Sequences/Slabs.restore(flag("puzzle_1_completed"))
	panel.restore(flag("puzzle_2_completed"))
	$Sequences/Archive.restore(flag("puzzle_3_completed"))
	$Sequences/Bell.restore(flag("bell_sequence_ready") or flag("puzzle_4_completed"))
	_apply_state(true)

func _commit(changes: Dictionary) -> void:
	progress.merge(changes, true)
	_apply_state()
	progress_changed.emit(changes)

func _apply_state(initial: bool = false) -> void:
	var both_wings := flag("puzzle_2_completed") and flag("puzzle_3_completed")
	progress["archive_door_unlocked"] = both_wings
	progress["sacristy_door_unlocked"] = true
	progress["bell_access_unlocked"] = both_wings
	progress["courtyard_exit_unlocked"] = flag("puzzle_1_completed") and both_wings and flag("puzzle_4_completed")
	if initial: $BellStair.set_unlocked(flag("bell_stair_released"))
	for door: ChurchInteractable in _doors():
		var unlocked := flag("garden_gate_examined") and (door.unlock_condition == &"" or flag(String(door.unlock_condition)))
		var gate: ChurchLatch = door.get_node("Gate")
		gate.locked = not unlocked
		var already_open := flag("door_" + String(door.item_id))
		if initial:
			gate.set_open(already_open and unlocked)
			door.completed = already_open and unlocked
		door.get_node("LockMark").visible = not unlocked and not gate.is_open
		door.get_node("LockMark").modulate = Color(0.8, 0.22, 0.13)
	for control: ChurchPuzzleControl in _controls:
		if control.operation == "crank": control.visible = not flag("has_bell_crank")
		elif control.operation == "repair":
			control.set_engaged(flag("bell_crank_installed"))
			control.completed = flag("bell_crank_installed")
		elif control.operation == "ring":
			control.set_engaged(flag("bell_sequence_ready"))
			control.completed = flag("puzzle_4_completed")
		elif control.operation == "release_stair":
			control.set_engaged(flag("bell_stair_released"))
			control.completed = flag("bell_stair_released")
	$CrankRetainer.visible = not flag("puzzle_3_completed") and not flag("has_bell_crank")
	$VigilCrystal.visible = flag("puzzle_4_completed") and not flag("light_owned")
	_refresh_marks()

func refresh() -> void:
	_apply_state()

func authorize_interaction(control: ChurchInteractable) -> bool:
	if flag("garden_gate_examined"): return true
	if control is ChurchPuzzleControl and control.operation == "read": return true
	if control == $CourtyardExit:
		_commit({"garden_gate_examined": true})
		_message("garden_gate_examined", "La salida al patio sigue bloqueada. Parece que hay otros mecanismos en la iglesia que mantienen cerrada la puerta.")
	else:
		_message("find_exit_first", "Este cierre parece estar conectado con la entrada. Será mejor revisar esa puerta primero.")
	return false

func _light_changed(_lit: bool) -> void:
	_refresh_marks()

func _refresh_marks() -> void:
	$Mechanism/HiddenMarks.visible = flag("light_owned") and not $Mechanism.lit
	for plate: ChurchPuzzleSlab in _plates:
		if not flag("puzzle_1_completed"):
			plate.set_engaged($Sequences/Slabs.includes(plate.symbol))
			if not $Sequences/Slabs.includes(plate.symbol) and (not flag("light_owned") or $NaveRear.lit):
				plate.get_node("Art/Glyph").modulate = Color(0.38, 0.37, 0.34)

func _solver(id: int) -> ChurchPuzzleSequence:
	return $Sequences/Slabs if id == 1 else ($Sequences/Archive if id == 3 else $Sequences/Bell)

func _refresh_sequence(id: int) -> void:
	var solver := _solver(id)
	if id == 1:
		for plate: ChurchPuzzleSlab in _plates: plate.set_engaged(solver.includes(plate.symbol), solver.solved)
	for control: ChurchPuzzleControl in _controls:
		if control.operation == "symbol" and control.puzzle_id == id:
			control.set_engaged(solver.includes(control.symbol))

func _refresh_panel() -> void:
	for control: ChurchPuzzleControl in _controls:
		if control.operation == "switch": control.set_engaged(panel.switches[control.switch_index])

func _on_plate(symbol: StringName, plate: ChurchPuzzleSlab) -> void:
	if not _hero.controls_enabled or _hero.dead: return
	if not flag("garden_gate_examined"):
		_message("find_exit_first", "Este cierre parece estar conectado con la entrada. Será mejor revisar esa puerta primero.")
		return
	if not flag("slabs_discovered"): _commit({"slabs_discovered": true})
	if not flag("light_owned") or not flag("puzzle_4_completed"):
		_message("slabs_asleep", "La losa no responde. Quizá tenga que activar algo más antes de intentarlo.")
		return
	if $NaveRear.lit:
		_message("slabs_lamps", "La luz no me deja distinguir los símbolos de la piedra. Tal vez deba apagar las lámparas.")
		return
	var accepted: bool = $Sequences/Slabs.submit(symbol)
	plate.flash(accepted)
	if accepted: GameAudio.play_effect(&"armor", plate, -12)

func _on_sequence_error(id: int) -> void:
	GameAudio.play_effect(&"armor", _hero, -3)
	if id == 1:
		for plate: ChurchPuzzleSlab in _plates: plate.flash(false)
	else:
		for control: ChurchPuzzleControl in _controls:
			if control.puzzle_id == id and control.operation in ["symbol", "switch"]: control.flash(false)
	_message("sequence_error_" + str(id), "No ha funcionado. Debo comprobar si las palancas están en la posición correcta." if id == 2 else "Los símbolos han vuelto a su posición inicial. Debo intentar otro orden.")

func _on_sequence_complete(id: int) -> void:
	if id == 1:
		_commit({"puzzle_1_completed": true})
		GameAudio.play_effect(&"gate_close", _hero, -8)
		_message("courtyard_unlocked", "¡Funcionó! Parece que la puerta de salida se ha desbloqueado.")
	elif id == 3:
		_commit({"puzzle_3_completed": true})
		_message("crank_released", "He escuchado un ruido cerca del Archivo. Parece que algo se ha desbloqueado.")
	else:
		_commit({"bell_sequence_ready": true})
		_message("bell_ready", "¡Los controles están en la posición correcta! Ahora puedo intentar tocar la campana.")
	GameAudio.play_effect(&"discovery", _hero, -5)

func _on_panel_complete() -> void:
	_commit({"puzzle_2_completed": true})
	GameAudio.play_effect(&"discovery", _hero, -5)
	_message("circuit_powered", "¡Las palancas han funcionado! He escuchado que algo se movió en la parte superior de la iglesia.")

func interact(control: ChurchPuzzleControl) -> void:
	match control.operation:
		"read":
			var changes := {"read_" + String(control.item_id): true}
			if control.item_id == &"circuit_inscription": changes["panel_discovered"] = true
			if control.item_id == &"slab_marks": changes["slabs_discovered"] = true
			_commit(changes)
			if control.item_id == &"archive_instructions" and not _reader.closed.is_connected(_on_notebook_closed):
				_reader.closed.connect(_on_notebook_closed, CONNECT_ONE_SHOT)
			_reader.open(control.display_name, control.description)
		"switch":
			if not flag("panel_discovered"): _commit({"panel_discovered": true})
			if not flag("puzzle_3_completed"):
				_message("panel_retained", "No puedo mover las palancas. Parece que algo en el Archivo las mantiene bloqueadas.")
				return
			if panel.solved:
				_message("panel_fixed", "Las palancas ya están en la posición correcta. Mejor no tocarlas."); return
			panel.toggle(control.switch_index)
			if panel.solved or panel._touched.has(false): control.flash(true)
			GameAudio.play_effect(&"armor", control, -13)
		"symbol":
			if control.puzzle_id == 4 and not flag("bell_crank_installed"):
				_message("bell_missing", "Parece que falta una pieza del mecanismo."); return
			var solver := _solver(control.puzzle_id)
			if solver.solved: return
			var accepted := solver.submit(control.symbol)
			control.flash(accepted)
			if accepted: GameAudio.play_effect(&"armor", control, -12)
		"crank":
			if flag("has_bell_crank"): return
			if not flag("puzzle_3_completed"):
				_message("crank_retained", "La manivela está asegurada con un cierre. Su cable se pierde entre los libros del Archivo.")
				return
			_commit({"has_bell_crank": true})
			GameAudio.play_effect(&"discovery", control, -5)
			_message("crank_found", "¡La manivela del Campanario! Seguro que me servirá más adelante.")
		"release_stair":
			if flag("bell_stair_released"): return
			if not flag("bell_access_unlocked"):
				_message("stair_retained", "El torno está sujeto por dos cables. Todavía falta liberar su tensión.")
				return
			_commit({"bell_stair_released": true})
			$BellStair.deploy()
			GameAudio.play_effect(&"gate_close", control, -8)
			_message("stair_released", "¡La escalera ha bajado! Ahora puedo continuar.")
		"repair":
			if not flag("has_bell_crank"):
				_message("bell_missing", "Parece que falta una pieza del mecanismo."); return
			if flag("bell_crank_installed"):
				_message("bell_repaired", "La manivela ya está colocada. Ahora tengo que ajustar los tres controles."); return
			_commit({"bell_crank_installed": true})
			$CrankSocket/AnimationPlayer.play(&"install")
			GameAudio.play_effect(&"bell_crank_install", control)
		"ring":
			if flag("puzzle_4_completed"): return
			if not flag("bell_crank_installed"):
				_message("bell_missing", "Parece que falta una pieza del mecanismo."); return
			if not flag("bell_sequence_ready"):
				_message("bell_not_ready", "La cadena no se mueve. Debo encontrar la combinación correcta de los tres controles."); return
			_commit({"puzzle_4_completed": true})
			$BellAnimation.play(&"ring")
			_message("crystal_awake", "¡La campana ha sonado! Espera... ¿Qué es eso que ha aparecido?")

func _on_notebook_closed() -> void:
	if notebook_glare_thought.is_empty() or flag("read_slab_marks") or flag("puzzle_1_completed"): return
	if $Mechanism.lit:
		_message("notebook_glare", notebook_glare_thought)

func _bell_strike() -> void:
	if bell_sound == null: return
	# Keep the previous toll's resonance while the next strike begins.
	if $BellSound.stream != bell_sound: $BellSound.stream = bell_sound
	$BellSound.play()

func _message(id: String, text: String) -> void:
	# A newer mechanism response supersedes an obsolete queued response.
	# Narrative messages elsewhere retain the HUD's normal queue behavior.
	_hud.clear_messages()
	_hud.queue_thought(id, text)

func objective() -> String:
	if flag("door_courtyard_exit"): return "Busca el paso hacia el Edén"
	return "Abre la puerta del jardín" if flag("garden_gate_examined") else "Encuentra la salida"
