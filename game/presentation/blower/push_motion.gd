extends RefCounted
## One advancing front drives all participating sheets.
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
var contacts := {}
var stops := {}
var button_travel := -1.0
var cue := Cue.new()
var cells := {}
var stationary := {}
var groups := []
var lane := []
var impact_at := 0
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
	groups = plan.groups
	lane = plan.lane
	cell = groups[0].anchor
	impact_at = grade
	impact_time = -1.0
	var reach := 0
	for group in groups:
		var finish := maxi(0,group.start)+int(group.distance)
		reach = maxi(reach,finish)
		if group.blocked_edge != Vector4i.ZERO:
			impact_at = mini(impact_at,finish)
	axis = Vector2(direction)
	source = state
	flow = Tide.new() if theme == "ocean" else Gust.new()
	flow.power = grade
	if reach < grade:
		flow.stop_after = reach
	flow.gap = plan.gap
	var tangent := Vector2i(direction.y, -direction.x)
	# Only the contiguous exposed part of this edge lights up.
	for sign_x in [-1, 1]:
		var next := cell + tangent * int(sign_x)
		while groups[0].cells.has(next) and not groups[0].cells.has(next - direction) and not walls.has(Rules.Walls.between(next, next-direction)):
			if sign_x < 0:
				flow.left -= Flow.UNIT
			else:
				flow.right += Flow.UNIT
			next += tangent * int(sign_x)
	# Sample the actual easing once per stopping distance. The tutorial also
	# seeks this flow directly, so feedback must not depend on frame count.
	contacts.clear()
	stops.clear()
	button_travel = -1.0
	for g in groups:
		var finish := maxi(0,g.start) + int(g.distance)
		if g.has("contact"):
			if not stops.has(finish):
				var low := flow.contact()
				var high := flow.duration()
				for i in 12:
					var mid := (low+high)*0.5
					flow.sample_time(mid)
					if flow.travel < finish:
						low = mid
					else:
						high = mid
				stops[finish] = high
			var edge: Vector4i = g.contact.edge
			contacts[edge] = minf(contacts.get(edge,INF),stops[finish])
	flow.sample_time(-1)
	if state.has("turntable") and state.turntable.button.x >= 0:
		for move in plan.moves:
			if move.final == state.turntable.button:
				for g in groups:
					if g.paper == move.paper and g.cells.has(move.from):
						button_travel = maxi(0,g.start)+g.distance
						break


func advance(delta: float) -> bool:
	if paused or flow.elapsed >= flow.duration():
		return false
	var step := delta * speed
	time += step
	light = move_toward(light, 1.0 if armed else 0.0, step * 5)
	if flow.elapsed >= 0:
		flow.sample_time(flow.elapsed + step)
		if blocked_edge != Vector4i.ZERO and flow.elapsed >= flow.contact() and flow.travel >= impact_at:
			impact_time = impact_time + step if impact_time >= 0 else 0.0
	return true


func start() -> void:
	paused = false
	flow.sample_time(0)


func _surface(point: Vector2, anchor: Vector2, remaining: float, strength: float) -> Vector2:
	var local := inverse * point
	var projected := frame * (flow.surface(local-anchor)+anchor)
	var shift := (projected-point)*strength
	shift -= axis*maxf(0,shift.dot(axis)-remaining*frame.y.length())
	return (point+shift).round()


func _sweep(board, tile: float) -> void:
	# A narrow crest or streak follows the same cells as the rules, including
	# the part past the arrow. Stagger highlights, not the collision clock.
	var t := flow.elapsed-flow.contact()
	if t < 0 or t > 0.65:
		return
	var front := t/0.65*(lane.size()+2)
	for i in lane.size():
		var alpha := maxf(0,1-absf(front-i-1)*0.55)
		if alpha<=0:
			continue
		var c: Vector2 = board._center(lane[i])
		for j in [-1,1]:
			var side: Vector2 = axis.orthogonal()*tile*0.27*j
			var end: Vector2 = c+side+axis*tile*0.36
			board.draw_line((end-axis*tile*0.72).round(),end.round(),Color("fffdf2",alpha*0.85),2)
			board.draw_rect(Rect2(end.round()-Vector2.ONE*2,Vector2.ONE*4),Color("bfd9ff" if flow is Gust else "b6f4ee",alpha))


func draw(board) -> void:
	var tile: float = board.tile()
	var center: Vector2 = board._center(cell)
	var scale := tile / Flow.UNIT
	var origin := center - axis * tile * 0.5
	frame = Transform2D(Vector2(axis.y, -axis.x) * scale, axis * scale, origin)
	inverse = frame.affine_inverse()
	# Room between the rim and the surrounding HUD, in the effect's local grid.
	# Match the board entry to the preview, even when the first affected
	# paper is behind the trigger or several cells downstream.
	var edge: Vector2 = board._center(lane.front()) - axis * tile * 0.5
	var available := edge.dot(axis) - minf(0.0, Vector2(board.size).dot(axis))
	flow.margin = clampf((available-6)/scale, 12, 44 if flow is Tide else 100)
	if Rect2i(Vector2i.ZERO,source.size).has_point(lane.front()-Vector2i(axis)):
		flow.margin = 1.0
	if flow.elapsed < 0:
		board._draw_papers(source.stacks)
	else:
		board._draw_papers(stationary)
		var batches := []
		for g in groups:
			var travel := clampf(flow.travel-maxi(0,g.start),0,g.distance)
			var offset := axis*roundf(travel*tile)
			if g.has("contact"):
				var age: float = flow.elapsed - stops[maxi(0,g.start)+g.distance]
				if age > 0 and age < 0.32:
					offset -= axis * roundf(minf(4,tile*0.055)*sin(PI*age/0.32))
			var anchor: Vector2 = board._center(g.anchor)
			var strength := 1.0 if g.direct else smoothstep(g.start-0.15,g.start+0.15,flow.travel)
			if g.distance==0:
				strength *= 0.2
			var surface := _surface.bind(inverse.basis_xform(anchor-center),maxf(0,g.distance-travel),strength)
			PaperMesh.shadows(board,g.cells,offset,flow.lift*strength,surface)
			batches.append([g,offset,surface,anchor,strength])
		board.draw_set_transform_matrix(frame)
		flow.draw_back(board)
		board.draw_set_transform(Vector2.ZERO)
		for batch in batches:
			var g: Dictionary = batch[0]
			PaperMesh.draw(board,g.cells,batch[1],flow.lift*batch[4],batch[2],g.paper,axis,batch[3],flow.moving)
		_sweep(board,tile)
		board.draw_set_transform_matrix(frame)
		flow.draw_front(board)
	if flow.elapsed < 0.24:
		board.draw_set_transform_matrix(frame)
		cue.draw(board, flow is Tide, time, light, 1-smoothstep(0, 0.24, flow.elapsed),
			flow.gap, flow.left, flow.right)
	board.draw_set_transform(Vector2.ZERO)
