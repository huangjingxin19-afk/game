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
	var width := scale+1
	var ink := INK.lerp(Color("ffad53"),motion.anticipation*0.65)
	board.draw_set_transform(start.round(),axis.angle())
	if not ((board.preview.get("valid",false) and board.preview.get("cut_count",0)>0) or board.cues.preparing=="scissors"):
		for i in length:
			bubble(board,Vector2((i+0.5)*tile,0),Vector2.RIGHT,i,false)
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

# Idle bubbles mark only the unblocked sensor. The forecast uses actual bites.
static func bubble(board: Control, center: Vector2, axis: Vector2, index: int, bright: bool) -> void:
	var motion = board.scissors
	var phase := float(motion.idle_time)*TAU/1.9 + index*2.3
	var fade := 1.0
	if motion.active:
		fade = 1.0-smoothstep(0,0.24,motion.elapsed)
	var tile: float = board.tile()
	var normal := Vector2(-axis.y,axis.x)
	var side := 1 if index%2 else -1
	# Stagger small bubbles across the line, keeping the dash itself clear.
	var drift := roundf(sin(phase)*tile*0.08)
	var gap := clampf(roundf(tile*0.22),7,11)
	var anchor := center + axis*drift
	var radius := 5 if bright else 3+index%2
	_bead(board,anchor+normal*side*(gap+roundf(sin(phase)*2)),radius,fade,bright)
	_bead(board,anchor+axis*tile*0.23-normal*side*(gap+roundf(cos(phase)*2)),3 if bright else 2,fade,bright)
	if tile >= 40:
		var lift := (1+sin(phase*2))*0.5
		_bead(board,anchor-axis*tile*0.20+normal*side*(gap+lift*4),2,fade*(0.55+0.45*lift),bright)


static func _bead(board: Control, p: Vector2, r: int, fade: float, bright: bool) -> void:
	var box := Rect2(p.round()-Vector2.ONE*r,Vector2.ONE*(2*r+1))
	var rim := Color("215e76",fade)
	var inset := 1 if r<4 else 2
	var water := Color("51bad3",fade)
	var fill := Color("b9f5ff" if bright else "95e2ed",fade)
	for layer in 3:
		var shape := box.grow(-layer)
		var ink: Color = [rim,water,fill][layer]
		var corner := 1 if layer == 2 else inset
		# Leave the stepped corners transparent on larger bubbles.
		if shape.size.x <= 3:
			board.draw_rect(shape,ink)
			break
		board.draw_rect(shape.grow_individual(-corner,0,-corner,0),ink)
		board.draw_rect(shape.grow_individual(0,-corner,0,-corner),ink)
	var glint := 1 if r<3 else 2
	board.draw_rect(Rect2(box.position+Vector2(inset,1),Vector2.ONE*glint),Color(Color.WHITE,fade))
