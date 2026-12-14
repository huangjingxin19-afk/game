extends RefCounted
## Optional presentation for an already chosen paper, direction and distance.
## No trigger, move history or puzzle rules are owned by this object.
const Rules = preload("res://board/fold_rules.gd")
const Blower = preload("res://board/mechanisms/blower.gd")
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
	if theme not in ["ocean", "sky"]:
		return false
	var plan := Blower.preview(state, hit, direction, grade, color)
	if plan.is_empty():
		return false
	prepare_plan(state, theme, hit, direction, grade, plan)
	return true


func prepare_plan(state: Dictionary, theme: String, hit: Vector2i, direction: Vector2i,
		grade: int, plan: Dictionary) -> void:
	paper = plan.paper
	cells = plan.cells
	stationary = plan.stationary
	distance = plan.distance
	blocked_edge = plan.blocked_edge
	var walls: Dictionary = state.get("wall_edges", {})
	cell = hit
	axis = Vector2(direction)
	source = state
	flow = Tide.new() if theme == "ocean" else Gust.new()
	flow.power = grade
	if distance < grade:
		flow.stop_after = distance
	flow.gap = plan.gap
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
