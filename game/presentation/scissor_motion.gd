extends RefCounted

const ATLAS = preload("res://assets/board_pixel/scissors_hinge.png")
const Links = preload("res://board/scissor_links.gd")
const WIDTH := 1.88
const TIP := 0.65

var speed := 2.8 # grid units per second
var frequency := 3.0 # jaw cycles per second, excluding carriage travel
var opening := 1.0 # fraction of the baked 2..26 degree half angle
var position := Vector2.ZERO
var aperture := 1.0
var phase := ""
var active := false
var blocked_edge := Vector4i.ZERO
var visible := false
var show_range := true
var approach := Vector2i.ZERO
var vertex := Vector2i.ZERO
var direction := Vector2i.RIGHT
var elapsed := 0.0
var origin := Vector2.ZERO
var target := Vector2.ZERO
var duration := 0.0
var half_strokes := 0
var initial_aperture := 1.0
var session
# Material touched by this bite, retained while the freed edge settles.
var lifted_colors := []
var lip_vertex := Vector2i.ZERO
var previous_lifted_colors := []
var lip_front := 0.0
var lip_strength := 0.0
const RELAX_TIME := 0.37


func park(state: Dictionary) -> void:
	blocked_edge = Vector4i.ZERO
	active = false
	lifted_colors = []
	previous_lifted_colors = []
	lip_strength = 0.0
	visible = state.has("scissors")
	if visible:
		direction = state.scissors.direction
		position = Vector2(state.scissors.start) - Vector2(direction) * TIP
		aperture = 1.0


func start(owner) -> bool:
	session = owner
	park(session.state)
	var step: Dictionary = session.check_landing()
	if step.is_empty():
		return false
	vertex = step.vertex
	active = true
	approach = session.state.scissors.start
	_next_approach()
	return true


func _blocked(at: Vector2i) -> bool:
	return session.state.has("scissors") and (Links.blocked(session.state, at, direction) \
		or (session.cut_blocker.is_valid() and session.cut_blocker.call(session.state, at, direction)))


func _next_approach() -> void:
	if approach == vertex:
		_begin_feed()
	elif _blocked(approach):
		session.finish_cut()
		active = false
	else:
		approach += direction
		_travel("approach", Vector2(approach) - Vector2(direction) * TIP)


func _travel(label: String, destination: Vector2) -> void:
	phase = label
	elapsed = 0.0
	origin = position
	target = destination
	duration = maxf(0.001, origin.distance_to(target) / maxf(0.05, speed))
	initial_aperture = aperture
	# Fit whole half-strokes to free travel, ending closed for feed or open at rest.
	var half_cycle := 0.5 / maxf(frequency, 0.05)
	if label == "advance":
		duration = maxf(duration + half_cycle, RELAX_TIME)
		return
	var end_open := label == "exit"
	var odd := end_open != (initial_aperture > 0.5)
	var cycles := roundi((duration / half_cycle - int(odd)) / 2.0)
	half_strokes = maxi(1 if odd else 2, cycles * 2 + int(odd))


func _begin_feed() -> void:
	var step: Dictionary = session.next_cut()
	if step.is_empty():
		session.finish_cut()
		active = false
		return
	vertex = step.vertex
	_travel("advance", Vector2(vertex))


func tick(delta: float) -> void:
	while active and delta > 0:
		var consumed := minf(delta, duration - elapsed)
		elapsed += consumed
		delta -= consumed
		if phase != "close":
			lip_strength = maxf(0, lip_strength - consumed / RELAX_TIME)
		var t := clampf(elapsed / duration, 0, 1)
		if phase in ["approach", "exit"]:
			position = origin.lerp(target, t)
			aperture = 0.5 + (initial_aperture - 0.5) * cos(PI * half_strokes * t)
		elif phase == "advance":
			position = origin.lerp(target, smoothstep(0.0, 1.0, t))
			if initial_aperture > 0.5:
				# Already at the paper edge: squeeze slightly as the tips engage.
				aperture = 1.0 - 0.45 * pow(sin(PI * t), 2)
			else:
				aperture = smoothstep(0.0, 1.0, t)
		elif phase == "close":
			aperture = 1.0 - smoothstep(0, 1, t)
			lip_front = 1.0 - aperture
			if not lifted_colors.is_empty():
				lip_strength = smoothstep(0.0, 0.66, lip_front)
			position = Vector2(vertex) + Vector2(direction) * (1.0 - TIP) * lip_front
		if elapsed < duration:
			return
		match phase:
			"approach":
				_next_approach()
			"advance":
				previous_lifted_colors = lifted_colors if lip_vertex + direction == vertex else []
				lip_vertex = vertex
				lifted_colors = session.cut_cursor.colors.duplicate()
				lip_front = 0.0
				phase = "close"
				elapsed = 0.0
				duration = maxf(0.5 / maxf(0.05, frequency), (1.0 - TIP) / maxf(speed, 0.05))
			"close":
				blocked_edge = Links.wall_at(session.state, vertex + direction, direction)
				if not session.advance_cut():
					active = false
				elif blocked_edge != Vector4i.ZERO or (not session.cut_cursor.is_empty() and session.next_cut().is_empty()):
					session.finish_cut()
					phase = "settle"
					elapsed = 0.0
					duration = RELAX_TIME
				elif session.cut_cursor.is_empty():
					# Free exit travel includes the projecting blade tip.
					var extra := 0.98
					if Links.wall_at(session.state, vertex + 2 * direction, direction) != Vector4i.ZERO:
						extra = 1.0 - TIP
					_travel("exit", Vector2(vertex + direction) + Vector2(direction) * extra)
				else:
					_begin_feed()
			"settle":
				active = false
			"exit":
				aperture = 1.0
				active = false


func draw_range(board: Control) -> void:
	if active or not show_range:
		return
	var length := Links.sensor_length(board.state)
	var d: Vector2i = board.state.scissors.direction
	for i in length:
		if Links.wall_at(board.state, board.state.scissors.start + d*i, d) != Vector4i.ZERO:
			length = i
			break
	if length == 0:
		return
	var axis := Vector2(board.state.scissors.direction)
	var start: Vector2 = board.board_rect().position + Vector2(board.state.scissors.start) * board.tile()
	var end := start + axis * length * float(board.tile())
	var tick := axis.orthogonal() * 4.0
	board.draw_dashed_line(start, end, Color("#81619a"), 2.0, 5.0)
	board.draw_dashed_line(start, end, Color("#d9bfec"), 1.0, 5.0)
	board.draw_line(end - tick, end + tick, board.INK, 3.0)
	board.draw_line(end - tick, end + tick, Color("#d9bfec"), 1.0)


func draw_half(board: Control, above: bool) -> void:
	if not visible:
		return
	var cell: float = board.tile()
	var center: Vector2 = board.board_rect().position + position * cell
	var extent := Vector2.ONE * WIDTH * cell
	board.draw_set_transform(center.round(), Vector2(direction).angle(), Vector2.ONE)
	var frame := roundi(16 * clampf(aperture * opening, 0, 1))
	board.draw_texture_rect_region(ATLAS, Rect2(-extent / 2, extent), Rect2(frame * 80, int(above) * 80, 80, 80))
	board.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)


func draw_seams(board: Control, stacks: Dictionary) -> void:
	if not board.state.has("links"):
		return
	for cell: Vector2i in stacks:
		var color: int = stacks[cell].back()
		for d in [Vector2i.RIGHT, Vector2i.DOWN]:
			var neighbor: Vector2i = cell + d
			if not stacks.has(neighbor) or stacks[neighbor].back() != color:
				continue
			var bond := Links.edge(cell, neighbor)
			var fresh := active and color in lifted_colors and bond == Links.crossing(lip_vertex, direction)
			if board.state.links[color].get(bond, false) and not (fresh and phase == "close"):
				continue
			var trailing := active and color in previous_lifted_colors and bond == Links.crossing(lip_vertex - direction, direction)
			_draw_cut_edges(board, stacks, cell, d, color, fresh, trailing)


func _draw_cut_edges(board: Control, stacks: Dictionary, cell: Vector2i,
		d: Vector2i, color: int, fresh: bool, trailing: bool) -> void:
	var tile: float = board.tile()
	var normal := Vector2(d)
	var corner: Vector2 = (board._cell_rect(cell).position + normal * tile).round()
	var tangent := Vector2(d.y, d.x)
	var end: Vector2 = (board._cell_rect(cell).end).round()
	var resting_gap := maxf(2.0, roundf(tile * 0.065))
	var ink := maxf(1.0, roundf(tile / 30.0))
	var moving := (fresh or trailing) and (phase == "close" or lip_strength > 0.0)
	var length := roundi((end - corner).length())
	var sections := length if moving else 1
	for side in [-1, 1]:
		var bank: Vector2i = cell if side < 0 else cell + d
		var layers: Array = stacks[bank]
		var exposed: Color = board.cell_colors[(bank.x + bank.y) % 2]
		if layers.size() > 1:
			exposed = board.PALE[layers.front()]
		var outward := normal * float(side)
		var raised := outward == Vector2(direction.y, -direction.x)
		var bevel: Color = board.PAPER_DEPTH[color] if side < 0 else board.PAPER_HIGHLIGHT[color]
		for i in sections:
			var first := corner + tangent * i
			var span := tangent if moving else end - corner
			var opening_ratio := 1.0
			var lift := 0.0
			if moving:
				var along := (i + 0.5) / length
				if direction.x < 0 or direction.y < 0:
					along = 1.0 - along
				# A single continuous profile spans the last two grid edges.
				var behind := lip_front - along + (1.0 if trailing else 0.0)
				if behind <= 0.0:
					continue
				var release := 0.0 if phase == "close" else 1.0 - lip_strength
				var distance := behind + release * 1.2
				if fresh:
					opening_ratio = smoothstep(0.0, 1.15, distance)
				if raised:
					var rise := smoothstep(0.0, 0.55, behind)
					var fall := 1.0 - smoothstep(0.55, 1.48, distance)
					lift = rise * fall * smoothstep(0.0, 0.8, lip_strength)
			var gap := roundf(resting_gap * opening_ratio + tile * 0.10 * lift)
			var edge := first + outward * gap
			if gap > 0:
				board.draw_rect(Rect2(first, span + outward * gap).abs(), exposed)
			var stroke := outward * roundf(lerpf(1.0, ink, opening_ratio))
			board.draw_rect(Rect2(edge, span + stroke).abs(), board.INK)
			var rim := edge + stroke
			var depth := outward * roundf(2.0 + tile * 0.055 * lift)
			bevel.a = maxf(opening_ratio, lift)
			board.draw_rect(Rect2(rim, span + depth).abs(), bevel)
			if lift > 0.0:
				var light: Color = board.PAPER_HIGHLIGHT[color]
				light.a = lift
				board.draw_rect(Rect2(rim + depth, span + outward).abs(), light)
