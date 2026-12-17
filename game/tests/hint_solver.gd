extends RefCounted

const Rules = preload("res://board/fold_rules.gd")
const HintTable = preload("res://board/hint_table.gd")

var filter := Callable()
var entries := {}
var goals: Array
var _seen := {}
var _incoming := {}
var _boards: Array[Dictionary] = []
var _reverse: Array[String] = []


func _init(initial: Dictionary, targets: Array) -> void:
	goals = targets
	_boards.append(initial)
	_seen[HintTable.state_key(initial)] = true


func solve() -> Dictionary:
	var scan := 0
	while scan < _boards.size():
		_expand(_boards[scan])
		scan += 1
	var backtrack := 0
	while backtrack < _reverse.size():
		var key := _reverse[backtrack]
		for edge: Dictionary in _incoming.get(key, []):
			if entries.has(edge.source):
				continue
			entries[edge.source] = [entries[key][0] + 1, edge.paper, edge.cell.x, edge.cell.y, edge.direction]
			_reverse.append(edge.source)
		backtrack += 1
	return entries


# No device creates paper. Once a required color is too small, only undo can help.
func _enough_paper(state: Dictionary) -> bool:
	var counts := [0,0,0,0]
	for stack: Array in state.stacks.values():
		for paper: int in stack:
			counts[paper] += 1
	for paper in goals.size():
		if counts[paper] < goals[paper].size():
			return false
	return true


func _expand(state: Dictionary) -> void:
	var source := HintTable.state_key(state)
	if Rules.matches(state, goals):
		entries[source] = [0]
		_reverse.append(source)
		return
	var creases := {}
	var cells: Array = state.stacks.keys()
	cells.sort()
	for cell: Vector2i in cells:
		for paper: int in state.stacks[cell]:
			for direction: Vector2i in Rules.DIRECTIONS:
				var index := Rules.DIRECTIONS.find(direction)
				if creases.has(Vector4i(paper, cell.x, cell.y, index)):
					continue
				var result := Rules.resolve_fold(state, paper, cell, direction)
				# Only starts on this moving branch share the same crease.
				for move: Dictionary in result.moves:
					var other: Vector2i = move.from
					if (other.x == cell.x if direction.x else other.y == cell.y):
						creases[Vector4i(paper, other.x, other.y, index)] = true
				if not result.valid or not _enough_paper(result.state):
					continue
				if filter.is_valid() and not filter.call(result.state, goals):
					continue
				var target := HintTable.state_key(result.state)
				if target == source:
					continue
				if not _seen.has(target):
					_seen[target] = true
					_boards.append(result.state)
				var edges: Array = _incoming.get(target, [])
				edges.append({"source": source, "paper": paper, "cell": cell, "direction": index})
				_incoming[target] = edges
