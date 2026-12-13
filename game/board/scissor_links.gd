extends RefCounted
## Per-color material bonds. Nonlocal identity links survive portals and trimming.

const Shape = preload("res://board/board_shape.gd")


static func edge(a: Vector2i, b: Vector2i) -> Vector4i:
	if b < a:
		return Vector4i(b.x, b.y, a.x, a.y)
	return Vector4i(a.x, a.y, b.x, b.y)


static func component(links: Dictionary, start: Vector2i) -> Dictionary:
	var seen := {start: true}
	var pending := [start]
	while not pending.is_empty():
		var cell: Vector2i = pending.pop_back()
		for key: Vector4i in links:
			var a := Vector2i(key.x, key.y)
			var b := Vector2i(key.z, key.w)
			if a != cell and b != cell:
				continue
			var other := b if cell == a else a
			if not seen.has(other):
				seen[other] = true
				pending.append(other)
	return seen


static func preserve_identity(links: Dictionary, cells: Array) -> void:
	if cells.is_empty():
		return
	cells.sort()
	var root: Vector2i = cells[0]
	var seen := component(links, root)
	for cell: Vector2i in cells:
		if not seen.has(cell):
			links[edge(root, cell)] = false
			seen.merge(component(links, cell))


static func configure(source: Dictionary, start: Vector2i, direction: Vector2i, trigger_range := -1) -> Dictionary:
	assert(absi(direction.x) + absi(direction.y) == 1)
	var state := source.duplicate(true)
	state.scissors = {"start": start, "direction": direction}
	if trigger_range >= 0:
		state.scissors.trigger_range = trigger_range
	if not state.has("links"):
		state.links = initial_links(state.stacks)
	return state


static func initial_links(stacks: Dictionary) -> Array:
	var links := [{}, {}]
	for color in 2:
		var cells := []
		for cell: Vector2i in stacks:
			if color not in stacks[cell]:
				continue
			cells.append(cell)
			for d in [Vector2i.RIGHT, Vector2i.DOWN]:
				if color in stacks.get(cell + d, []):
					links[color][edge(cell, cell + d)] = true
		preserve_identity(links[color], cells)
	return links


static func after_fold(before: Dictionary, after: Dictionary, color: int, moves: Array, piece: Dictionary) -> void:
	var destinations := {}
	var teleported := {}
	for move: Dictionary in moves:
		destinations[move.from] = move.final
		if move.to != move.final:
			teleported[move.from] = true
	var links := {}
	for key: Vector4i in before.links[color]:
		var a := Vector2i(key.x, key.y)
		var b := Vector2i(key.z, key.w)
		var u: Vector2i = destinations.get(a, a)
		var v: Vector2i = destinations.get(b, b)
		if u == v or u.x < 0 or v.x < 0:
			continue
		var bond := edge(u, v)
		var delta := (u - v).abs()
		var physical: bool = before.links[color][key] and delta.x + delta.y == 1 \
			and not teleported.has(a) and not teleported.has(b)
		links[bond] = physical or links.get(bond, false)
	var survivors := []
	for cell: Vector2i in piece:
		var target: Vector2i = destinations.get(cell, cell)
		if target.x >= 0 and target not in survivors:
			survivors.append(target)
	preserve_identity(links, survivors)
	after.links[color] = links


static func crossing(vertex: Vector2i, d: Vector2i) -> Vector4i:
	var cell := vertex + Vector2i(mini(d.x, 0), mini(d.y, 0))
	return edge(cell, cell + (Vector2i.UP if d.x else Vector2i.LEFT))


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
	if state.has("wall_edges"):
		# Reaching a wall tip keeps the completed segment. Never start the next one.
		var side := Vector2i(-direction.y, direction.x)
		for d: Vector2i in [direction, side, -side]:
			var segment_key := edge(vertex, vertex + d)
			if state.wall_edges.has(segment_key):
				return segment_key
	return Vector4i.ZERO


static func blocked(state: Dictionary, vertex: Vector2i, direction: Vector2i) -> bool:
	if wall_at(state, vertex, direction) != Vector4i.ZERO:
		return true
	var edge_cells := crossing(vertex, direction)
	for cell in [Vector2i(edge_cells.x, edge_cells.y), Vector2i(edge_cells.z, edge_cells.w)]:
		if Shape.inside(state, cell) and not Shape.can_cross(state, cell):
			return true
	return false


static func entry(state: Dictionary, blocker := Callable(), replay := false) -> Dictionary:
	if not state.has("scissors"):
		return {}
	var vertex: Vector2i = state.scissors.start
	var d: Vector2i = state.scissors.direction
	var first := {}
	# Recorded strokes already passed the sensor applicable when they were played.
	var distance := range_to_edge(state) if replay else sensor_length(state)
	for i in distance:
		if blocked(state, vertex, d) or (blocker.is_valid() and blocker.call(state, vertex, d)):
			break
		var step := segment(state, vertex)
		if step.covered:
			if first.is_empty():
				first = step
			if not step.colors.is_empty():
				return first
		elif not first.is_empty():
			break
		vertex += d
	return {}


static func sever(state: Dictionary, step: Dictionary) -> Dictionary:
	var next := state.duplicate(true)
	for color in step.colors:
		next.links[color].erase(step.bond)
	return next


static func key(state: Dictionary) -> String:
	var parts := []
	if state.has("scissors"):
		parts.append_array([str(state.scissors.start), str(state.scissors.direction), str(sensor_length(state))])
	for links: Dictionary in state.links:
		var keys := links.keys()
		keys.sort()
		for bond: Vector4i in keys:
			parts.append(str(bond) + str(links[bond]))
		parts.append("/")
	return "|".join(parts)
