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


static func forecast(board: Control, plan: Dictionary) -> void:
	var sky: bool = board.stage_art != null and board.stage_art.id == "sky"
	var ink := Color("6874ab") if sky else RIM
	var tint := Color("a3cbf5",0.32) if sky else Color(WATER,0.28)
	var d := Vector2(board.state.wave.direction)
	for cell in plan.lane:
		var center: Vector2 = board._center(cell)
		var half: Vector2 = d*board.tile()*0.5
		board.draw_line(center-half,center+half,tint,board.tile()*0.42)
		board.draw_dashed_line(center-half,center+half,Color(ink,0.65),2,5)
	for g in plan.groups:
		for cell in g.cells:
			var rect: Rect2 = board._cell_rect(cell,2)
			for side in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				if not g.cells.has(cell+side):
					var mid := rect.get_center()+Vector2(side)*rect.size*0.5
					var span := Vector2(side).orthogonal()*rect.size*0.5
					board.draw_line(mid-span,mid+span,FOAM,2)
	for move in plan.moves:
		var area: Rect2 = board._cell_rect(move.final,5)
		board.draw_rect(area,Color(board.PAPER[move.paper],0.46))
		board.draw_rect(area,ink,false,2)

	# Keep the direction and grade readable under compound landing previews.
	var wave: Dictionary = board.state.wave
	var shared: bool = not board._goal_ids(wave.cell).is_empty()
	if board.state.stacks.has(wave.cell):
		_badge(board,anchor_for(board,shared),unit_for(board.tile(),shared),sky,wave.grade)
	else:
		draw(board,0.0,shared)
