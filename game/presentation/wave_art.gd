extends RefCounted
## Tide tile: pale foam, a direction arrow and one pip per cell of force.
const RIM := Color("376579")
const WATER := Color("77b9be")
const FOAM := Color("fff7da")


static func draw(board: Control) -> void:
	var wave: Dictionary = board.state.wave
	if board.state.stacks.has(wave.cell) or board.push != null:
		return
	var p: Vector2 = board._center(wave.cell).round()
	var u := maxf(1,roundf(board.tile()/28.0))
	if board.stage_art != null and board.stage_art.id == "sky":
		_wind(board, p, u, wave)
		return
	for k in 3:
		var c: Color = [RIM, FOAM, WATER][k]
		var a := (10-k)*u
		board.draw_rect(Rect2(p-Vector2(a,a-2*u),Vector2(2*a,2*a-4*u)),c)
		board.draw_rect(Rect2(p-Vector2(a-2*u,a),Vector2(2*a-4*u,2*a)),c)
	var d := Vector2(wave.direction)
	var side := d.orthogonal()
	var origin := p-Vector2(0,u)
	for j in range(-5,6):
		var line := origin+d*j*u
		board.draw_rect(Rect2(line-Vector2.ONE*u,Vector2.ONE*u*2),RIM)
		if j >= 0:
			for sign_y in [-1,1]:
				var q: Vector2 = origin+(d*j+side*(5-j)*sign_y)*u
				board.draw_rect(Rect2(q-Vector2.ONE*u,Vector2.ONE*u*2),RIM)
	for j in wave.grade:
		var dot := p+Vector2((2*j-wave.grade+1)*2-1,5)*u
		board.draw_rect(Rect2(dot,Vector2.ONE*u*2),FOAM)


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
	for j in wave.grade:
		board.draw_rect(Rect2((2*j-wave.grade+1)*2-1,5,2,2),ink)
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
