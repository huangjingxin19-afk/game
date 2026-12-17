extends RefCounted

const Shape = preload("res://board/board_shape.gd")
const Scissors = preload("res://board/mechanisms/scissors.gd")
const Links = Scissors # Compatibility for older labs using Rules.Links.
const Walls = preload("res://board/mechanisms/walls.gd")
const Turntable = preload("res://board/mechanisms/turntable.gd")
const Resolver = preload("res://board/mechanisms/resolver.gd")
const Paper = preload("res://board/paper_links.gd")
const LABELS := ["青纸","橙纸","紫纸","黄纸"]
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
		direction: Vector2i, blocker := Callable(), recorded := -1) -> Dictionary:
	var result := {"valid": false, "reason": "no_paper", "moves": [], "cuts": [],
		"transfer_from": NONE, "transfer_to": NONE, "state": state, "steps": []}
	if paper_id not in range(LABELS.size()) or direction not in DIRECTIONS:
		return result
	if paper_at(state, start_cell, paper_id) != paper_id:
		return result

	var piece := {}
	if state.has("links"):
		piece = Paper.component(state.links[paper_id], start_cell)
	# Keep the full piece for settling forces and rebuilding bonds. Only the
	# grabbed branch may move when the stationary side joins two flaps.
	var branch := Paper.fold_piece(state, paper_id, start_cell, direction, piece)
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
		if not branch.is_empty() and not branch.has(cell):
			continue
		var target := cell + direction * (1 - 2 * offset)
		result.moves.append({"from": cell, "to": target, "final": target})
		if not outside and not Shape.inside(state, target):
			outside = true
			result.blocked_cell = target
			result.path_from = cell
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
				result.path_from = move.from
				return result

	return Resolver.settle(state, result, paper_id, piece, blocker, recorded)


static func matches(state: Dictionary, goals: Array) -> bool:
	var occupied := [0, 0, 0, 0]
	var helpers: Dictionary = state.get("helpers",{})
	for cell: Vector2i in state.stacks:
		for paper: int in state.stacks[cell]:
			if paper in helpers:
				continue
			if paper >= goals.size() or not goals[paper].has(cell):
				return false
			occupied[paper] += 1
	for color in goals.size():
		if occupied[color] != goals[color].size():
			return false
	return true
