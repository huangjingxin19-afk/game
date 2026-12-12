extends RefCounted

const Rules = preload("res://board/fold_rules.gd")

var state: Dictionary
var goals: Array
var history: Array[Dictionary] = []
var actions: Array[Array] = []
var revision := 0
var initial: Dictionary
var cut_cursor := {}
var awaiting_landing := false
var cut_blocker := Callable()


func check_landing() -> Dictionary:
	if not awaiting_landing:
		return {}
	awaiting_landing = false
	cut_cursor = Rules.Links.entry(state, cut_blocker)
	return cut_cursor


func replay_cut(count: int) -> bool:
	if not awaiting_landing:
		return false
	awaiting_landing = false
	if count > 0:
		cut_cursor = Rules.Links.entry(state, Callable(), true)
		for i in count:
			if not advance_cut():
				return false
	finish_cut()
	return true


func next_cut() -> Dictionary:
	if cut_cursor.is_empty():
		return {}
	if Rules.Links.blocked(state, cut_cursor.vertex, state.scissors.direction) \
			or (cut_blocker.is_valid() and cut_blocker.call(state, cut_cursor.vertex, state.scissors.direction)):
		return {}
	return cut_cursor


func advance_cut() -> bool:
	var step := next_cut()
	if step.is_empty():
		finish_cut()
		return false
	state = Rules.Links.sever(state, step)
	actions.back()[5] += 1
	revision += 1
	var following := Rules.Links.segment(state, step.vertex + state.scissors.direction)
	cut_cursor = following if following.covered else {}
	return true


func finish_cut() -> void:
	awaiting_landing = false
	cut_cursor = {}


func _init(level: Dictionary) -> void:
	initial = level.state
	goals = level.goals
	state = initial


func preview(paper: int, cell: Vector2i, direction: Vector2i) -> Dictionary:
	var result := Rules.resolve_fold(state, paper, cell, direction)
	result.revision = revision
	result.action = [paper, cell.x, cell.y, direction.x, direction.y]
	return result


func commit(result: Dictionary) -> bool:
	if awaiting_landing or not cut_cursor.is_empty() or not result.get("valid", false) or result.revision != revision:
		return false
	history.append(state)
	actions.append(result.action.duplicate())
	state = result.state
	if state.has("scissors"):
		actions.back().append(0)
		awaiting_landing = true
	revision += 1
	return true


func undo() -> bool:
	if history.is_empty():
		return false
	finish_cut()
	state = history.pop_back()
	actions.pop_back()
	revision += 1
	return true


func restart() -> void:
	finish_cut()
	history.clear()
	actions.clear()
	state = initial
	revision += 1


func won() -> bool:
	return Rules.matches(state, goals)
