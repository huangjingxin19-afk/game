extends RefCounted
## One ray, one impulse per connected piece. Each tick is resolved simultaneously.
const Paper = preload("res://board/paper_links.gd")
const Shape = preload("res://board/board_shape.gd")
const Walls = preload("walls.gd")


static func preview(state: Dictionary, hit: Vector2i, direction: Vector2i, grade: int, color: int) -> Dictionary:
	if not state.stacks.has(hit) or (color >= 0 and color not in state.stacks[hit]):
		return {}
	var source := state.duplicate()
	if not source.has("links"):
		source.links = Paper.initial_links(state.stacks)
	return inspect_push(source,hit,direction,grade)


static func _pieces(state: Dictionary, lane: Array) -> Array:
	var seen := {}
	var groups := []
	# Scan the lane first so a long sheet takes its first contact as its anchor.
	for cell: Vector2i in lane + state.stacks.keys():
		for p: int in state.stacks.get(cell,[]):
			if seen.has(Vector3i(cell.x,cell.y,p)):
				continue
			var cells := Paper.component(state.links[p],cell)
			for at: Vector2i in cells:
				seen[Vector3i(at.x,at.y,p)] = true
			groups.append({"paper":p,"cells":cells,"anchor":cell,"direct":cell in lane,
				"distance":0,"start":-1,"blocked_edge":Vector4i.ZERO})
	return groups


static func _tick(state: Dictionary, groups: Array, d: Vector2i, tick: int) -> void:
	var occupied := {}
	var active := {}
	var blocked := {}
	# Carry the original contact through a stopped chain for presentation only.
	var contacts := {}
	var ahead := {}
	for i in groups.size():
		var g: Dictionary = groups[i]
		if g.direct:
			active[i] = true
		for pos: Vector2i in g.cells:
			var at := pos + d * int(g.distance)
			if not occupied.has(at):
				occupied[at] = []
			occupied[at].append(i)
	for i in groups.size():
		var g: Dictionary = groups[i]
		ahead[i] = {}
		var moves := []
		for pos: Vector2i in g.cells:
			var dest := pos + d * (int(g.distance)+1)
			if not Shape.can_land(state,dest) or dest == state.get("cutter",Vector2i(-1,-1)):
				blocked[i] = Vector4i.ZERO
				if not contacts.has(i):
					var kind := "edge" if not Shape.inside(state,dest) else "hole"
					if dest == state.get("cutter",Vector2i(-1,-1)) and Shape.inside(state,dest):
						kind = "cutter"
					contacts[i] = {"kind":kind,"edge":Walls.between(dest-d,dest)}
			moves.append({"from":pos,"to":dest})
			for j in occupied.get(dest,[]):
				if j!=i:
					ahead[i][j] = true
		var edge := Walls.first_hit(state,g.paper,moves)
		if edge!=Vector4i.ZERO:
			blocked[i] = edge
			contacts[i] = {"kind":"wall","edge":edge}
	# Back-propagate stops first. A pinned sheet cannot shove a neighbour.
	var changed := true
	while changed:
		changed = false
		for i in ahead:
			if blocked.has(i):
				continue
			for j in ahead[i]:
				if blocked.has(j):
					blocked[i] = blocked[j]
					contacts[i] = contacts[j]
					changed = true
					break
	var queue := active.keys()
	var cursor := 0
	while cursor < queue.size():
		var i: int = queue[cursor]
		cursor += 1
		if blocked.has(i):
			groups[i].blocked_edge = blocked[i]
			groups[i].contact = contacts[i]
			continue
		if groups[i].start < 0:
			groups[i].start = tick
		groups[i].distance += 1
		for j in ahead[i]:
			if not active.has(j):
				active[j] = true
				queue.append(j)


static func inspect_push(state: Dictionary, hit: Vector2i, d: Vector2i, grade: int) -> Dictionary:
	if d not in [Vector2i.RIGHT,Vector2i.LEFT,Vector2i.UP,Vector2i.DOWN] or grade not in range(1,4):
		return {}
	var lane := channel(state,hit,d)
	var groups := _pieces(state,lane)
	for tick in grade:
		_tick(state,groups,d,tick)
	return _plan(state,hit,d,lane,groups)


static func channel(state: Dictionary, hit: Vector2i, d: Vector2i) -> Array:
	if d == Vector2i.ZERO:
		return []
	var first := hit
	while Shape.can_cross(state,first-d):
		first -= d
	var lane := []
	var at := first
	var walls: Dictionary = state.get("wall_edges",{})
	while Shape.can_cross(state,at):
		lane.append(at)
		if walls.has(Walls.between(at,at+d)):
			break
		at += d
	return lane


static func _plan(state: Dictionary, hit: Vector2i, d: Vector2i, lane: Array, groups: Array) -> Dictionary:
	var stationary: Dictionary = state.stacks.duplicate(true)
	var affected := []
	var moves := []
	var impact := Vector4i.ZERO
	var primary := {}
	for g in groups:
		if not g.direct and g.distance==0:
			continue
		affected.append(g)
		if primary.is_empty() or (g.cells.has(hit) and g.paper==state.stacks[hit].back()):
			primary = g
		if g.blocked_edge!=Vector4i.ZERO:
			impact = g.blocked_edge
		for pos: Vector2i in g.cells:
			stationary[pos].erase(g.paper)
			if stationary[pos].is_empty():
				stationary.erase(pos)
			var dest := pos + d * int(g.distance)
			moves.append({"from":pos,"final":dest,"to":dest,"paper":g.paper})
	if primary.is_empty():
		return {}
	return {"paper":primary.paper,"cells":primary.cells,"distance":primary.distance,
		"stationary":stationary,"moves":moves,"groups":affected,"lane":lane,
		"blocked_edge":impact,"gap":lane.find(affected[0].anchor)}
