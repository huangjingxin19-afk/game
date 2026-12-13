extends RefCounted

const Shape = preload("res://board/board_shape.gd")
const Links = preload("res://board/scissor_links.gd")
const Walls = preload("res://board/wall_edges.gd")
const Turntable = preload("res://board/turntable.gd")
const CYAN := 0
const ORANGE := 1
const AUTO := -1
const FIXED_PORTAL := -2
const NONE := Vector2i(-1, -1)
const DIRECTIONS := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]


static func new_state(board_size: Vector2i, cyan: Array, orange: Array, cutter: Vector2i = NONE,
		portal_owner: int = CYAN, entry: Vector2i = NONE, exit: Vector2i = NONE) -> Dictionary:
	var stacks := {}
	for cell in cyan:
		stacks[cell] = [CYAN]
	for cell in orange:
		if stacks.has(cell):
			stacks[cell].append(ORANGE)
		else:
			stacks[cell] = [ORANGE]
	return {"size": board_size, "stacks": stacks, "cutter": cutter,
		"portal_owner": portal_owner, "entry": entry, "exit": exit}


static func paper_at(state: Dictionary, cell: Vector2i, mode: int = AUTO) -> int:
	var stack: Array = state.stacks.get(cell, [])
	if stack.is_empty():
		return AUTO
	if mode == AUTO:
		return stack.back()
	return mode if stack.has(mode) else AUTO


static func resolve_fold(state: Dictionary, paper_id: int, start_cell: Vector2i,
		direction: Vector2i) -> Dictionary:
	var result := {"valid": false, "reason": "no_paper", "moves": [], "cuts": [],
		"transfer_from": NONE, "transfer_to": NONE, "state": state}
	if paper_id not in [CYAN, ORANGE] or direction not in DIRECTIONS:
		return result
	if paper_at(state, start_cell, paper_id) != paper_id:
		return result

	var piece := {}
	if state.has("links"):
		piece = Links.component(state.links[paper_id], start_cell)
	var stays := false
	var outside := false
	for cell: Vector2i in state.stacks:
		if not state.stacks[cell].has(paper_id) or (not piece.is_empty() and not piece.has(cell)):
			continue
		var delta := cell - start_cell
		var offset := delta.x * direction.x + delta.y * direction.y
		if offset > 0:
			stays = true
			continue
		var target := cell + direction * (1 - 2 * offset)
		result.moves.append({"from": cell, "to": target, "final": target})
		outside = outside or not Shape.inside(state, target)
	if outside or not stays:
		result.reason = "out_of_bounds" if outside else "one_side"
		return result

	if state.has("wall_edges"):
		var edge := Walls.first_hit(state, paper_id, result.moves)
		if edge != Vector4i.ZERO:
			result.reason = "wall"
			result.blocked_edge = edge
			return result
	if state.has("holes") or state.has("walls"):
		for move: Dictionary in result.moves:
			var hit := Shape.first_obstacle(state, move.from, move.to)
			if hit != NONE:
				result.reason = "wall" if Shape.is_valid_cell(state, hit) else "hole"
				result.blocked_cell = hit
				return result

	var next := state.duplicate(true)
	for move: Dictionary in result.moves:
		var stack: Array = next.stacks[move.from]
		stack.erase(paper_id)
		if stack.is_empty():
			next.stacks.erase(move.from)
	for move: Dictionary in result.moves:
		var carries_entry: bool = paper_id == state.portal_owner and move.from == state.entry
		if move.to == state.cutter:
			result.cuts.append(move.to)
			move.final = NONE
			if carries_entry:
				next.entry = NONE
		elif carries_entry:
			next.entry = move.to
		elif paper_id != state.portal_owner and state.entry != NONE and move.to == state.entry:
			if not Shape.can_land(state, state.exit):
				result.reason = "invalid_exit"
				return result
			result.transfer_from = move.to
			result.transfer_to = state.exit
			move.final = state.exit

	for move: Dictionary in result.moves:
		if move.final == NONE:
			continue
		var stack: Array = next.stacks.get(move.final, [])
		stack.erase(paper_id)
		stack.append(paper_id)
		next.stacks[move.final] = stack
	if next.has("links"):
		Links.after_fold(state, next, paper_id, result.moves, piece)
	if next.has("turntable"):
		var turn := Turntable.resolve(state, next, paper_id, piece, result.moves)
		if not turn.is_empty():
			if not turn.valid:
				result.reason = turn.reason
				return result
			next = turn.state
			turn.erase("state")
			result.turn = turn
	result.valid = true
	result.reason = ""
	result.state = next
	return result


static func matches(state: Dictionary, goals: Array) -> bool:
	var occupied := [0, 0]
	for cell: Vector2i in state.stacks:
		for paper: int in state.stacks[cell]:
			if not goals[paper].has(cell):
				return false
			occupied[paper] += 1
	return occupied[CYAN] == goals[CYAN].size() and occupied[ORANGE] == goals[ORANGE].size()
