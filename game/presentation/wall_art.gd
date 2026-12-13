extends RefCounted
## In local space a tile spans 27 pixels. Local +y is down on a horizontal
## beam and right on a vertical one, so their lit sides both face the sun.
const SPAN := 27
const SHADOW := Color("#52435938")
const LEAF := Color("#57714a")
const MOSS := Color("#92ab55")
const FOAM := Color("#fffdef")
const CLOUD := Color("#fcfaff")
const INK := {
	"forest": Color("#5b422f"), "ocean": Color("#3c5261"),
	"sky": Color("#5c5579"), "stone": Color("#625445")
}

var canvas: Control
var skin: String
var ink: Color
var pitch: float
var origin: Vector2
var vertical: bool
var small: bool
var sink := 0.0


func draw(board: Control, hit := Vector4i.ZERO, time := -1.0) -> void:
	var edges: Dictionary = board.state.get("wall_edges", {})
	if edges.is_empty():
		return
	canvas = board
	skin = board.stage_art.id if board.stage_art != null else "stone"
	ink = INK.get(skin, INK.stone)
	var tile: float = board.tile()
	var start: Vector2 = board.board_rect().position
	pitch = tile / SPAN
	small = tile < 36
	var junctions := {}
	var depths := {}
	for edge: Vector4i in edges:
		sink = board.vine.depth(board.state,edge)
		var a := Vector2i(edge.x, edge.y)
		var b := Vector2i(edge.z, edge.w)
		depths[a] = minf(depths.get(a,1.0),sink)
		depths[b] = minf(depths.get(b,1.0),sink)
		# Opposing pairs 1|2 and 4|8 are uninterrupted runs.
		var bit := 1 if edge.y == edge.w else 4
		junctions[a] = junctions.get(a, 0) | bit
		junctions[b] = junctions.get(b, 0) | (bit << 1)
		origin = start + Vector2(a) * tile
		vertical = edge.x == edge.z
		_px(1, -1, SPAN, 5, SHADOW)
	for edge: Vector4i in edges:
		origin = start + Vector2(edge.x, edge.y) * tile
		vertical = edge.x == edge.z
		sink = board.vine.depth(board.state,edge)
		var seed := (edge.x * 11 + edge.y * 7 + int(vertical)) % 5
		var phase := time if hit == edge else -1.0
		match skin:
			"forest": _log(seed, phase)
			"ocean": _reef(seed)
			"sky": _cliff(seed)
			_: _stone()
	vertical = false
	for point: Vector2i in junctions:
		sink = depths[point]
		var mask: int = junctions[point]
		if mask in [3, 12]:
			continue
		origin = start + Vector2(point) * tile
		_node(mask in [1, 2, 4, 8])
	sink = 0.0
	if edges.has(hit):
		origin = start + Vector2(hit.x, hit.y) * tile
		vertical = hit.x == hit.z
		_contact(time)
	canvas = null


func _px(x: float, y: float, w: float, h: float, color: Color) -> void:
	if sink > 0:
		var limit := 3.5*(1.0-sink)
		h = minf(y+h,limit)-maxf(y,-limit)
		if h <= 0:
			return
		y = maxf(y,-limit)
	var a := Vector2(y, x) if vertical else Vector2(x, y)
	var b := a + (Vector2(h, w) if vertical else Vector2(w, h))
	var top := (origin + a * pitch).round()
	var end := (origin + b * pitch).round()
	canvas.draw_rect(Rect2(top, (end - top).max(Vector2.ONE)), color)


func _log(seed: int, phase: float) -> void:
	_px(0, -2.5, SPAN, 5, ink)
	_px(0, -1.5, SPAN, 3, Color("#aa6d42"))
	_px(0, -1.5, SPAN, 2, Color("#ca8b50"))
	_px(0, -1.5, 6 + seed, 1, Color("#efbb76"))
	_px(19 - seed, -1.5, 6, 1, Color("#efbb76"))
	if small:
		return
	_px(3 + seed, 0, 4, 0.65, Color("#935832"))
	_px(18 + seed, 0.5, 3, 1, Color("#804d31"))
	var knot := 8 + seed * 2
	for i in 5:
		var x := knot - floori(i * 0.65)
		_px(x-1, i-2.5, 3, 1, Color("#485438"))
		_px(x, i-2.5, 1.5, 1, MOSS if i < 3 else LEAF)
	# Turn alternate sprigs around the log.
	var wobble := 0
	if phase >= 0 and phase < 0.4:
		wobble = roundi(1.5 * sin(phase*43) * (1.0 - phase/0.4))
	knot += wobble
	if seed in [1, 4]:
		_px(knot-2, 1, 2, 3, LEAF)
		_px(knot-5, 3, 4, 1, LEAF)
		_px(knot-5, 2, 3, 1, MOSS)
		_px(knot-1, 4, 3, 1, LEAF)
		_px(knot, 3, 2, 1, MOSS)
		return
	_px(knot, -4, 1, 2, LEAF)
	_px(knot-3, -5, 2, 2, LEAF)
	_px(knot-2, -4, 2, 1, LEAF)
	_px(knot-3, -5, 2, 1, MOSS)
	_px(knot+1, -5, 3, 2, LEAF)
	_px(knot+2, -6, 2, 2, MOSS)
	_px(knot+3, -6, 1, 1, Color("#cfdb86"))


func _reef(seed: int) -> void:
	# Irregular, interlocked blue-grey chunks with a common submerged foot.
	_px(0, -1, SPAN, 3.5, ink)
	var left := 0
	for i in 4:
		var width := mini(5 + (seed + i * 2) % 4, SPAN - left)
		if i == 3:
			width = SPAN - left
		var size := 2 + ((seed + i) % 3)
		if not small and size == 4:
			_px(left+2, -5, width-4, 2, ink)
		_px(left+1, -size, width-2, size, ink)
		_px(left, 1-size, width, size, ink)
		_px(left+1, 1-size, width-2, size+0.5, Color("#5c7789"))
		_px(left+1, 1-size, width-3, size, Color("#89a3af"))
		_px(left+1, 1-size, width-3, 1, Color("#c6d5d1"))
		if size >= 3:
			_px(left+width-3, 2-size, 2, size-1, Color("#5f7a89"))
			_px(left+width-2, 3-size, 1, size-1, Color("#536676"))
		if not small and size == 4:
			_px(left+2, -4, width-4, 1, Color("#c6d5d1"))
		left += width
	if not small:
		_px(4+seed, 2.5, 6, 1, Color("#65acaf"))
		_px(6+seed, 2, 4, 1, FOAM)
		_px(11+seed, 2.5, 2, 1, Color("#77bcbf"))
		_px(18-seed, 2, 2, 1, FOAM)


func _cliff(seed: int) -> void:
	_px(0, -2.5, SPAN, 5, ink)
	_px(0, -1.5, SPAN, 3, Color("#9d91b9"))
	for i in 3:
		var left := i * 9
		var depth := 1 + (seed * 2 + i) % 3
		_px(left+2, 2, 5, 1, ink)
		_px(left+3, 2, 3, depth, ink)
		_px(left+4, 2, 1, depth+0.75, ink)
		_px(left+1, 0, 5, 2, Color("#bfb6d7"))
		_px(left+2, 1, 3, 1, Color("#d8d0e6"))
		_px(left+3, 2, 2, depth-0.5, Color("#a79acb"))
		_px(left+3, 2, 1, depth-0.9, Color("#d4cce4"))
		_px(left+6, 0, 2, 1, Color("#8276a1"))
	_px(0, -1.5, SPAN, 2, Color("#efe8e8"))
	_px(0, -1.5, 13+seed, 1, CLOUD)
	_px(16+seed, -1.5, 11-seed, 1, CLOUD)
	_px(14+seed, -1.5, 1, 1, Color("#ada4c4"))


func _stone() -> void:
	_px(0, -2.5, SPAN, 5, ink)
	for i in 3:
		_px(9*i, -1.5, 8, 3, Color("#aa927a"))
		_px(9*i, -1.5, 8, 2, Color("#d3c4ac"))
		_px(9*i, -1.5, 7, 1, Color("#f8ebd0"))


func _node(tip: bool) -> void:
	_px(-2, -3, 4, 6.5, ink)
	_px(-3, -2, 6, 4, ink)
	match skin:
		"forest":
			_px(-1.5, -2, 3, 4, Color("#ce894d"))
			_px(-2, -1.5, 4, 3, Color("#edb977"))
			_px(-1, -2, 2, 1, Color("#ffcf8a"))
			_px(-0.5, -0.5, 1.5, 1.5, Color("#a66738"))
		"ocean":
			_px(-2, -1, 4, 2, Color("#708697"))
			_px(-1, -2, 3, 4, Color("#5d7488"))
			_px(-1, -2, 2, 3, Color("#90adb6"))
			_px(-1, -2, 2, 1, Color("#d0dfdb"))
		"sky":
			_px(-2, -1, 4, 2, Color("#a79dc4"))
			_px(-1, -2, 2, 4, Color("#bcb1d1"))
			_px(-2, -1, 3, 1, CLOUD)
			if tip and not small:
				_cloud(-1, -2)
				_px(1,-3,2,1,CLOUD)
				_px(-3,-2,5,1,CLOUD)
				_px(3,-1,1,1,Color("#9688b7"))
		_:
			_px(-2, -2, 4, 4, Color("#ae9e89"))
			_px(-2, -2, 4, 2, Color("#e5d5b9"))


func _cloud(x: int, y: int) -> void:
	_px(x-2, y, 6, 2, Color("#9388ae"))
	_px(x, y-2, 2, 4, Color("#9388ae"))
	_px(x-1, y-1, 4, 3, Color("#ccc4df"))
	_px(x-1, y-1, 3, 1, CLOUD)
	_px(x, y-2, 1.5, 1, CLOUD)
	_px(x-2, y, 5, 1, CLOUD)


func _contact(time: float) -> void:
	var t := clampf(time / 0.4, 0, 1)
	var line := Color("#c7674a")
	_px(3, -3, 21, 0.75, line)
	_px(3, 2.5, 21, 0.75, line)
	if t >= 1:
		return
	var radius := roundi(5 + 4 * t)
	var rise := roundi(4 * sin(PI*t))
	for side: int in [-1, 1]:
		_px(12, side*radius, 3, 1, Color("#fff2c4"))
		_px(12, side*radius+1, 3, 1, line)
		if small:
			continue
		var x := roundi(13 + side * (4 + 5*t))
		var y := side*(4 + rise)
		match skin:
			"forest":
				_px(x, y, 2, 1, LEAF)
				_px(x+side, y-1, 1, 1, MOSS)
			"ocean":
				_px(x, y, 2, 2, Color("#68aaae"))
				_px(x, y, 1, 1, FOAM)
				_px(x+2*side, y+1, 1, 1, Color("#85b8be"))
			"sky": _cloud(x, y)
