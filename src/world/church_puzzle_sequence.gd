class_name ChurchPuzzleSequence
extends Node

signal changed
signal failed
signal completed
@export var puzzle_id: int = 1
@export var solution: Array[StringName] = []
var accepted: int = 0
var solved: bool = false

func submit(symbol: StringName) -> bool:
	if solved or solution.is_empty(): return false
	if symbol != solution[accepted]:
		accepted = 0
		changed.emit()
		failed.emit()
		return false
	accepted += 1
	solved = accepted == solution.size()
	changed.emit()
	if solved: completed.emit()
	return true

func restore(value: bool) -> void:
	solved = value
	accepted = solution.size() if value else 0
	changed.emit()

func includes(symbol: StringName) -> bool:
	return solution.slice(0, accepted).has(symbol)
