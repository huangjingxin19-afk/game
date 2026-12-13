extends RefCounted

const Shape = preload("res://board/board_shape.gd")
const Paper = preload("res://board/paper_links.gd")


static func configure(state: Dictionary, spec: Dictionary) -> String:
	if spec.plates.is_empty():
		return ""
	var occupied := {}
	var segments := {}
	var used := {}
	for id in spec.logs:
		var line: Vector4i = spec.logs[id]
		var a := Vector2i(line.x,line.y)
		var b := Vector2i(line.z,line.w)
		var d := (b-a).sign()
		segments[id] = []
		while a != b:
			var key := Paper.edge(a,a+d)
			if key in used:
				return "压板关墙段不可重叠"
			used[key] = true
			segments[id].append(key)
			a += d
	for plate in spec.plates:
		var cell: Vector2i = plate.cell
		if not Shape.is_valid_cell(state,cell) or cell in occupied or cell in state.stacks or cell == state.cutter:
			return "压板需要独立空格"
		occupied[cell] = true
		plate.edges = []
		for id in plate.gates:
			if id not in segments:
				return "找不到倒木 " + str(id)
			plate.edges.append_array(segments[id])
	state.plates = spec.plates
	return ""


static func trigger(state: Dictionary) -> Dictionary:
	var activated := []
	for i in state.plates.size():
		var plate: Dictionary = state.plates[i]
		if not plate.open and plate.cell in state.stacks:
			activated.append(i)
	if activated.is_empty():
		return {}
	var next := state.duplicate(true)
	for index in activated:
		var plate: Dictionary = next.plates[index]
		plate.open = true
		for edge in plate.edges:
			next.wall_edges.erase(edge)
	return {"kind":"vine","indices":activated,"state":next}
