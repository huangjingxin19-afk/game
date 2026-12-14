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


static func forecast(board: Control, plan: Dictionary) -> void:
	for move: Dictionary in plan.moves:
		var area: Rect2 = board._cell_rect(move.final, 4)
		board.draw_rect(area,Color(WATER,0.35))
		board.draw_rect(area,RIM,false,2)
