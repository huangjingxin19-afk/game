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
			_vine(board,p,edge,t)
			if t < 0.68:
				_gate_badge(board,end.round(),t)

		_draw_plate(board,p,press)


# The same cross-section marks the switch and its gate. Leaves only mark helper sheets.
const RINGS := [
	"....######....",
	"..##++++++##..",
	".#+::::::::+#.",
	".#+::####:::#.",
	"#+::#::::#:::#",
	"#+:#::##::#::#",
	"#::#::##::#::#",
	"#:::#::::#:::#",
	".#:::####:::#.",
	".#::::::::::#.",
	"..##::::::##..",
	"....######....",
]
const BADGE_RINGS := [
	"..####..",
	".#++++#.",
	"#::::::#",
	"#::##::#",
	"#::##::#",
	"#::::::#",
	".#::::#.",
	"..####..",
]


func _rings(board: Control, center: Vector2, u: float, press: float, small := false) -> void:
	var rows := BADGE_RINGS if small else RINGS
	var origin := center - Vector2(rows[0].length(),rows.size())*u*0.5
	var bark := Color("91542f").lerp(Color("496439"),press)
	var wood := Color("efbd76").lerp(Color("d2e39e"),press)
	for y in rows.size():
		var row: String = rows[y]
		var x := 0
		while x < row.length():
			var end := x+1
			while end < row.length() and row[end]==row[x]:
				end += 1
			if row[x]!=".":
				var ink := bark if row[x]=="#" else (Color("fff1bf") if row[x]=="+" else wood)
				board.draw_rect(Rect2(origin+Vector2(x,y)*u,Vector2(end-x,1)*u),ink)
			x = end


# The front lip recedes as the switch is pressed.
func _draw_plate(board: Control, p: Vector2, press: float) -> void:
	var u := maxf(1,roundf(board.tile()/30.0))
	var drop := roundf(press*2)
	var face := p+Vector2.DOWN*u*(drop-1)
	var stone := Color("e6e1bc").lerp(Color("b6cb98"),press)
	_slab(board,p+Vector2.DOWN*u,u,11,10,INK)
	_slab(board,p+Vector2.DOWN*u,u,10,9,Color("aaa47e"))
	_slab(board,face,u,11,9,INK)
	_slab(board,face,u,10,8,Color("fff4cf").lerp(stone,press))
	_slab(board,face+Vector2.DOWN*u,u,10,7,stone)
	board.draw_rect(Rect2(face+Vector2(-8,7)*u,Vector2(16,1)*u),Color("c4bd92"))
	_rings(board,face,u,press)


func _slab(board: Control, center: Vector2, u: float, w: int, h: int, color: Color) -> void:
	for inset in 3:
		var half := Vector2(w-inset,h-2+inset)*u
		board.draw_rect(Rect2(center-half,half*2),color)


# Follow the seam above the plate row and meet the near end of the gate.
func _vine(board: Control, p: Vector2, edge: Vector4i, t: float) -> void:
	var tile: float = board.tile()
	var u := maxf(1,roundf(tile/30.0))
	var origin: Vector2 = board.board_rect().position
	var a := origin+Vector2(edge.x,edge.y)*tile
	var b := origin+Vector2(edge.z,edge.w)*tile
	var end := a if p.distance_to(a)<p.distance_to(b) else b
	var short := absf(end.y-p.y)<=tile*0.51
	var y := p.y+signf(end.y-p.y)*(tile*0.5+u*4)
	if short:
		y = end.y
	var r := minf(u*3,absf(end.x-p.x)*0.25)
	var dx := signf(end.x-p.x)*r
	var path := PackedVector2Array([p,Vector2(p.x,y+signf(p.y-y)*r),Vector2(p.x+dx,y)])
	if not short:
		path.append(Vector2(end.x-dx,y))
		path.append(Vector2(end.x,y+signf(end.y-y)*r))
	path.append(end)
	var total := 0.0
	for i in path.size()-1:
		total += path[i].distance_to(path[i+1])
	var walked := 0.0
	for i in path.size()-1:
		var delta := path[i+1]-path[i]
		var length := delta.length()
		var normal := delta.normalized().orthogonal()
		var steps := ceili(length/u)
		for j in steps:
			var f := float(j)/steps
			var distance := walked+length*f
			var lit := t>0.15 and absf(distance/total-clampf((t-TRAVEL_START)/0.46,0,1))<0.12
			var bend := roundf(sin(f*TAU)*1.1) if not short and steps>10 else 0.0
			var at := (path[i]+delta*f+normal*u*bend).snapped(Vector2.ONE*u)
			var stem := Color("788451")
			if short and i==2:
				at.y = roundf(y)
				board.draw_rect(Rect2(at-Vector2(u,1),Vector2(2*u,2)),GOLD if lit else stem)
				if j==steps-5:
					board.draw_rect(Rect2(at+Vector2(-2,1),Vector2(4,4)),MOSS)
					board.draw_rect(Rect2(at+Vector2(0,3),Vector2(4,3)),Color("a4b670"))
				continue
			board.draw_rect(Rect2(at-Vector2.ONE*u,Vector2.ONE*u*2),GOLD if lit else stem)
			board.draw_rect(Rect2(at-Vector2.ONE*u,Vector2.ONE*u),GOLD if lit else Color("a4b670"))
			if j%18==8 and steps-j>4 and distance>tile*0.42:
				var side := normal if j%36==8 else -normal
				var tip := at+side*u*2
				board.draw_rect(Rect2(tip-Vector2.ONE*u,Vector2.ONE*3*u),GOLD if lit else MOSS)
				board.draw_rect(Rect2(tip+side*u+delta.normalized()*u,Vector2.ONE*2*u),GOLD if lit else Color("a4b670"))
		walked += length



func _gate_badge(board: Control, center: Vector2, t: float) -> void:
	var u := maxf(1,roundf(board.tile()/30.0))
	var lit := smoothstep(0.50,0.62,t)
	_slab(board,center,u,5,6,INK)
	_slab(board,center,u,4,5,Color("bf8b57"))
	_slab(board,center-Vector2.DOWN*u,u,4,4,Color("ffe9b2"))
	_slab(board,center,u,4,4,Color("f6d59b").lerp(GOLD,lit))
	_rings(board,center,u,lit,true)
