extends "res://presentation/board_view.gd"
## Manual one-shot animation. Coordinates in the lab are local to the nozzle.
const ATLAS = preload("res://assets/board_pixel/blower.png")
const SIZES: Array[int] = [40, 52, 60]
const DIRS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const ORIGINS: Array[Vector2i] = [Vector2i(0, 3), Vector2i(3, 0), Vector2i(6, 3), Vector2i(3, 5)]
const SHAPES := [
	[Vector2i.ZERO, Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1)],
	[Vector2i.ZERO],
	[Vector2i.ZERO, Vector2i(0, -1), Vector2i(0, 1), Vector2i(1, 1)],
	[Vector2i.ZERO, Vector2i(0, 1)]
]
var facing := 0
var power := 2
var artwork := 1
var gap := 1
var elapsed := -1.0
var axis := Vector2.RIGHT
var across := Vector2.DOWN
var anchor := Vector2.ZERO
var still := {}
var depth := 2
var lift := 0.0
var travel := 0.0
var moving := 0.0


func tile() -> float:
	return floorf(minf(super.tile(), 46.0) / 2.0) * 2.0


func setup(way: int, level: int, variant: int, shape: int, space: int) -> void:
	facing = way
	power = level
	artwork = variant
	axis = Vector2(DIRS[way])
	across = axis.orthogonal()
	depth = 2 if shape in [0, 2] else 1
	gap = mini(space, (7 if way % 2 == 0 else 6) - 1 - power - depth)
	var origin := ORIGINS[way] + DIRS[way] * (1 + gap)
	var cells := []
	for offset: Vector2i in SHAPES[shape]:
		cells.append(origin + Vector2i(axis * offset.x + across * offset.y))
	still.clear()
	if shape == 3:
		# Two adjacent pieces of the same color with their shared bond removed.
		var other := origin - Vector2i(across)
		var sample := Rules.Links.configure(Rules.new_state(Vector2i(7,6), cells + [other], []),
			Vector2i.ZERO, DIRS[way])
		sample.links[0].erase(Rules.Links.edge(origin, other))
		cells = Rules.Links.component(sample.links[0], origin).keys()
		still[other] = [0]
	state = Rules.new_state(Vector2i(7, 6), cells, [])
	sample_time(-1)


func contact() -> float:
	return 0.14 + gap * 0.11


func duration() -> float:
	return contact() + 0.64 + 0.11 * power


func sample_time(t: float) -> void:
	elapsed = minf(t, duration())
	var local := elapsed - contact()
	var flight := 0.23 + 0.11 * power
	moving = clampf((local - 0.11) / flight, 0.0, 1.0)
	travel = smoothstep(0.0, 1.0, moving) * power
	lift = smoothstep(0.0, 0.12, local) * (1.0 - smoothstep(flight + 0.11, flight + 0.29, local))
	queue_redraw()


func _draw() -> void:
	if state.is_empty() or tile() <= 0:
		return
	_draw_board_surface(board_rect(), state.size)
	anchor = _center(ORIGINS[facing]).round()
	if not still.is_empty():
		_draw_papers(still)
	var offset := axis * roundf(travel * tile())
	var intensity := smoothstep(0.0, 0.15, elapsed) * (1.0 - smoothstep(duration()-0.32, duration(), elapsed))
	# All shadow passes precede the wind and sheet.
	for cell: Vector2i in state.stacks:
		var rect := _cell_rect(cell)
		for layer in [2, 1]:
			var shadow := PackedVector2Array()
			for corner in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
				var point: Vector2 = rect.position + corner * tile()
				var shift: Vector2 = Vector2(layer * 2, layer * 2 + 1) + Vector2(1, 2) * lift * layer
				var projected := point.lerp(_surface(point), 0.66) + offset + shift
				shadow.append(projected.round().clamp(board_rect().position, board_rect().end))
			draw_colored_polygon(shadow, PAPER_SHADOW.lerp(Color.TRANSPARENT, lift*0.4) if layer == 1 else PAPER_SHADOW_EDGE)
	_wind(intensity)
	_sheet(offset)
	_motor()


func _motor() -> void:
	var side: int = SIZES[artwork]
	var recoil := roundf(1.5 * sin(PI * clampf(elapsed / 0.22, 0, 1)))
	var pos := anchor - axis * recoil - Vector2.ONE * (side * 0.5)
	# Align the barrel with the tile centre; grip hangs to one side.
	pos += (Vector2.DOWN if facing % 2 == 0 else Vector2.RIGHT) * roundf(side * 0.115)
	var t := maxf(0, elapsed)
	var turns := (t - minf(t, 0.15) + pow(minf(t, 0.15), 2)/0.30
		- pow(maxf(0, t-duration()+0.32), 2)/0.64) * (9 + power * 4)
	var frame := int(turns) % 8
	var src := Rect2(frame * 60, (artwork * 12 + facing * 3 + power - 1) * 60, side, side)
	draw_texture_rect_region(ATLAS, Rect2(pos + Vector2(2,3), Vector2.ONE * side), src, Color("#62422d40"))
	draw_texture_rect_region(ATLAS, Rect2(pos, Vector2.ONE * side), src)


func _wind(strength: float) -> void:
	var origin := anchor + axis * (SIZES[artwork] * 0.5 - 2)
	var reach := (gap + travel + 0.5) * tile() - SIZES[artwork] * 0.5 + 2
	if gap + travel > 0 and strength < 1.0:
		_streak(origin, 0, 16, 0, 1, 0.48*(1.0-strength))
	if strength <= 0.0:
		return
	var front := (reach + 14 * lift) * smoothstep(0.08, contact(), elapsed)
	if front < 2:
		return
	for i in range(power + 1):
		var phase := fposmod(elapsed * (2.1 + power * 0.45) + i * 0.37, 1.0)
		var lane := (i - power * 0.5) * (18.0 / power)
		var length := 28.0 + power * 5.0 + (i % 2) * 13.0
		var period := length + 16.0
		var head := phase * period
		while head - length < front:
			var start := maxf(0, head - length)
			var end := minf(front, head)
			if end > start + 2:
				_streak(origin, start, end, lane, signf(lane) if head <= front else 0.0, strength)
			head += period
	_streak(origin, 0, minf(front, 18.0 + 4.0*sin(18*elapsed)), 0, 0, strength)


func _streak(origin: Vector2, start: float, end: float, lane: float, curl: float, alpha: float) -> void:
	var points := PackedVector2Array()
	var base := origin + across * lane * 0.64
	var radius := minf(5, (end - start) * 0.24) if curl else 0.0
	for x in range(int(start), int(end-radius)+1):
		points.append((base + axis*x + across * (1.65*sin(x*0.081-elapsed*11) + lane * 0.58 * smoothstep(0, 30, x))).round())
	if radius > 0:
		var center := points[-1] + across * curl * radius
		for i in range(1, 17):
			var a := i * 0.31
			points.append((center + (axis*sin(a) - across*curl*cos(a))*radius*(1-i*0.025)).round())
	for p in points:
		draw_rect(Rect2(p-Vector2.ONE, Vector2(4,4)), Color(1,1,0.96,alpha*0.46))
	for p in points:
		draw_rect(Rect2(p, Vector2(2,2)), Color(0.13,0.68,0.66,alpha*0.76))


# A continuous displacement field across the entire piece, including concave edges.
func _surface(point: Vector2) -> Vector2:
	var delta := point - anchor
	var u := delta.dot(axis) / tile() - gap - 0.5
	var v := delta.dot(across) / tile()
	var lip := exp(-3.8*u) * (1.0 + 0.14*cos(3*v + elapsed*9))
	var wave := sin(PI*moving) * sin(4.2*u - moving*7.0 + 0.45*v)
	var height := (5 + 2*power)*lip + 2.5*wave + 3*sin(PI*moving)
	return (point + lift * (axis * (7*lip + wave) + Vector2(0,-0.63+0.35*absf(axis.y))*height)).round()


func _sheet(offset: Vector2) -> void:
	draw_set_transform(offset)
	for cell: Vector2i in state.stacks:
		var rect := _cell_rect(cell)
		var tex := _paper_texture(0, cell)
		var n := 8 if lift > 0 else 1
		for i in n:
			for j in n:
				var uv := PackedVector2Array()
				var vertices := PackedVector2Array()
				for corner in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
					var at: Vector2 = (Vector2(i,j) + corner) / float(n)
					uv.append(at)
					vertices.append(_surface(rect.position + at * tile()))
				var u := (rect.get_center()-anchor).dot(axis)/tile() - gap - 1.0
				var shade := (1.0 - (i+0.5)/n if facing == 2 else (i+0.5)/n)
				if facing % 2 == 1:
					shade = (1.0 - (j+0.5)/n if facing == 3 else (j+0.5)/n)
				var light := 1.0 + lift * (0.19 * exp(-5*(u+shade)) - 0.055 * sin(4*(u+shade)-moving*6))
				draw_primitive(vertices, PackedColorArray([Color(light,light,light)]), uv, tex)
	var outlines: Array[PackedVector2Array] = []
	for cell: Vector2i in state.stacks:
		for side in EDGE_DIRECTIONS:
			var normal := Vector2(side)
			var tangent := normal.orthogonal()
			var middle := _center(cell) + normal * tile()*0.5
			var border := PackedVector2Array()
			for k in 9:
				border.append(_surface(middle + tangent * tile() * (k/8.0-0.5)))
			if state.stacks.has(cell+side):
				if side in [Vector2i.RIGHT, Vector2i.DOWN]:
					for k in range(0,8,2):
						draw_line(border[k], border[k+1], PAPER[0].lerp(PALE[0],0.82), 1)
				continue
			var width := (4.0 if side in [Vector2i.UP, Vector2i.LEFT] else 5.0) + (4*lift if normal == -axis else 0.0)
			var edge := PAPER_HIGHLIGHT[0] if side in [Vector2i.UP, Vector2i.LEFT] else PAPER_DEPTH[0]
			if normal == -axis:
				edge = edge.lerp(Color("#f6f6cf"), lift)
			draw_polyline(Transform2D(0.0, -normal*width*0.5) * border, edge, width)
			outlines.append(Transform2D(0.0, -normal) * border)
	for outline in outlines:
		draw_polyline(outline, INK, 2)
	draw_set_transform(Vector2.ZERO)
