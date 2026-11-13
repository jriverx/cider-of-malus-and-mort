class_name ChurchSwitchPanel
extends Node

signal changed
signal completed
signal failed
@export var solution: Array[bool] = [true, false, true]
var switches: Array[bool] = [false, false, false]
var solved: bool = false
var _touched: Array[bool] = [false, false, false]

func toggle(index: int) -> bool:
	if solved or index < 0 or index >= switches.size(): return false
	switches[index] = not switches[index]
	_touched[index] = true
	solved = switches == solution
	changed.emit()
	if solved: completed.emit()
	elif not _touched.has(false): failed.emit()
	return true

func restore(value: bool) -> void:
	solved = value
	switches.assign(solution if value else [false, false, false])
	_touched.assign([false, false, false])
	changed.emit()
