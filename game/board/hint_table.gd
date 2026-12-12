extends RefCounted

const Rules = preload("res://board/fold_rules.gd")
const PATH := "res://levels/hints.json"

var levels: Array = []


func _init() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if data is Array:
		levels = data
	else:
		push_error("Missing or invalid fold hint table. Run tests/generate_hints.gd.")


func suggest(level: int, state: Dictionary, history: Array) -> Dictionary:
	if state.has("scissors") or level < 0 or level >= levels.size():
		return {}
	var entries: Dictionary = levels[level]
	var fold: Array = entries.get(state_key(state), [])
	if not fold.is_empty():
		if int(fold[0]) == 0:
			return {}
		var paper := int(fold[1])
		var cell := Vector2i(int(fold[2]), int(fold[3]))
		var direction: Vector2i = Rules.DIRECTIONS[int(fold[4])]
		return {"paper": paper, "cell": _visible_start(state, paper, cell, direction),
			"direction": direction, "remaining": int(fold[0])}
	for i in range(history.size() - 1, -1, -1):
		if entries.has(state_key(history[i])):
			return {"undo": history.size() - i}
	return {}


func _visible_start(state: Dictionary, paper: int, cell: Vector2i, direction: Vector2i) -> Vector2i:
	if Rules.paper_at(state, cell) == paper:
		return cell
	var cells: Array = state.stacks.keys()
	cells.sort()
	for other: Vector2i in cells:
		var same_edge := other.x == cell.x if direction.x != 0 else other.y == cell.y
		if same_edge and Rules.paper_at(state, other) == paper:
			return other
	return cell


static func state_key(state: Dictionary) -> String:
	# Layer order affects hit testing, but either layer can always be selected.
	var masks := [0, 0]
	for cell: Vector2i in state.stacks:
		var bit: int = 1 << (cell.y * state.size.x + cell.x)
		for paper: int in state.stacks[cell]:
			masks[paper] |= bit
	var key := "%d:%d:%d:%d" % [masks[0], masks[1], state.entry.x, state.entry.y]
	return key + ":" + Rules.Links.key(state) if state.has("scissors") else key
