extends RefCounted
## Optional presentation for an already chosen paper, direction and distance.
## No trigger, move history or puzzle rules are owned by this object.
const Rules = preload("res://board/fold_rules.gd")
const Flow = preload("res://presentation/blower/flow_base.gd")
const Tide = preload("res://presentation/blower/tide.gd")
const Gust = preload("res://presentation/blower/gust.gd")
const Cue = preload("res://presentation/blower/cue.gd")
const PaperMesh = preload("res://presentation/blower/paper_mesh.gd")
var flow: Flow
var distance := 0
var blocked_edge := Vector4i.ZERO
var impact_time := -1.0
var cue := Cue.new()
var cells := {}
var stationary := {}
var cell: Vector2i
var paper: int
var axis: Vector2
var frame := Transform2D.IDENTITY
var inverse := Transform2D.IDENTITY
var time := 0.0
var light := 0.0
var armed := false
var paused := false
var speed := 1.0
var source: Dictionary


func prepare(state: Dictionary, theme: String, hit: Vector2i, direction: Vector2i,
		grade: int, color: int) -> bool:
	if color not in [Rules.AUTO, Rules.CYAN, Rules.ORANGE]:
		return false
	if theme not in ["ocean", "sky"] or direction not in Rules.DIRECTIONS or grade < 1 or grade > 3:
		return false
	paper = Rules.paper_at(state, hit, color)
	if paper not in [Rules.CYAN, Rules.ORANGE]:
		return false
	cell = hit
	axis = Vector2(direction)
	source = state
	stationary = state.stacks.duplicate(true)
	# Teleported cells retain their identity. Only explicit links split a sheet.
	var linked := state.has("links")
	var piece := Rules.Links.component(state.links[paper], hit) if linked else {}
	for pos: Vector2i in state.stacks:
		if not state.stacks[pos].has(paper) or (linked and not piece.has(pos)):
			continue
		cells[pos] = true
		stationary[pos].erase(paper)
		if stationary[pos].is_empty():
			stationary.erase(pos)
	# Resolve the whole sheet one step at a time. A wall can stop it before
	# a farther hole or rim. Neither of those is a valid preview on its own.
	var walls: Dictionary = state.get("wall_edges", {})
	distance = grade
	# In a tie, show the impact along the selected line of force.
	var lanes: Array = cells.keys()
	if not walls.is_empty():
		lanes.sort_custom(func(a: Vector2i, b: Vector2i):
			return a.distance_squared_to(hit) < b.distance_squared_to(hit))
	for n in range(1, grade + 1):
		if not walls.is_empty():
			var moves := []
			for pos: Vector2i in lanes:
				moves.append({"from": pos, "to": pos + direction * n})
			blocked_edge = Rules.Walls.first_hit(state, paper, moves)
			if blocked_edge != Vector4i.ZERO:
				distance = n - 1
				break
		for pos: Vector2i in cells:
			if not Rules.Shape.can_land(state, pos + direction * n):
				return false
	flow = Tide.new() if theme == "ocean" else Gust.new()
	flow.power = grade
	if distance < grade:
		flow.stop_after = distance
	var upstream := hit - direction
	while Rules.Shape.can_cross(state, upstream):
		if walls.has(Rules.Walls.between(upstream, upstream + direction)):
			return false
		if state.stacks.has(upstream):
			return false
		flow.gap += 1
		upstream -= direction
	var tangent := Vector2i(direction.y, -direction.x)
	# Only the contiguous exposed part of this edge lights up.
	for sign_x in [-1, 1]:
		var next := hit + tangent * int(sign_x)
		while cells.has(next) and not cells.has(next - direction) and not walls.has(Rules.Walls.between(next, next-direction)):
			if sign_x < 0:
				flow.left -= Flow.UNIT
			else:
				flow.right += Flow.UNIT
			next += tangent * int(sign_x)
	flow.sample_time(-1)
	return true


func advance(delta: float) -> bool:
	if paused or flow.elapsed >= flow.duration():
		return false
	var step := delta * speed
	time += step
	light = move_toward(light, 1.0 if armed else 0.0, step * 5)
	if flow.elapsed >= 0:
		flow.sample_time(flow.elapsed + step)
		if blocked_edge != Vector4i.ZERO and flow.elapsed >= flow.contact() and flow.travel >= distance:
			impact_time = impact_time + step if impact_time >= 0 else 0.0
	return true


func start() -> void:
	paused = false
	flow.sample_time(0)


func _surface(point: Vector2) -> Vector2:
	var projected := frame * flow.surface(inverse * point)
	if blocked_edge != Vector4i.ZERO:
		# Pin the leading edge as it makes contact, keeping the ripple upstream.
		var beyond := (projected - point).dot(axis) - (distance - flow.travel) * frame.y.length()
		projected -= axis * maxf(0, beyond)
	return projected.round()


func draw(board) -> void:
	var tile: float = board.tile()
	var center: Vector2 = board._center(cell)
	var scale := tile / Flow.UNIT
	var origin := center - axis * tile * 0.5
	frame = Transform2D(Vector2(axis.y, -axis.x) * scale, axis * scale, origin)
	inverse = frame.affine_inverse()
	# Room between the rim and the surrounding HUD, in the effect's local grid.
	var edge := origin - axis * tile * flow.gap
	var available := edge.dot(axis) - minf(0.0, Vector2(board.size).dot(axis))
	flow.margin = clampf((available-6)/scale, 12, 44 if flow is Tide else 100)
	if flow.elapsed < 0:
		board._draw_papers(source.stacks)
	else:
		board._draw_papers(stationary)
		var offset := axis * roundf(flow.travel * tile)
		PaperMesh.shadows(board, cells, offset, flow.lift, _surface)
		board.draw_set_transform_matrix(frame)
		flow.draw_back(board)
		board.draw_set_transform(Vector2.ZERO)
		PaperMesh.draw(board, cells, offset, flow.lift, _surface, paper, axis, center, flow.moving)
		board.draw_set_transform_matrix(frame)
		flow.draw_front(board)
	if flow.elapsed < 0.24:
		board.draw_set_transform_matrix(frame)
		cue.draw(board, flow is Tide, time, light, 1-smoothstep(0, 0.24, flow.elapsed),
			flow.gap, flow.left, flow.right)
	board.draw_set_transform(Vector2.ZERO)
