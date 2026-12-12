extends RefCounted
## Coordinates are zero-based (column, row). Empty holes means a full rectangle.

static func inside(state: Dictionary, cell: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO, state.size).has_point(cell)


static func is_valid_cell(state: Dictionary, cell: Vector2i) -> bool:
	return inside(state, cell) and not state.get("holes", {}).has(cell)


static func can_land(state: Dictionary, cell: Vector2i) -> bool:
	return is_valid_cell(state, cell) and not state.get("walls", {}).has(cell)


static func can_cross(state: Dictionary, cell: Vector2i) -> bool:
	return can_land(state, cell)


static func first_obstacle(state: Dictionary, start: Vector2i, target: Vector2i) -> Vector2i:
	assert(start.x == target.x or start.y == target.y)
	var step := (target - start).sign()
	var cell := start
	while cell != target:
		cell += step
		if cell == target:
			if not can_land(state, cell):
				return cell
		elif not can_cross(state, cell):
			return cell
	return Vector2i(-1, -1)


static func get_neighbors(state: Dictionary, cell: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if is_valid_cell(state, cell):
		for d: Vector2i in [Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN]:
			if is_valid_cell(state, cell + d):
				cells.append(cell + d)
	return cells


static func get_boundary_edges(state: Dictionary) -> Array[Vector4i]:
	var edges: Array[Vector4i] = []
	for y in state.size.y:
		for x in state.size.x:
			var cell := Vector2i(x, y)
			if not is_valid_cell(state, cell):
				continue
			for d: Vector2i in [Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN]:
				if not is_valid_cell(state, cell + d):
					edges.append(Vector4i(x, y, d.x, d.y))
	return edges
