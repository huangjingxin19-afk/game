extends RefCounted
## Physical bonds and non-local identity links shared by all paper mechanics.

static func edge(a: Vector2i, b: Vector2i) -> Vector4i:
	if b < a:
		return Vector4i(b.x, b.y, a.x, a.y)
	return Vector4i(a.x, a.y, b.x, b.y)


static func component(links: Dictionary, start: Vector2i, direction := Vector2i.ZERO) -> Dictionary:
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
			var delta := other - start
			if delta.x * direction.x + delta.y * direction.y > 0:
				continue
			if not seen.has(other):
				seen[other] = true
				pending.append(other)
	return seen


## Only a slit inside this piece changes the usual whole-sheet fold.
## Keep intact concave sheets and non-local portal identities unchanged.
static func fold_piece(state: Dictionary, color: int, start: Vector2i, direction: Vector2i,
		piece: Dictionary) -> Dictionary:
	if not state.has("scissors"):
		return piece
	var links: Dictionary = state.links[color]
	for cell: Vector2i in piece:
		for d: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
			if piece.has(cell + d) and not links.has(edge(cell, cell + d)):
				return component(links, start, direction)
	return piece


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


static func initial_links(stacks: Dictionary) -> Array:
	var links := [{}, {}]
	for stack: Array in stacks.values():
		while links.size() <= stack.max():
			links.append({})
	for color in links.size():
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


# Visual history only. A missing link can also be a natural notch.
# Saves reconstruct these edges from recorded bites; hints depend only on links.
static func mark_cut(state: Dictionary, color: int, bond: Vector4i) -> void:
	if not state.has("cut_edges"):
		state.cut_edges = {}
	if not state.cut_edges.has(color):
		state.cut_edges[color] = {}
	state.cut_edges[color][bond] = true


static func move_cuts(state: Dictionary, color: int, destinations: Dictionary) -> void:
	if not state.get("cut_edges", {}).has(color):
		return
	var marks: Dictionary = state.cut_edges[color]
	state.cut_edges.erase(color)
	for bond: Vector4i in marks:
		var a := Vector2i(bond.x, bond.y)
		var b := Vector2i(bond.z, bond.w)
		a = destinations.get(a,a)
		b = destinations.get(b,b)
		var dist := (a-b).abs()
		if a.x >= 0 and b.x >= 0 and dist.x + dist.y == 1 and not state.links[color].has(edge(a,b)):
			mark_cut(state,color,edge(a,b))
	if state.cut_edges.is_empty():
		state.erase("cut_edges")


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
	# A folded corner filling a notch closes the fourth side of the same
	# physical square. Never bridge a previous slit, sibling or portal link.
	if before.has("scissors"):
		_close_folded_notches(before, color, moves, piece, destinations, links)
	preserve_identity(links, survivors)
	after.links[color] = links
	move_cuts(after, color, destinations)


static func _close_folded_notches(before: Dictionary, color: int, moves: Array,
		piece: Dictionary, destinations: Dictionary, links: Dictionary) -> void:
	var joins := {}
	for move: Dictionary in moves:
		var a: Vector2i = move.final
		if a.x < 0 or a != move.to or color in before.stacks.get(a, []):
			continue
		for d in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			var b: Vector2i = a + d
			if not piece.has(b) or destinations.has(b) or links.has(edge(a,b)):
				continue
			var vertex: Vector2i = a.max(b)
			var tangent := Vector2i(absi(d.y),absi(d.x))
			if before.get("wall_edges",{}).has(edge(vertex,vertex+tangent)):
				continue
			var side := Vector2i(-d.y,d.x)
			for offset: Vector2i in [side,-side]:
				if links.get(edge(a,a+offset),false) and links.get(edge(a+offset,b+offset),false) \
						and links.get(edge(b+offset,b),false):
					joins[edge(a,b)] = true
					break
	links.merge(joins)


## Keep the original sorted encoding so existing solver tables remain usable.
static func link_key(layers: Array) -> String:
	var parts := PackedStringArray()
	for links: Dictionary in layers:
		var keys := links.keys()
		keys.sort()
		for bond: Vector4i in keys:
			parts.append(str(bond) + str(links[bond]))
		parts.append("/")
	return "|".join(parts)


static func crossing(vertex: Vector2i, d: Vector2i) -> Vector4i:
	var cell := vertex + Vector2i(mini(d.x, 0), mini(d.y, 0))
	return edge(cell, cell + (Vector2i.UP if d.x else Vector2i.LEFT))
