extends RefCounted
## Whole-pixel tile and upright force badge, shared by the board and guide stamps.
const RIM := Color("376579")
const WATER := Color("77b9be")
const FOAM := Color("fff7da")


# Five columns, seven rows. Keep the strokes crisp even in small guide stamps.
const DIGITS := [
	[4,12,4,4,4,4,14],
	[14,17,1,6,8,16,31],
	[30,1,1,14,1,1,30],
]


# Keep the arrow and grade proportional across the old 47/48 px scale break.
static func unit_for(tile: float, shared: bool) -> float:
	return maxf(1.0, roundf(tile * (0.66 if shared else 0.84)) / 21.0)


static func anchor_for(board: Control, shared: bool) -> Vector2:
	var center: Vector2 = board._center(board.state.wave.cell).round()
	if shared:
		center += Vector2.ONE * roundf(board.tile()*0.055)
	return center


static func grade_rect(board: Control) -> Rect2:
	var u := unit_for(board.tile(), true)
	return Rect2(anchor_for(board, true)+Vector2(3,1)*u, Vector2(9,11)*u).grow(1)


static func draw(board: Control, clock := 0.0, shared := false) -> void:
	var wave: Dictionary = board.state.wave
	if board.state.stacks.has(wave.cell) or board.push != null:
		return
	var center := anchor_for(board, shared)
	var u := unit_for(board.tile(), shared)
	var p := center-Vector2.ONE*u
	var sky: bool = board.stage_art != null and board.stage_art.id == "sky"
	if sky:
		_wind(board,p,u,wave)
	else:
		_tide(board,p,u,wave)
	if clock>0:
		_glint(board,p,u,sky,wave.grade,clock)
	_badge(board,center,u,sky,wave.grade)


static func _badge(board: Control, center: Vector2, u: float, sky: bool, grade: int) -> void:
	var ink := Color("504467") if sky else Color("264d61")
	var edge := Color("897bb0") if sky else RIM
	var fill := Color("fffaf0") if sky else Color("ffe6ae")
	var shade := Color("d5caea") if sky else Color("e5b87b")
	board.draw_set_transform(center,0,Vector2.ONE*u)
	board.draw_rect(Rect2(4,1,7,11),edge)
	board.draw_rect(Rect2(3,2,9,9),edge)
	board.draw_rect(Rect2(4,2,7,9),fill)
	board.draw_rect(Rect2(4,10,7,1),shade)
	board.draw_rect(Rect2(4,2,5,1),Color("fffef3"))
	var glyph: Array = DIGITS[grade-1]
	for y in 7:
		for x in 5:
			if int(glyph[y]) & (16 >> x):
				board.draw_rect(Rect2(5+x,3+y,1,1),ink)
	board.draw_set_transform(Vector2.ZERO,0)


static func _glint(board: Control, p: Vector2, u: float, sky: bool, grade: int, clock: float) -> void:
	# Keep the number and arrow steady. Only the rim catches the breeze or foam.
	var phase := fmod(clock,3.8-0.45*grade)
	for i in grade:
		var t := phase-i*0.19
		if t<0 or t>=0.8:
			continue
		var at := p+Vector2(roundf(t*9)-4,-6 if sky else -7)*u
		board.draw_rect(Rect2(at,Vector2(3 if sky else 2,1)*u),FOAM)
		board.draw_rect(Rect2(at+Vector2(1,-1)*u,Vector2.ONE*u),FOAM)


static func _tide(board: Control, p: Vector2, u: float, wave: Dictionary) -> void:
	for k in 3:
		var c: Color = [RIM, FOAM, WATER][k]
		var a := (10-k)*u
		board.draw_rect(Rect2(p-Vector2(a,a-2*u),Vector2(2*a,2*a-4*u)),c)
		board.draw_rect(Rect2(p-Vector2(a-2*u,a),Vector2(2*a-4*u,2*a)),c)
	var d := Vector2(wave.direction)
	var side := d.orthogonal()
	var origin := p
	for j in range(-5,6):
		var line := origin+d*j*u
		board.draw_rect(Rect2(line-Vector2.ONE*u,Vector2.ONE*u*2),RIM)
		if j >= 0:
			for sign_y in [-1,1]:
				var q: Vector2 = origin+(d*j+side*(5-j)*sign_y)*u
				board.draw_rect(Rect2(q-Vector2.ONE*u,Vector2.ONE*u*2),RIM)


static func _wind(board: Control, p: Vector2, u: float, wave: Dictionary) -> void:
	var ink := Color("526594")
	var d := Vector2(wave.direction)
	board.draw_set_transform(p,d.angle(),Vector2.ONE*u)
	for k in 3:
		var tint: Color = [ink,Color("fffaf0"),Color("bbe3f2")][k]
		board.draw_rect(Rect2(-10+k,-5+k,20-2*k,12-2*k),tint)
		board.draw_rect(Rect2(-7+k,-8+k,14-2*k,17-2*k),tint)
		board.draw_rect(Rect2(-4+k,-10+k,8-2*k,20-2*k),tint)
	for r in [Rect2(-7,-1,13,2),Rect2(-5,-4,6,1),Rect2(0,-6,2,3),Rect2(-2,-6,2,1),
			Rect2(-5,3,5,1),Rect2(2,-4,2,2),Rect2(4,-3,2,2),Rect2(6,-1,2,2),
			Rect2(4,1,2,2),Rect2(2,2,2,2)]:
		board.draw_rect(r,ink)
	board.draw_set_transform(Vector2.ZERO,0)


# Lane coordinates come from the same scan as the impulse, including holes and walls.
static func idle(board: Control, clock: float) -> void:
	var phase := fmod(clock, 3.8)
	if phase > 0.85:
		return
	var wave: Dictionary = board.state.wave
	var lane := preload("res://board/mechanisms/blower.gd").channel(board.state,wave.cell,wave.direction)
	if lane.is_empty():
		return
	var sky: bool = board.stage_art != null and board.stage_art.id == "sky"
	var d := Vector2(wave.direction)
	var start: Vector2 = board._center(lane.front()) - d * board.tile()*0.5
	_rill(board,start+d*(2+phase*board.tile()*0.32),d,sky,sin(PI*phase/0.85)*0.75)


static func _rill(board: Control, p: Vector2, d: Vector2, sky: bool, alpha: float) -> void:
	var u := maxf(1,roundf(board.tile()/26))
	var n := d.orthogonal()
	var ink := Color("7887b3" if sky else "398eaa",alpha)
	var light := Color("fffdf1" if sky else "deffff",alpha)
	for i in range(-3,4):
		var y := (1 if i>1 else 0) if sky else (-1 if absi(i)<2 else 0)
		var pos := (p+(d*i+n*y)*u).round()
		board.draw_rect(Rect2(pos+n*u,Vector2.ONE*u),ink)
		board.draw_rect(Rect2(pos,Vector2.ONE*u),light)
	if not sky:
		board.draw_rect(Rect2((p+(d*2-n*2)*u).round(),Vector2.ONE*u),light)


static func _arrow(board: Control, p: Vector2, d: Vector2, ink: Color, fill: Color) -> void:
	var u := maxf(1,roundf(board.tile()/28))
	for border in [1,0]:
		for j in range(-3,4):
			var pos := (p+(d*(1-absi(j))+d.orthogonal()*j)*u).round()
			board.draw_rect(Rect2(pos-Vector2.ONE*u,Vector2.ONE*u*2).grow(border),ink if border else fill)


static func stop_mark(board: Control, edge: Vector4i, alpha: float) -> void:
	var tile: float = board.tile()
	var start: Vector2 = board.board_rect().position + Vector2(edge.x,edge.y)*tile
	var d := Vector2(edge.z-edge.x,edge.w-edge.y)
	var n := d.orthogonal()
	var u := maxf(1,roundf(tile/29))
	var center := (start+d*tile*0.5).round()
	for border in [1,0]:
		var size := d.abs()*roundf(tile*0.62)+n.abs()*u*2
		var ink := Color("925328" if border else "ffda78",alpha)
		board.draw_rect(Rect2((center-size/2).round(),size).grow(border),ink)
		for sign_x in [-1,1]:
			var pos: Vector2 = center+d*sign_x*roundf(tile*0.28)
			board.draw_rect(Rect2(pos-Vector2.ONE*2*u,Vector2.ONE*4*u).grow(border),ink)


static func forecast(board: Control, plan: Dictionary) -> void:
	var sky: bool = board.stage_art != null and board.stage_art.id == "sky"
	var ink := Color("6874ab") if sky else RIM
	var tint := Color("a3cbf5",0.27) if sky else Color(WATER,0.26)
	var d := Vector2(board.state.wave.direction)
	var tile: float = board.tile()
	var first: Vector2 = board._center(plan.lane.front())-d*tile*0.5
	var clock: float = board.wave_clock if board.wave_motion else 0.0
	for cell in plan.lane:
		var center: Vector2 = board._center(cell)
		board.draw_line(center-d*tile*0.5,center+d*tile*0.5,tint,roundf(tile*0.54))
	for g in plan.groups:
		board.cues.outline(board,g.cells,Color("ffe497") if g.distance==0 else FOAM)
		if g.distance==0:
			continue
		for pos: Vector2i in g.cells:
			var area: Rect2 = board._cell_rect(pos+board.state.wave.direction*g.distance,5)
			var shared: bool = not board._goal_ids(pos+board.state.wave.direction*g.distance).is_empty()
			board.draw_rect(area,Color(board.PALE[g.paper],0.18 if shared else 0.48))
			board.draw_rect(area,board.PAPER[g.paper],false,2)
	for i in plan.lane.size():
		for side in [-1,1]:
			var along: float = i+fposmod(clock*0.94+side*0.17,1.0)
			if along<0.17 or along>plan.lane.size()-0.17:
				continue
			var clear_center: bool = not board._goal_ids(plan.lane[i]).is_empty()
			var track: float = side * (0.29 if clear_center else 0.18)
			_rill(board, first+(d*along+d.orthogonal()*track)*tile,d,sky,0.94)
		# Leave the center of every target readable, even under moving paper.
		var pos: Vector2i = plan.lane[i]
		if board._goal_ids(pos).is_empty() and pos != board.state.wave.cell and (i == 0 or i % 2 == 0):
			_arrow(board,board._center(pos),d,ink,FOAM)
	var wave: Dictionary = board.state.wave
	draw(board,0.0,not board._goal_ids(wave.cell).is_empty())


# The ejected cargo and the paper driven into the water can be different.
# Show two independent paths, never a valid landing ghost.
static func conflict(board: Control, fold: Dictionary) -> void:
	if fold.has("turn"):
		var turn: Dictionary = fold.turn
		for target in turn.targets.values():
			if target == board.state.wave.cell:
				_path(board,target-turn.shift,target,true)
				break
	for move in fold.wave.moves:
		if move.final == fold.blocked_cell and move.from != move.final:
			_path(board,move.from,move.final,false)
			break


static func _path(board: Control, source: Vector2i, dest: Vector2i, arc: bool) -> void:
	if source == dest:
		return
	var a: Vector2 = board._center(source)
	var b: Vector2 = board._center(dest)
	var d := (b-a).normalized()
	var tile: float = board.tile()
	var ink := RIM if arc else Color("9c443b")
	var fill := Color("9fe7e7" if arc else "ff9d80")
	var length := a.distance_to(b)-tile*0.42
	for i in range(0,int(length),7):
		var t := i / length
		var pos := a+d*i
		if arc:
			pos += d.orthogonal()*tile*0.20*sin(PI*t)
		board.draw_rect(Rect2(pos.round()-Vector2.ONE*2,Vector2.ONE*5),ink)
		board.draw_rect(Rect2(pos.round()-Vector2.ONE,Vector2.ONE*3),fill)
	_arrow(board,b-d*tile*0.36,d,ink,fill)
