extends RefCounted

const Rules = preload("res://board/fold_rules.gd")
const Catalog = preload("res://levels/catalog.gd")
const DIRECTORY := "res://levels/hints/"

var levels: Array = []


static func path_for(level: Dictionary) -> String:
	return DIRECTORY + level.id + ".json"


func _init(catalog: Array = Catalog.all()) -> void:
	for level in catalog:
		levels.append(_load_entries(level))


static func _load_entries(level: Dictionary) -> Dictionary:
	var path := path_for(level)
	if not level.bake_hints or not FileAccess.file_exists(path):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if (data is Dictionary and data.get("id") == level.id
			and data.get("layout_revision") == level.layout_revision and data.get("entries") is Dictionary
			and data.entries.has(state_key(level.state))):
		return data.entries
	return {}


func available(index: int) -> bool:
	return index >= 0 and index < levels.size() and not levels[index].is_empty()


func suggest(level: int, state: Dictionary, history: Array) -> Dictionary:
	if not available(level):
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
	var cells: Array
	if state.has("links"):
		var piece := Rules.Paper.component(state.links[paper], cell)
		cells = Rules.Paper.fold_piece(state, paper, cell, direction, piece).keys()
	else:
		cells = state.stacks.keys()
	cells.sort()
	for other: Vector2i in cells:
		var same_edge := other.x == cell.x if direction.x != 0 else other.y == cell.y
		if same_edge and Rules.paper_at(state, other) == paper:
			return other
	return cell


static func state_key(state: Dictionary) -> String:
	# Layer order affects hit testing, but either layer can always be selected.
	# Coordinates are unbounded by machine word size. Static terrain belongs to the level revision.
	var cells: Array = state.stacks.keys()
	cells.sort()
	var parts := PackedStringArray([str(state.size), str(state.entry)])
	for cell: Vector2i in cells:
		var stack: Array = state.stacks[cell]
		var mask := 0
		for paper: int in stack:
			mask |= 1 << paper
		parts.append("%d:%d" % [cell.y * state.size.x + cell.x, mask])
	var key := "|".join(parts)
	if state.has("plates"):
		for plate in state.plates:
			key += ":P1" if plate.open else ":P0"
	if state.has("turntable"):
		var rotor: Dictionary = state.turntable
		# Orientation is cosmetic. Pressure is already encoded by occupied cells.
		key += ":R" + str([rotor.pivot, rotor.button, rotor.sign])
	if state.has("wall_edges"):
		var edges: Array = state.wall_edges.keys()
		edges.sort()
		key += ":W" + str(edges)
	if state.has("scissors"):
		return key + ":" + Rules.Scissors.key(state)
	return key + ":" + Rules.Paper.link_key(state.links) if state.has("links") else key
