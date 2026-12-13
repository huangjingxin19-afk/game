extends RefCounted
## Static interior fences. Keys are sorted pairs of grid vertices, unlike
## the cell-to-cell material bonds used by ScissorLinks.
const Links = preload("res://board/paper_links.gd")
const Shape = preload("res://board/board_shape.gd")


static func between(a: Vector2i, b: Vector2i) -> Vector4i:
	var start := a.max(b)
	var end := start + (Vector2i.DOWN if a.x != b.x else Vector2i.RIGHT)
	return Vector4i(start.x, start.y, end.x, end.y)


## A blade travels on grid lines. A tip blocks the next segment, not the last one.
static func at_vertex(state: Dictionary, vertex: Vector2i, direction: Vector2i) -> Vector4i:
	if state.has("wall_edges"):
		var side := Vector2i(-direction.y, direction.x)
		for d: Vector2i in [direction, side, -side]:
			var key := Links.edge(vertex, vertex + d)
			if state.wall_edges.has(key):
				return key
	return Vector4i.ZERO


static func configure(state: Dictionary, segments: Array) -> bool:
	if segments.is_empty():
		return true
	var edges := {}
	var vertices := Rect2i(Vector2i.ZERO, state.size + Vector2i.ONE)
	var bonds: Array = state.links if state.has("links") else Links.initial_links(state.stacks)
	for segment: Vector4i in segments:
		var a := Vector2i(segment.x, segment.y)
		var b := Vector2i(segment.z, segment.w)
		if not vertices.has_point(a) or not vertices.has_point(b) or (a.x == b.x) == (a.y == b.y):
			return false
		var d := (b - a).sign()
		while a != b:
			var pair := Links.crossing(a, d)
			if not Shape.is_valid_cell(state, Vector2i(pair.x, pair.y)) \
					or not Shape.is_valid_cell(state, Vector2i(pair.z, pair.w)):
				return false
			for layer: Dictionary in bonds:
				if layer.get(pair, false):
					return false
			edges[Links.edge(a, a+d)] = true
			a += d
	state.links = bonds
	state.wall_edges = edges
	return true


## Scan the pre-portal path. A connected pair moving side by side also
## sweeps its shared edge forward. An open slit or an identity link does not.
static func first_hit(state: Dictionary, paper: int, moves: Array) -> Vector4i:
	if not state.has("wall_edges"):
		return Vector4i.ZERO
	var walls: Dictionary = state.wall_edges
	var bonds: Dictionary = state.links[paper]
	var first := Vector4i.ZERO
	var earliest := INF
	for move: Dictionary in moves:
		var start: Vector2i = move.from
		var delta: Vector2i = move.to - start
		var step := delta.sign()
		var length := absi(delta.x) + absi(delta.y)
		var side := Vector2i.DOWN if step.x else Vector2i.RIGHT
		var joined: bool = bonds.get(Links.edge(start, start+side), false)
		var at := start
		for i in length:
			var fraction := float(i) / length
			if fraction >= earliest:
				break
			var next := at + step
			var edge := between(at, next)
			if not walls.has(edge):
				if not joined or not walls.has(between(next, next+side)):
					at = next
					continue
				edge = between(next, next+side)
			first = edge
			earliest = fraction
			break
	return first
