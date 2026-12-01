extends RefCounted

const Rules = preload("res://board/fold_rules.gd")

var state: Dictionary
var goals: Array
var history: Array[Dictionary] = []
var revision := 0
var initial: Dictionary


func _init(level: Dictionary) -> void:
	initial = level.state
	goals = level.goals
	state = initial


func preview(paper: int, cell: Vector2i, direction: Vector2i) -> Dictionary:
	var result := Rules.resolve_fold(state, paper, cell, direction)
	result.revision = revision
	return result


func commit(result: Dictionary) -> bool:
	if not result.get("valid", false) or result.revision != revision:
		return false
	history.append(state)
	state = result.state
	revision += 1
	return true


func undo() -> bool:
	if history.is_empty():
		return false
	state = history.pop_back()
	revision += 1
	return true


func restart() -> void:
	history.clear()
	state = initial
	revision += 1


func won() -> bool:
	return Rules.matches(state, goals)
