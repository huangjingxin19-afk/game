extends RefCounted
## Pure turn resolution, shared by gestures, progress replay and the solver.
const Links = preload("res://board/paper_links.gd")
const Shape = preload("res://board/board_shape.gd")
const Walls = preload("res://board/mechanisms/walls.gd")
const NONE := Vector2i(-1,-1)


static func configure(state: Dictionary, pivot: Vector2i, button: Vector2i, clockwise: bool, eject := false) -> bool:
	if eject and (button != NONE or pivot == NONE):
		return false
	if pivot == NONE:
		return button == NONE
	var area := Rect2i(pivot - Vector2i.ONE, Vector2i(2,2) if eject else Vector2i(3,3))
	if eject and _touches(area, state.stacks):
		return false
	for x in range(area.position.x, area.end.x):
		for y in range(area.position.y, area.end.y):
			if not Shape.can_land(state, Vector2i(x,y)):
				return false
	if button != NONE and (not Shape.can_land(state, button) or area.has_point(button)):
		return false
	for edge: Vector4i in state.get("wall_edges", {}):
		var a := Vector2i(edge.x, edge.y)
		var pair := Links.crossing(a, Vector2i(edge.z,edge.w) - a)
		if area.has_point(Vector2i(pair.x,pair.y)) and area.has_point(Vector2i(pair.z,pair.w)):
			return false
	state.turntable = {"pivot":pivot, "button":button, "sign":1 if clockwise else -1, "phase":0}
	if eject:
		state.turntable.eject = true
	if not state.has("links"):
		state.links = Links.initial_links(state.stacks)
	return true


static func _touches(area: Rect2i, cells: Dictionary) -> bool:
	for cell: Vector2i in cells:
		if area.has_point(cell):
			return true
	return false


static func _landed_piece(before_piece: Dictionary, moves: Array, links: Dictionary) -> Dictionary:
	var remaining := before_piece.duplicate()
	for move: Dictionary in moves:
		remaining.erase(move.from)
	for move: Dictionary in moves:
		if move.final != NONE:
			remaining[move.final] = true
	return {} if remaining.is_empty() else Links.component(links, remaining.keys()[0])


static func _blocked(cell: Vector2i, origin: Vector2i, edge := Vector4i.ZERO) -> Dictionary:
	var failure := {"valid":false, "reason":"turn_blocked", "blocked_cell":cell, "path_from":origin}
	if edge != Vector4i.ZERO:
		failure.impact_edge = edge
	return failure


static func _exit_blocked(at: Vector2i, origin: Vector2i, cause: String, wall := Vector4i.ZERO) -> Dictionary:
	var failure := _blocked(at,origin,wall)
	failure.exit_obstacle = cause
	return failure


static func _vortex(area: Rect2i, landed: Dictionary, color: int, piece: Dictionary, moves: Array) -> Dictionary:
	if _touches(area, piece):
		return {}
	if not _touches(area, _landed_piece(piece, moves, landed.links[color])):
		return {}
	# Entry is edge-triggered. Once active, the current catches every touching piece.
	return _collect(area, landed, false)


static func _pinwheel(area: Rect2i, before: Dictionary, landed: Dictionary, button: Vector2i) -> Dictionary:
	if before.stacks.has(button) == landed.stacks.has(button):
		return {}
	return _collect(area, landed, true)


static func _collect(area: Rect2i, landed: Dictionary, require_inside: bool) -> Dictionary:
	var moving := []
	for layer in landed.links:
		moving.append({})
	var overhang := {}
	for cell: Vector2i in landed.stacks:
		if not area.has_point(cell):
			continue
		for layer: int in landed.stacks[cell]:
			if moving[layer].has(cell):
				continue
			var part := Links.component(landed.links[layer], cell)
			for other: Vector2i in part:
				if require_inside and not area.has_point(other):
					overhang[other] = true
			moving[layer].merge(part)
	if not overhang.is_empty():
		var first: Vector2i = overhang.keys()[0]
		var failure := _blocked(first, first)
		failure.overhang = overhang
		return failure
	return {"moving": moving}


static func resolve(before: Dictionary, landed: Dictionary, color: int, piece: Dictionary, moves: Array) -> Dictionary:
	var device: Dictionary = landed.turntable
	var pivot: Vector2i = device.pivot
	var eject: bool = device.get("eject",false)
	var area := Rect2i(pivot - Vector2i.ONE, Vector2i(2,2) if eject else Vector2i(3,3))
	var trigger := _vortex(area, landed, color, piece, moves) if device.button == NONE \
		else _pinwheel(area, before, landed, device.button)
	if not trigger.has("moving"):
		return trigger
	return _rotate(landed, trigger.moving, area, (moves[0].to - moves[0].from).sign() if eject else Vector2i.ZERO)


# A completed wave may deliver multiple connected pieces, including passengers.
# Use the wave heading, not the player's original fold, for this launch.
static func after_wave(landed: Dictionary) -> Dictionary:
	if not landed.get("turntable",{}).get("eject",false):
		return {}
	var area := Rect2i(landed.turntable.pivot - Vector2i.ONE, Vector2i(2,2))
	if not _touches(area, landed.stacks):
		return {}
	return _rotate(landed, _collect(area,landed,false).moving, area, landed.wave.direction)


static func _rotate(landed: Dictionary, moving: Array, area: Rect2i, direction: Vector2i) -> Dictionary:
	var device: Dictionary = landed.turntable
	var pivot: Vector2i = device.pivot
	var eject: bool = device.get("eject",false)
	var after := landed.duplicate(true)
	var stationary: Dictionary = after.stacks
	var cargo := {}
	var targets := {}
	var contact := pivot
	var center := Vector2.ZERO
	for cell: Vector2i in landed.stacks:
		for layer: int in landed.stacks[cell]:
			if not moving[layer].has(cell):
				continue
			if not cargo.has(cell):
				cargo[cell] = []
				center += Vector2(cell)
				if area.has_point(cell):
					contact = cell
			cargo[cell].append(layer)
			stationary[cell].erase(layer)
			if stationary[cell].is_empty():
				stationary.erase(cell)
	# Rotate the original stacks as a unit. The animated suction never enters the grid math.
	var rest := stationary.duplicate(true)
	var carries := false
	var axis := Vector2(pivot) - (Vector2(0.5,0.5) if eject else Vector2.ZERO)
	var obstruction := _arc_hit(landed, cargo, axis, device.sign)
	if not obstruction.is_empty():
		return obstruction
	for cell: Vector2i in cargo:
		var d := Vector2(cell) - axis
		targets[cell] = Vector2i(axis + Vector2(-d.y,d.x) * int(device.sign))
	var shift := Vector2i.ZERO
	if eject:
		var out := Vector2i(-direction.y,direction.x) * int(device.sign)
		while true:
			var wet := false
			for cell: Vector2i in cargo:
				var at: Vector2i = targets[cell] + shift
				var origin: Vector2i = targets[cell]
				if not Shape.can_land(landed,at) or at == landed.cutter:
					return _exit_blocked(at,origin,"obstacle" if Shape.inside(landed,at) else "outside")
				for layer in cargo[cell]:
					if layer in rest.get(at,[]):
						return _exit_blocked(at,origin,"paper")
					for d: Vector2i in [Vector2i.RIGHT,Vector2i.DOWN]:
						if landed.links[layer].get(Links.edge(cell,cell+d),false):
							var side := Walls.between(at,targets[cell+d]+shift)
							if landed.get("wall_edges",{}).has(side):
								return _exit_blocked(at,origin,"wall",side)
				if shift != Vector2i.ZERO:
					var edge := Walls.between(at-out,at)
					if landed.get("wall_edges",{}).has(edge):
						return _exit_blocked(at,at-out,"wall",edge)
				wet = wet or area.has_point(at)
			if not wet:
				break
			shift += out
	for cell: Vector2i in cargo:
		var target: Vector2i = targets[cell] + shift
		if not Shape.can_land(landed, target) or target == landed.cutter:
			return _blocked(target, cell)
		if not stationary.has(target):
			stationary[target] = []
		for layer: int in cargo[cell]:
			if layer in stationary[target]:
				return _blocked(target, cell)
			stationary[target].append(layer)
			if cell == landed.entry and layer == landed.portal_owner:
				after.entry = target
				carries = true
		targets[cell] = target
	for layer in moving.size():
		if moving[layer].is_empty():
			continue
		var rotated := {}
		for edge: Vector4i in landed.links[layer]:
			var a := Vector2i(edge.x,edge.y)
			var b := Vector2i(edge.z,edge.w)
			if moving[layer].has(a):
				a = targets[a]
				b = targets[b]
			if landed.links[layer][edge] and landed.get("wall_edges",{}).has(Walls.between(a,b)):
				return _blocked(a, Vector2i(edge.x,edge.y), Walls.between(a,b))
			rotated[Links.edge(a,b)] = landed.links[layer][edge]
		after.links[layer] = rotated
		if after.get("cut_edges",{}).has(layer):
			var destinations := {}
			for cell: Vector2i in moving[layer]:
				destinations[cell] = targets[cell]
			Links.move_cuts(after,layer,destinations)
	after.turntable.phase = posmod(int(device.phase) + int(device.sign), 4)
	var inward := (axis - center / maxf(1,cargo.size())).normalized()
	return {"valid":true, "state":after, "landed":landed, "cargo":cargo, "rest":rest,
		"targets":targets, "shift":shift, "inward":inward, "contact":contact, "carries":carries}


## Follow each cell centre through the quarter-circle, checking both lanes
## at a diagonal corner. Sample spacing never exceeds a quarter tile.
static func _arc_hit(state: Dictionary, cargo: Dictionary, pivot: Vector2, spin: int) -> Dictionary:
	var walls: Dictionary = state.get("wall_edges", {})
	for cell: Vector2i in cargo:
		var radius := Vector2(cell)-pivot
		var last := cell
		var count := maxi(1, ceili(radius.length() * TAU))
		for i in range(1,count+1):
			var point := radius.rotated(spin * PI * 0.5 * i / count)
			var at := Vector2i((pivot + point).round()) if state.turntable.get("eject",false) else Vector2i(pivot + point.round())
			if at == last:
				continue
			if not Shape.can_land(state,at):
				return _blocked(at, cell)
			if at.x != last.x and at.y != last.y:
				for mid: Vector2i in [Vector2i(last.x,at.y),Vector2i(at.x,last.y)]:
					if not Shape.can_land(state,mid):
						return _blocked(mid, cell)
					for edge: Vector4i in [Walls.between(last,mid), Walls.between(mid,at)]:
						if walls.has(edge):
							return _blocked(mid, cell, edge)
			elif walls.has(Walls.between(last,at)):
				return _blocked(at, cell, Walls.between(last,at))
			last = at
	return {}
