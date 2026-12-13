extends RefCounted

const TRAVEL_START := 0.16
const SINK_START := 0.60
const INK := Color("615339")
const GOLD := Color("ffdf7c")
const MOSS := Color("769352")
var phase := 0.0
var active := []


func reset() -> void:
	phase = 0.0
	active = []


func depth(state: Dictionary, edge: Vector4i) -> float:
	for i in active:
		if edge in state.plates[i].edges:
			return smoothstep(SINK_START,1.0,phase)
	return 0.0


func leaf(board, p: Vector2, u: float, color: Color) -> void:
	for row in 6:
		var x: int = [2,0,-1,-2,-2,-1][row]
		var w: int = [2,4,5,5,4,2][row]
		board.draw_rect(Rect2((p+Vector2(x,row-3)*u).round(),Vector2(w*u,u)),color)
	board.draw_line(p+Vector2(-2,3)*u,p+Vector2(1,0)*u,INK,u)


func draw(board: Control) -> void:
	var s: Dictionary = board.state
	if not s.has("plates"):
		return
	var u := maxf(1,roundf(board.tile()/25))
	for i in s.plates.size():
		var plate: Dictionary = s.plates[i]
		var p: Vector2 = board._center(plate.cell).round()
		var t := phase if i in active else (1.0 if plate.open else 0.0)
		var press := smoothstep(0.0,0.22,t)
		var nearest: Vector2 = Vector2.INF
		for edge in plate.edges:
			var center: Vector2 = board.board_rect().position+board.tile()*Vector2(edge.x+edge.z,edge.y+edge.w)*0.5
			if center.distance_squared_to(p)<nearest.distance_squared_to(p):
				nearest = center
		for edge in plate.edges:
			if edge not in s.wall_edges:
				continue
			var end: Vector2 = board.board_rect().position+board.tile()*Vector2(edge.x+edge.z,edge.y+edge.w)*0.5
			if not end.is_equal_approx(nearest):
				continue
			var count := maxi(6,roundi((absf(end.x-p.x)+absf(end.y-p.y))/u))
			for j in range(1,count+1):
				var f := float(j)/count
				var bend := Vector2(end.x,p.y)
				var at := p.lerp(bend,f).lerp(bend.lerp(end,f),f)
				at = (at+Vector2(sin(f*TAU)*u,cos(f*TAU)*u)).snapped(Vector2.ONE*u)
				var lit := absf(f-clampf((t-TRAVEL_START)/0.46,0,1))<0.12 and t>0.15
				board.draw_rect(Rect2(at-Vector2.ONE*u,Vector2.ONE*2*u),GOLD if lit else MOSS)
				if j%12==0:
					var dir := 1 if j%24==0 else -1
					board.draw_rect(Rect2(at+Vector2(u*dir,-u*2),Vector2(2*u,u*2)),MOSS if not lit else GOLD)
					board.draw_rect(Rect2(at+Vector2(2*u*dir,-3*u),Vector2(2*u,u)),INK if not lit else GOLD)
			if t < 0.68:
				board.draw_rect(Rect2(end-Vector2.ONE*4*u,Vector2.ONE*8*u),INK)
				leaf(board,end,u,GOLD)
		if plate.cell in s.stacks:
			p += Vector2(0,board.tile()*0.17*press)
		var scale := 1.0-press*0.36
		for layer in 4:
			var radius := (8-layer)*u*scale
			var mid := p+Vector2(0,[2,1,0,0][layer]*u*(1.0-press))
			var color: Color = [INK,Color("94916b"),Color("e5dcae"),Color("869653") if press>0.4 else Color("68744e")][layer]
			for j in range(-4,5):
				var half: float = radius*[1.0,1.0,0.91,0.78,0.48][absi(j)]
				board.draw_rect(Rect2((mid+Vector2(-half,j*radius/5)).round(),Vector2(roundf(2*half),ceilf(radius/5)+1)),color)
		leaf(board,p,u,Color("fff6bc") if press>0.5 else GOLD)
		if t>0 and t<0.4:
			for j in 8:
				var pos := p+Vector2.RIGHT.rotated(j*PI/4)*u*(7+t*15)
				board.draw_rect(Rect2(pos.round(),Vector2.ONE*2*u),GOLD)
