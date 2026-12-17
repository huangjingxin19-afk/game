extends RefCounted

const Rules = preload("res://board/fold_rules.gd")

var state: Dictionary
var goals: Array
var history: Array[Dictionary] = []
var actions: Array[Array] = []
var revision := 0
var initial: Dictionary
var cut_blocker := Callable()
var _steps := []


func take_steps() -> Array:
	var steps := _steps
	_steps = []
	return steps


func _init(level: Dictionary) -> void:
	initial = level.state
	goals = level.goals
	state = initial


func preview(paper: int, cell: Vector2i, direction: Vector2i) -> Dictionary:
	return _resolve(paper, cell, direction, -1)


func _resolve(paper: int, cell: Vector2i, direction: Vector2i, recorded: int) -> Dictionary:
	var result := Rules.resolve_fold(state, paper, cell, direction, cut_blocker, recorded)
	result.revision = revision
	result.action = [paper, cell.x, cell.y, direction.x, direction.y]
	return result


func commit(result: Dictionary) -> bool:
	if not result.get("valid", false) or result.revision != revision:
		return false
	history.append(state)
	actions.append(result.action.duplicate())
	state = result.state
	if state.has("scissors"):
		actions.back().append(result.cut_count)
	_steps = result.steps
	revision += 1
	return true


## Older saves folded both branches together. Keep the exact compatible
## prefix instead of silently replaying a different move or losing progress.
func legacy_fold_changed(paper: int, cell: Vector2i, direction: Vector2i) -> bool:
	if not state.has("scissors") or Rules.paper_at(state, cell, paper) != paper:
		return false
	var piece := Rules.Paper.component(state.links[paper], cell)
	var branch := Rules.Paper.fold_piece(state, paper, cell, direction, piece)
	for member: Vector2i in piece:
		var delta := member - cell
		if delta.x * direction.x + delta.y * direction.y <= 0 and not branch.has(member):
			return true
	return false


## Recorded cuts are an exact prefix, never a new trigger on load.
func replay(paper: int, cell: Vector2i, direction: Vector2i, count: int) -> bool:
	if state.has("scissors") != (count >= 0):
		return false
	if not commit(_resolve(paper, cell, direction, count)):
		return false
	_steps = []
	return true


func undo() -> bool:
	if history.is_empty():
		return false
	_steps = []
	state = history.pop_back()
	actions.pop_back()
	revision += 1
	return true


func restart() -> void:
	_steps = []
	history.clear()
	actions.clear()
	state = initial
	revision += 1


func won() -> bool:
	return Rules.matches(state, goals)
