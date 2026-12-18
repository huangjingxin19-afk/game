extends RefCounted
## One transient marker per board. The rule result is never written into the session.
const Rules = preload("res://board/fold_rules.gd")
const CORAL := Color("c74c41")
const LIGHT := Color("fff4d6")
const HOLD := 0.6
var hit := {}
var elapsed := 0.0
var released := false


func clear() -> void:
	hit = {}
	elapsed = 0.0
	released = false


func show(fold: Dictionary, after_release := false) -> void:
	hit = fold
	elapsed = 0.0
	released = after_release


func advance(delta: float) -> bool:
	if hit.is_empty():
		return false
	elapsed += delta
	if released and elapsed >= HOLD:
		clear()
	return true


static func message(fold: Dictionary, sky := false) -> String:
	var text := _describe(fold)
	return text.replace("来浪","来风").replace("海浪","阵风").replace("浪推","风推") if sky else text


static func _describe(fold: Dictionary) -> String:
	match fold.reason:
		"wave_blocked":
			if fold.get("upstream", false):
				return "这段墙挡住了来浪。"
			if fold.has("impact_edge"):
				return "纸贴着墙，浪推不动。"
			return "海浪推过这里时没有足够空间。"
		"wave_occupied": return "纸片会在受阻的位置停下。"
		"turn_blocked":
			match fold.get("exit_obstacle",""):
				"backflow": return "海浪会把纸推入漩涡，那里不能停留。" if not fold.has("turn") else "海浪会把纸推回漩涡，那里不能停留。"
				"outside": return "纸张会被甩出棋盘。"
				"wall": return "礁石挡住了甩出的路线。"
				"paper": return "甩出的路上有同色纸片。"
				"obstacle": return "这里没有足够的空间让纸离开漩涡。"
			if fold.has("impact_edge"):
				return "这段墙挡住了旋转。"
			if fold.has("overhang"):
				return "还有纸角在外面，先把整片纸收进纸轮。"
			return "纸张转到这里会受阻。"
		"out_of_bounds": return "纸张会从这里翻出棋盘。"
		"hole": return "纸张不能落在空洞上，也不能跨过空洞。"
		"wall": return "这段墙挡住了翻折。"
		"invalid_exit": return "传送出口不可用。"
		"one_side": return "折痕两侧都要有这张纸。"
	return "这里无法翻折。"


func draw(board) -> void:
	if hit.is_empty():
		return
	var alpha := 1.0 - smoothstep(0.38, HOLD, elapsed) if released else 0.9 + 0.1*cos(elapsed*4.0)
	var shake := roundf(2.0*sin(elapsed*TAU*8.0)) if released and elapsed < 0.25 else 0.0
	var ink := Color(CORAL, alpha)
	var light := Color(LIGHT, alpha)
	if hit.has("overhang"):
		for cell: Vector2i in hit.overhang:
			board.draw_rect(board._cell_rect(cell,3),Color(CORAL,0.16*alpha))
			_mark(board,ink,light,0.0,cell)
	else:
		_mark(board,ink,light,shake,hit.get("blocked_cell",Rules.NONE))


func _mark(board, ink: Color, light: Color, shake: float, cell: Vector2i) -> void:
	var box: Rect2 = board.board_rect()
	var tile: float = board.tile()
	var edge: Vector4i = hit.get("impact_edge", hit.get("blocked_edge", Vector4i.ZERO))
	var pos: Vector2
	var end := Vector2.ZERO
	var rim := false
	if edge != Vector4i.ZERO:
		pos = box.position + Vector2(edge.x,edge.y)*tile
		end = box.position + Vector2(edge.z,edge.w)*tile
	elif hit.has("blocked_cell"):
		pos = board._center(cell)
		if not box.has_point(pos):
			rim = true
			var outside := pos
			pos = pos.clamp(box.position,box.end)
			var along := Vector2.DOWN if outside.x != pos.x else Vector2.RIGHT
			pos = pos.clamp(box.position+along*tile*0.5,box.end-along*tile*0.5)
			end = pos + along*tile*0.5
			pos -= along*tile*0.5
	else:
		return # A one-sided fold only marks its crease.
	if rim or edge != Vector4i.ZERO:
		var normal := (end-pos).normalized().orthogonal()
		var shift := normal*shake
		board.draw_line(pos+shift,end+shift,light,6)
		board.draw_line(pos+shift,end+shift,ink,3)
		pos = (pos+end)*0.5 + shift
	else:
		pos.x += shake
		var rect := Rect2(pos-Vector2.ONE*tile*0.5, Vector2.ONE*tile).grow(-3)
		board.draw_rect(rect,Color(CORAL,0.14*ink.a))
		for corner in [Vector2.ONE,Vector2(-1,1),Vector2(1,-1),-Vector2.ONE]:
			var point: Vector2 = (pos+corner*rect.size*0.5).round()
			for axis in [Vector2.RIGHT,Vector2.DOWN]:
				var tip: Vector2 = point-corner*axis*roundf(tile*0.22)
				board.draw_line(point,tip,light,5)
				board.draw_line(point,tip,ink,3)
	if hit.has("path_from") and not hit.has("overhang"):
		var start: Vector2 = board._center(hit.path_from)
		if hit.reason == "turn_blocked" and not hit.has("exit_obstacle") and start != pos:
			var pivot: Vector2 = board._center(board.state.turntable.pivot)
			if board.state.turntable.get("eject",false):
				pivot -= Vector2.ONE*tile*0.5
			var radius := start-pivot
			var angle := radius.angle_to(pos-pivot)
			for i in range(0,12,2):
				board.draw_line(pivot+radius.rotated(angle*i/12),pivot+radius.rotated(angle*(i+1)/12),ink,2)
		elif hit.get("upstream",false):
			var dir := Vector2(board.state.wave.direction)
			var stop := pos-dir*tile*0.24
			var source := (pos-dir*tile*1.4).clamp(box.position,box.end)
			board.draw_dashed_line(source,stop,light,4,5)
			board.draw_dashed_line(source,stop,ink,2,5)
			for side in [-1,1]:
				board.draw_line(stop,stop-dir*6+dir.orthogonal()*side*5,ink,2)
		else:
			if start.distance_to(pos) > 1.0:
				board.draw_dashed_line(start,pos,ink,2,5)
	var unit := maxf(2.0,roundf(tile/21.0))
	for outline in [true,false]:
		for i in range(-2,3):
			for sign_y in [-1,1]:
				var dot := Rect2(pos.round()+Vector2(i,i*sign_y)*unit-Vector2.ONE*floorf(unit/2),Vector2.ONE*unit)
				board.draw_rect(dot.grow(2 if outline else 1), light if outline else ink)
