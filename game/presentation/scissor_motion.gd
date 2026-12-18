extends RefCounted

const ATLAS = preload("res://assets/board_pixel/scissors_hinge.png")
const Crab = preload("res://presentation/crab_art.gd")
const Links = preload("res://board/scissor_links.gd")
const WIDTH := 1.88
const TIP := 0.65

var ocean := false
var idle_time := 0.0
var anticipation := 0.0
var diving := false
var submersion := 0.0
const SINK := 0.42
const SURFACE := 0.44
const REACH := 0.46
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
var shown_state := {}
var _clip := {}
var _index := 0
# Material touched by this bite, retained while the freed edge settles.
var lifted_colors := []
var lip_vertex := Vector2i.ZERO
var previous_lifted_colors := []
var lip_front := 0.0
var lip_strength := 0.0
const RELAX_TIME := 0.37
const REBOUND := 0.30
# Each bank follows its actual connected component, including remote cells.
var banks := {}
var rebound_time := 0.0


func _release_banks(bite: Dictionary) -> bool:
	var a := Vector2i(bite.bond.x, bite.bond.y)
	var b := Vector2i(bite.bond.z, bite.bond.w)
	var split := false
	for color in bite.colors:
		var links: Dictionary = shown_state.links[color]
		if not links.erase(bite.bond):
			continue
		Links.mark_cut(shown_state,color,bite.bond)
		var left := Links.component(links, a)
		if left.has(b):
			continue
		if not split:
			banks.clear()
			rebound_time = REBOUND
			split = true
		var normal := Vector2(b-a)
		for cell in left:
			if shown_state.stacks[cell].back() == color:
				banks[cell] = -normal
		for cell in Links.component(links, b):
			if shown_state.stacks[cell].back() == color:
				banks[cell] = normal
	return split


func recoil(cell: Vector2i, tile: float) -> Vector2:
	if not active or rebound_time <= 0 or not banks.has(cell):
		return Vector2.ZERO
	var u := 1.0 - rebound_time / REBOUND
	var amount := smoothstep(0,0.30,u) * (1.0-smoothstep(0.30,0.82,u))
	return banks[cell] * roundf(minf(4, tile * 0.066) * amount)


func park(state: Dictionary) -> void:
	banks.clear()
	rebound_time = 0.0
	_clip = {}
	phase = ""
	idle_time = 0.0
	anticipation = 0.0
	diving = false
	submersion = 0.0
	_index = 0
	shown_state = state
	blocked_edge = Vector4i.ZERO
	active = false
	lifted_colors = []
	previous_lifted_colors = []
	lip_strength = 0.0
	visible = state.has("scissors")
	if visible:
		direction = state.scissors.direction
		position = Crab.home(state) if ocean else Vector2(state.scissors.start) - Vector2(direction) * TIP
		aperture = 1.0


## Only the disposable visual copy changes while the jaws close.
func start(steps: Array) -> bool:
	if steps.is_empty() or steps.back().kind != "scissors":
		return false
	var clip: Dictionary = steps.back()
	var ready := anticipation
	var clock := idle_time
	park(clip.before)
	if ocean:
		idle_time = clock
	anticipation = ready
	_clip = clip
	shown_state = clip.before.duplicate()
	shown_state.links = clip.before.links.duplicate(true)
	if clip.before.has("cut_edges"):
		shown_state.cut_edges = clip.before.cut_edges.duplicate(true)
	vertex = clip.bites[0].vertex
	active = true
	if ocean:
		approach = vertex
		diving = Crab.needs_dive(shown_state,vertex)
		_travel("approach",Vector2(vertex)-Vector2(direction)*REACH)
	else:
		approach = shown_state.scissors.start
		_next_approach()
	return true


func _next_approach() -> void:
	if approach == vertex:
		_begin_feed()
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
	if ocean and label in ["approach","exit"]:
		duration = clampf(origin.distance_to(target)*0.16,0.32,0.94)
		if diving:
			duration = maxf(0.56,duration) + SINK + SURFACE
		return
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
	vertex = _clip.bites[_index].vertex
	if ocean:
		_travel("advance", Vector2(vertex)-Vector2(direction)*REACH)
		duration = 0.13
	else:
		_travel("advance", Vector2(vertex))


func tick(delta: float, on_cue := Callable()) -> void:
	while active and delta > 0:
		var consumed := minf(delta, duration - elapsed)
		if on_cue.is_valid() and consumed > 0:
			if ocean and phase in ["approach", "exit"]:
				if elapsed == 0:
					on_cue.call(&"crab_dive" if diving else &"crab_walk")
				if diving and elapsed < SINK and elapsed + consumed >= SINK:
					on_cue.call(&"crab_bubbles")
				if diving and elapsed < duration - SURFACE and elapsed + consumed >= duration - SURFACE:
					on_cue.call(&"crab_surface")
			if ocean and phase == "settle" and elapsed < 0.16 and elapsed + consumed >= 0.16 and _clip.stop in ["wall", "blocked"]:
				on_cue.call(&"crab_block")
			if phase == "close" and elapsed < duration * 0.8 and elapsed + consumed >= duration * 0.8 and not lifted_colors.is_empty():
				on_cue.call(&"scissors_snip")
		anticipation = move_toward(anticipation, 0, consumed * 5)
		rebound_time = maxf(0, rebound_time - consumed)
		elapsed += consumed
		delta -= consumed
		if phase != "close":
			lip_strength = maxf(0, lip_strength - consumed / RELAX_TIME)
		var t := clampf(elapsed / duration, 0, 1)
		if ocean and phase in ["approach","exit"]:
			var glide := t
			if diving:
				# Keep the shell in place while it passes through the waterline.
				submersion = smoothstep(0,SINK,elapsed) * smoothstep(0,SURFACE,duration-elapsed)
				glide = clampf((elapsed-SINK)/(duration-SINK-SURFACE),0,1)
			position = origin.lerp(target,lerpf(glide,smoothstep(0,1,glide),0.45))
			aperture = 1.0 - 0.65*sin(PI*t)
		elif phase in ["approach", "exit"]:
			position = origin.lerp(target, t)
			aperture = 0.5 + (initial_aperture - 0.5) * cos(PI * half_strokes * t)
		elif phase == "advance":
			position = origin.lerp(target, smoothstep(0.0, 1.0, t))
			if ocean:
				aperture = lerpf(initial_aperture,1.0,smoothstep(0,1,t))
			elif initial_aperture > 0.5:
				# Already at the paper edge: squeeze slightly as the tips engage.
				aperture = 1.0 - 0.45 * pow(sin(PI * t), 2)
			else:
				aperture = smoothstep(0.0, 1.0, t)
		elif phase == "close":
			aperture = 1.0 - smoothstep(0, 1, t)
			lip_front = 1.0 - aperture
			if not lifted_colors.is_empty():
				lip_strength = smoothstep(0.0, 0.66, lip_front)
			if ocean:
				position = Vector2(vertex) + Vector2(direction) * (lip_front-REACH)
				aperture = 1.0-smoothstep(0.28,0.96,t)
			else:
				position = Vector2(vertex) + Vector2(direction) * (1.0 - TIP) * lip_front
		if elapsed < duration:
			return
		match phase:
			"approach":
				_next_approach()
			"advance":
				previous_lifted_colors = lifted_colors if lip_vertex + direction == vertex else []
				lip_vertex = vertex
				lifted_colors = _clip.bites[_index].colors.duplicate()
				lip_front = 0.0
				phase = "close"
				elapsed = 0.0
				duration = 0.33 if ocean else maxf(0.5 / maxf(0.05, frequency), (1.0 - TIP) / maxf(speed, 0.05))
			"close":
				var bite: Dictionary = _clip.bites[_index]
				if _release_banks(bite) and on_cue.is_valid():
					on_cue.call(&"paper_separate")
				_index += 1
				if _index < _clip.bites.size():
					_begin_feed()
				elif ocean or _clip.stop != "edge":
					blocked_edge = _clip.edge
					phase = "settle"
					elapsed = 0.0
					duration = RELAX_TIME
				else:
					var extra := 1.0 - TIP if _clip.short_exit else 0.98
					_travel("exit", Vector2(vertex + direction) + Vector2(direction) * extra)
			"settle":
				if ocean:
					_travel("exit",Crab.home(shown_state))
				else:
					_clip = {}
					active = false
			"exit":
				_clip = {}
				aperture = 1.0
				active = false


func draw_range(board: Control) -> void:
	if active or not show_range:
		return
	var length := Links.sensor_length(board.state)
	var d: Vector2i = board.state.scissors.direction
	for i in length:
		if Links.blocked(board.state, board.state.scissors.start + d*i, d):
			length = i
			break
	if length == 0:
		return
	var axis := Vector2(board.state.scissors.direction)
	var start: Vector2 = board.board_rect().position + Vector2(board.state.scissors.start) * board.tile()
	if ocean:
		preload("crab_signal.gd").draw(board,start,axis,length,self)
		return
	var end := start + axis * length * float(board.tile())
	var tick := axis.orthogonal() * 4.0
	var ink := Color("#81619a")
	var light := Color("#d9bfec")
	board.draw_dashed_line(start,end,ink,2.0,5.0)
	board.draw_dashed_line(start,end,light,1.0,5.0)
	board.draw_line(end - tick, end + tick, board.INK, 3.0)
	board.draw_line(end - tick, end + tick, light, 1.0)


func draw_half(board: Control, above: bool) -> void:
	if not visible:
		return
	var cell: float = board.tile()
	var center: Vector2 = board.board_rect().position + position * cell
	if ocean:
		if above and active and not _clip.is_empty():
			Crab.forecast(board,_clip.bites,_index,lip_front if phase=="close" else 0.0)
		Crab.draw(board,self,center,above)
		return
	var extent := Vector2.ONE * WIDTH * cell
	board.draw_set_transform(center.round(), Vector2(direction).angle(), Vector2.ONE)
	var frame := roundi(16 * clampf(aperture * opening, 0, 1))
	board.draw_texture_rect_region(ATLAS, Rect2(-extent / 2, extent), Rect2(frame * 80, int(above) * 80, 80, 80))
	board.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)


# A missing bond can be a folded notch or a partial cut. Only separate
# components can move independently, even when their edges touch.
static func separated(links: Dictionary, bond: Vector4i) -> bool:
	return not Links.component(links, Vector2i(bond.x, bond.y)).has(Vector2i(bond.z, bond.w))


static func cut_notice(steps: Array) -> String:
	if steps.is_empty() or steps.back().kind != "scissors":
		return ""
	var cut: Dictionary = steps.back()
	for bite in cut.bites:
		for color in bite.colors:
			if separated(cut.state.links[color], bite.bond):
				return "海浪把纸推到剪线上，螃蟹剪开了纸。" if steps.any(func(s): return s.kind == "wave") else ""
	return "纸还连着，试试单折剪开的纸角。"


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
			if not fresh and not trailing and not separated(board.state.links[color], bond):
				if board.state.get("cut_edges",{}).get(color,{}).has(bond):
					_draw_slit(board,cell,d,color)
					continue
				var rect: Rect2 = board._cell_rect(cell)
				var start := rect.position + Vector2(d) * rect.size
				board.draw_dashed_line(start.round(), rect.end.round(), Color(board.PAPER[color], 0.52), 1.0, 3.0)
				continue
			_draw_cut_edges(board, stacks, cell, d, color, fresh, trailing)


# Keep the sensor dashes visible between the two paper lips.
func _draw_slit(board: Control, cell: Vector2i, d: Vector2i, color: int) -> void:
	var rect: Rect2 = board._cell_rect(cell)
	var normal := Vector2(d)
	var start := (rect.position + normal * rect.size).round()
	var span := rect.end.round() - start
	var rim := normal * 3
	board.draw_rect(Rect2(start-rim, span+rim*2),board.cell_colors[(cell.x+cell.y)%2])
	for side in [-1,1]:
		var lip := start + rim * float(side)
		var stroke := normal * float(side)
		board.draw_rect(Rect2(lip, span+stroke).abs(),board.INK)
		var tint: Color = board.PAPER_DEPTH[color] if side < 0 else board.PAPER_HIGHLIGHT[color]
		board.draw_rect(Rect2(lip+stroke, span+stroke*2).abs(),tint)


func _draw_cut_edges(board: Control, stacks: Dictionary, cell: Vector2i,
		d: Vector2i, color: int, fresh: bool, trailing: bool) -> void:
	var tile: float = board.tile()
	var normal := Vector2(d)
	var corner: Vector2 = (board._cell_rect(cell).position + normal * tile).round()
	var tangent := Vector2(d.y, d.x)
	var end: Vector2 = (board._cell_rect(cell).end).round()
	var resting_gap := maxf(2.0, roundf(tile * 0.065))
	resting_gap += maxf(0, recoil(cell+d, tile).dot(normal))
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
