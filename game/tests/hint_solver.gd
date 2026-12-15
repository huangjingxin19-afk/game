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
	var pieces := {}
	var cells: Array = state.stacks.keys()
	cells.sort()
	for cell: Vector2i in cells:
		for paper: int in state.stacks[cell]:
			# Only cells on the same connected sheet share a crease.
			var piece_id := paper
			if state.has("links"):
				var key := Vector3i(paper, cell.x, cell.y)
				if not pieces.has(key):
					var id := pieces.size()
					for member: Vector2i in Rules.Paper.component(state.links[paper], cell):
						pieces[Vector3i(paper, member.x, member.y)] = id
				piece_id = pieces[key]
			for direction: Vector2i in Rules.DIRECTIONS:
				var axis := cell.x if direction.x != 0 else cell.y
				var crease := Vector3i(piece_id, Rules.DIRECTIONS.find(direction), axis)
				if creases.has(crease):
					continue
				creases[crease] = true
				var result := Rules.resolve_fold(state, paper, cell, direction)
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
				edges.append({"source": source, "paper": paper, "cell": cell, "direction": crease.y})
				_incoming[target] = edges
