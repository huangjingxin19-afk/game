extends RefCounted
## Draw in screen pixels along the sensor axis, independently of the cut forecast.
const INK := Color("c35a32")
const CREAM := Color("fff5d9")
const PERIOD := 2.5


static func draw(board: Control, start: Vector2, axis: Vector2, length: int, motion) -> void:
	var tile: float = board.tile()
	var span := roundf(tile*length)
	var scale := clampf(roundf(tile/27.0),1.0,2.0)
	var phase := fmod(float(motion.idle_time),PERIOD)/PERIOD
	var ready: bool = motion.anticipation > 0.0
	var width := scale+1
	var ink := INK.lerp(Color("ffad53"),motion.anticipation*0.40)
	board.draw_set_transform(start.round(),axis.angle())
	# Only bubbles occupy the approach gap; the solid chevrons begin at the sensor.
	var gap: float = (Vector2(board.state.scissors.start)-motion.position).dot(axis)*tile
	var room := gap - 13.0*scale - 7.0
	if room > 8 and not ready:
		for j in 3:
			var u := fmod(phase+j*0.18,1.0)
			var opacity := smoothstep(0,0.15,u)*(1.0-smoothstep(0.80,1.0,u))
			var p := Vector2(-7-room*(1-u),sin(TAU*u+j)*3).round()
			var r := 3 if j==1 else 2
			var bubble := Rect2(p-Vector2.ONE*r,Vector2.ONE*(2*r+1))
			var tint := Color("49899b",opacity*0.80)
			board.draw_rect(bubble.grow_individual(-1,0,-1,0),tint)
			board.draw_rect(bubble.grow_individual(0,-1,0,-1),tint)
			board.draw_rect(bubble.grow(-1),Color("bce6e4",opacity))
			board.draw_rect(Rect2(bubble.position+Vector2.ONE,Vector2(2,2)),Color(CREAM,opacity))
	var left := 8*scale
	var right := span-3*scale
	var count := maxi(1,roundi((right-left)/(scale*7.0)))
	var step := (right-left)/count
	for j in count:
		var x := roundf(left+j*step)
		var size := roundf(left+(j+0.63)*step)-x
		var rect := Rect2(x,-floorf(width/2),size,width)
		var glow := maxf(0,1.0-absf(phase*1.65*(count+2)-1-j)*0.7)
		# Keep the direction and range readable without filling a real slit.
		if board.state.has("cut_edges") and _on_cut(board.state, floori((x+size*0.5)/tile)):
			rect.position.y = -1
			rect.size.y = 2
		else:
			board.draw_rect(rect.grow(1),CREAM)
		board.draw_rect(rect,ink.lerp(CREAM,glow*0.55))
	# Two stepped chevrons, then a diamond at the last reachable vertex.
	for border in [true,false]:
		var extra := 1 if border else 0
		var color := CREAM if border else ink
		for x in [0,4]:
			for y in range(-2,3):
				var point := Vector2((x+2-absi(y))*scale,(y-0.5)*scale+0.5).floor()
				board.draw_rect(Rect2(point,Vector2(1.5,1)*scale).grow(extra),color)
		for y in range(-2,3):
			var half := (2-absi(y))*scale
			board.draw_rect(Rect2(span-half,y*scale,2*half+1,scale).grow(extra),color)
	board.draw_rect(Rect2(span-1,0,3,scale),CREAM)
	board.draw_set_transform(Vector2.ZERO)


static func _on_cut(state: Dictionary, step: int) -> bool:
	var axis: Vector2i = state.scissors.direction
	var bond := preload("res://board/paper_links.gd").crossing(state.scissors.start + axis*step, axis)
	var top: Array = state.stacks.get(Vector2i(bond.x,bond.y),[])
	var other: Array = state.stacks.get(Vector2i(bond.z,bond.w),[])
	return not top.is_empty() and not other.is_empty() and top.back()==other.back() \
		and state.cut_edges.get(top.back(),{}).has(bond)
