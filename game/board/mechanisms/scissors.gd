extends "res://board/paper_links.gd"
const Shape = preload("res://board/board_shape.gd")
const Walls = preload("walls.gd")


static func configure(source: Dictionary, start: Vector2i, direction: Vector2i, trigger_range := -1) -> Dictionary:
	assert(absi(direction.x) + absi(direction.y) == 1)
	var state := source.duplicate(true)
	state.scissors = {"start": start, "direction": direction}
	if trigger_range >= 0:
		state.scissors.trigger_range = trigger_range
	if not state.has("links"):
		state.links = initial_links(state.stacks)
	return state


static func segment(state: Dictionary, vertex: Vector2i) -> Dictionary:
	var bond := crossing(vertex, state.scissors.direction)
	var a := Vector2i(bond.x, bond.y)
	var b := Vector2i(bond.z, bond.w)
	var colors := []
	var covered := false
	for color in state.stacks.get(a, []):
		if color in state.stacks.get(b, []):
			covered = true
			if state.links[color].get(bond, false):
				colors.append(color)
	return {"vertex": vertex, "bond": bond, "covered": covered, "colors": colors}


static func range_to_edge(state: Dictionary) -> int:
	var start: Vector2i = state.scissors.start
	var d: Vector2i = state.scissors.direction
	if not Rect2i(Vector2i.ZERO, state.size + Vector2i.ONE).has_point(start):
		return 0
	if d.x != 0:
		return state.size.x - start.x if d.x > 0 else start.x
	return state.size.y - start.y if d.y > 0 else start.y


static func sensor_length(state: Dictionary) -> int:
	var limit := range_to_edge(state)
	return clampi(state.scissors.get("trigger_range", limit), 0, limit)


static func wall_at(state: Dictionary, vertex: Vector2i, direction: Vector2i) -> Vector4i:
	return Walls.at_vertex(state, vertex, direction)


static func blocked(state: Dictionary, vertex: Vector2i, direction: Vector2i) -> bool:
	if wall_at(state, vertex, direction) != Vector4i.ZERO:
		return true
	var edge_cells := crossing(vertex, direction)
	for cell in [Vector2i(edge_cells.x, edge_cells.y), Vector2i(edge_cells.z, edge_cells.w)]:
		if Shape.inside(state, cell) and not Shape.can_cross(state, cell):
			return true
	return false


static func entry(state: Dictionary, blocker := Callable(), replay := false, before := {}) -> Dictionary:
	if not state.has("scissors"):
		return {}
	var vertex: Vector2i = state.scissors.start
	var d: Vector2i = state.scissors.direction
	var first := {}
	# Recorded strokes already passed the sensor applicable when they were played.
	var fresh: bool = state.scissors.get("new_crossing_only",false) and not before.is_empty()
	var distance := range_to_edge(state) if replay and not fresh else sensor_length(state)
	for i in distance:
		if blocked(state, vertex, d) or (blocker.is_valid() and blocker.call(state, vertex, d)):
			break
		var step := segment(state, vertex)
		if step.covered:
			if first.is_empty():
				first = step
			# A fresh bond wakes the crab for this continuous run only.
			for color in step.colors:
				if not fresh or not before.links[color].get(step.bond,false):
					return first
		elif not first.is_empty():
			if not fresh:
				break
			first = {}
		vertex += d
	return {}


static func sever(state: Dictionary, step: Dictionary) -> Dictionary:
	var next := state.duplicate(true)
	for color in step.colors:
		next.links[color].erase(step.bond)
		mark_cut(next,color,step.bond)
	return next


static func key(state: Dictionary) -> String:
	var bonds := link_key(state.links)
	if not state.has("scissors"):
		return bonds
	return "|".join([str(state.scissors.start), str(state.scissors.direction), str(sensor_length(state)), bonds])


## Only the rule layer samples blockers. Store bite descriptors, never a
## mutable session or a separate copy of the entire grid for each bite.
static func plan(landed: Dictionary, blocker: Callable, recorded: int, before := {}) -> Dictionary:
	if recorded == 0:
		return {}
	# A saved prefix already includes simulated blockers. Only static obstacles
	# are checked on replay. The sensor and blade share one sample per vertex.
	var sample := Callable()
	if recorded < 0 and blocker.is_valid():
		var samples := {}
		sample = func(grid: Dictionary, point: Vector2i, axis: Vector2i) -> bool:
			if not samples.has(point):
				samples[point] = blocker.call(grid, point, axis)
			return samples[point]
	var step := entry(landed, sample, recorded >= 0, before)
	if step.is_empty():
		return {}
	var next := landed.duplicate()
	next.links = landed.links.duplicate(true)
	if landed.has("cut_edges"):
		next.cut_edges = landed.cut_edges.duplicate(true)
	var d: Vector2i = landed.scissors.direction
	var bites := []
	var stop := "edge"
	var wall := Vector4i.ZERO
	var short_exit := false
	while step.covered:
		bites.append(step)
		for color in step.colors:
			next.links[color].erase(step.bond)
			mark_cut(next,color,step.bond)
		var vertex: Vector2i = step.vertex + d
		wall = wall_at(next,vertex,d)
		if wall != Vector4i.ZERO:
			stop = "wall"
			break
		if bites.size() == recorded:
			stop = "recorded"
			break
		step = segment(next, vertex)
		if not step.covered:
			short_exit = wall_at(next,vertex+d,d) != Vector4i.ZERO
			break
		if blocked(next,vertex,d) or (sample.is_valid() and sample.call(next,vertex,d)):
			stop = "blocked"
			break
	return {"kind":"scissors", "before":landed, "state":next, "bites":bites,
		"stop":stop, "edge":wall, "short_exit":short_exit}
