extends RefCounted
## Board-local pixel art. All lengths in the art helpers use 27 units per cell.
const Platform = preload("cloud_platform.gd")
const CREAM = "fffdf3"
const LILAC = "8279a9"
const ICE = "ceeff2"
var board: Control
var clock := 0.0
var t := -1.0
var c: Vector2
var unit: float
var sign_dir: int
var angle := 0.0
var sky: bool
var eject: bool
var button: Vector2i
var turn := {}
var cue := {}
var spin := 0.0
var breeze := 0.0
var active: bool:
	get: return not turn.is_empty()


func start(data: Dictionary) -> void:
	turn = data
	t = 0.0


func finish() -> void:
	turn = {}
	t = -1.0


func duration() -> float:
	return 1.06 if turn.landed.turntable.button.x >= 0 else 0.90


func background(canvas: Control) -> void:
	board = canvas
	var device: Dictionary = board.state.turntable
	sign_dir = device.sign
	eject = device.get("eject",false)
	c = board._center(device.pivot)
	if eject:
		c -= Vector2.ONE * board.tile() * 0.5
	button = device.button
	sky = button.x >= 0
	unit = board.tile() / 27.0
	cue = board.preview.get("turn", board.preview.get("wave_turn", {})) if board.preview.get("valid",false) else {}
	if sky:
		Platform.base(board, device.pivot)
		var motion := PI/2*smoothstep(0.23,0.80,t) + 0.055*sin(PI*smoothstep(0.80,1.04,t))
		# The cargo already occupies its previous landing coordinates.
		# Only the rotor itself needs the cumulative orientation.
		angle = sign_dir*motion
		origin_at(c)
		windmill(round(sin(clock*2.3)*1.5 + rise()*5), device.phase*PI/2 + angle)
		origin_at(board._center(button))
		blob(Vector2(0,4),9,"9787af44")
		var pos := Vector2(0,round(sin(clock*3))-3*sin(PI*smoothstep(0,0.38,t)))
		if not board.state.stacks.has(button):
			var release := 1.0 - smoothstep(0.0,0.22,t) if active else 0.0
			cloud(pos,1.1 - 0.28*release)
			windmark(pos)
		reset_xf()
	else:
		if eject:
			angle = sign_dir*PI/2*smoothstep(0.06,0.86,t)
			_pool()
			return
		angle = sign_dir*PI/2*smoothstep(0.26,0.73,t)
		vortex()
		for y in range(-1, 2):
			for x in range(-1, 2):
				var cell: Vector2i = device.pivot + Vector2i(x,y)
				board.draw_rect(board._cell_rect(cell), Color("#559fc21a"))


func advance(delta: float, previewing: bool) -> void:
	clock += delta
	var speed := 0.9 if previewing else 0.37
	if active:
		t += delta
		speed += 5.0*sin(PI*clampf(t/0.88,0,1))
	spin = fmod(spin + delta*speed, TAU)
	breeze = fmod(breeze + delta*speed, 4.0)


func rise() -> float:
	return smoothstep(0.05,0.28,t)*(1-smoothstep(0.74,1.06,t))


func draw_moving() -> void:
	board._draw_papers(turn.rest)
	if sky:
		Platform.rim(board,self)
	var offset := Vector2.ZERO
	var lift := rise()*2.5*unit
	if eject:
		# Bow toward the incoming side, then sweep into the exact landing.
		# Both the turn and the arc come to rest on the same frame.
		var suction := sin(PI*smoothstep(0.0,0.68,t))
		var travel := smoothstep(0.20,0.86,t)
		var exit_delta := Vector2(turn.shift)
		var side := exit_delta.rotated(-sign_dir*PI/2)
		var arc := side*1.48*travel*(1.0-travel)
		offset = (exit_delta*pow(travel, 1.35) + arc + turn.inward.rotated(angle)*0.14*suction)*board.tile()
		lift = unit*suction
	elif not sky:
		var pull := smoothstep(0.10,0.26,t)*(1-smoothstep(0.45,0.76,t))
		var overshoot := smoothstep(0.62,0.78,t)*(1-smoothstep(0.78,0.90,t))
		offset = turn.inward.rotated(angle)*board.tile()*(0.37*pull - 0.08*overshoot)
		lift = 1.5*unit*pull
	var m := Transform2D(angle,Vector2.ZERO)
	m.origin = c - m*c + offset + Vector2.UP*lift
	board.draw_set_transform_matrix(m)
	board._draw_papers(turn.cargo)
	if turn.carries:
		board.portal.draw_entry(board, turn.landed.entry, false, rise())
	if not sky and lift > 0.2:
		var rect: Rect2 = board._cell_rect(turn.contact)
		var corner := Vector2(signf(turn.inward.x), signf(turn.inward.y))
		if corner.x == 0: corner.x = 1
		if corner.y == 0: corner.y = -1
		var at := rect.get_center() + corner * rect.size/2
		var left := at - Vector2(corner.x,0)*lift*5
		var right := at - Vector2(0,corner.y)*lift*5
		var tip := at - corner*lift*3.4
		board.draw_colored_polygon([left,at,right],Color("72b6bb"))
		var shadow := Vector2(-2,3)*minf(1.0,lift)
		board.draw_colored_polygon([left+shadow,right+shadow,tip+shadow],Color("537969"))
		board.draw_colored_polygon([left,right,tip],Color("f1f7d7"))
		board.draw_line(left,right,Color("fffde5"),1.5)
	reset_xf()


func foreground(stacks: Dictionary) -> void:
	if not sky:
		var ready := not cue.is_empty() or active
		var foam := Color("#fffdeb") if ready else Color("#fffdebab")
		for x in [-1,1]:
			for y in [-1,1]:
				var corner := c + Vector2(x,y)*unit*(25 if eject else 38)
				for i in (5 if ready else 2):
					for d in [Vector2(x,0), Vector2(0,y)]:
						var at: Vector2 = corner - d*unit*i*4
						board.draw_rect(Rect2(at.round(), Vector2.ONE * ceilf(unit*1.5)), foam)
		if not cue.is_empty():
			board.cues.outline(board, cue.cargo, Color("#b6f6ff"))
	if sky:
		var src: Vector2 = board._center(button)
		# The wheel already took its turn. A passenger arriving by wind
		# depresses the cloud without a second pulse or a second wind line.
		var occupied: bool = stacks.has(button)
		var press := smoothstep(0.0,0.18,t) if active else 1.0
		if board.push != null and board.push.button_travel > 0:
			var remaining: float = board.push.button_travel - board.push.flow.travel
			occupied = remaining < 0.5
			press = 1.0-smoothstep(0.0,0.5,remaining)
		if occupied:
			origin_at(src)
			cloud(Vector2(0,press),1.03-0.26*press)
			windmark(Vector2.ZERO,not active or t > 0.4)
			reset_xf()
		if not cue.is_empty() or (active and t < 0.4):
			origin_at(src)
			var radius := 12.0 if not active else 11.0 + 4.0*t/0.4
			for i in 16:
				var point: Vector2 = polar(TAU*i/16,radius)
				px(point.x,point.y,2,2,"f5c96a" if i%2==0 else "fff5c5")
			reset_xf()
		var releasing: bool = board.state.stacks.has(button) and not cue.is_empty() and board.preview.valid
		if stacks.has(button) or releasing:
			origin_at(src)
			_stored_wind(releasing)
			reset_xf()
		if not cue.is_empty() or (active and t < 0.60):
			wind_line(src)
		if rise() > 0:
			origin_at(c)
			for j in 5:
				var p = polar(angle+j*TAU/5,34+11*t)
				blob(p,roundi(rise()*2),CREAM)
				px(p.x+4,p.y-2,2,1,ICE)
			reset_xf()
	elif not cue.is_empty() or active:
		var data := turn if active else cue
		var hit: Vector2 = board._center(data.contact)
		var heading := (hit-c).angle()
		if t < 0.15:
			origin_at(hit)
			for i in 2:
				var u := fmod(1.5*clock+i*0.5,1.0)
				arclet(Vector2.ZERO,4+u*12,heading+1.7,2.9,Color(1,1,0.91,1-u),1)
		elif t < 0.9:
			origin_at(c)
			var u := (t-0.15)/0.75
			for i in 16:
				var p = polar(heading+angle-sign_dir*(i%8)*0.105,17+u*(15+i%6*3))
				px(p.x,p.y,1+i%2,1,Color(1,1,0.96,sin(u*PI)))
		reset_xf()
	for source: Vector2i in ({} if board.preview.has("wave") else cue.get("targets", {})):
		var box: Rect2 = board._cell_rect(cue.targets[source],4)
		var color: int = cue.cargo[source].back()
		var tint: Color = board.PALE[color]
		tint.a = 0.53
		board.draw_rect(box,tint)
		board.draw_rect(box,board.PAPER[color],false,2)
		board.draw_rect(box.grow(-2),Color("fff5b5"),false,2)
	if eject and not active and not cue.is_empty():
		var d := Vector2(cue.shift).normalized()
		var normal := Vector2(-d.y,d.x)
		var tip := c + d*unit*20
		var tail := tip - d*unit*11
		for width in [5,3]:
			var ink := Color("265769") if width==5 else Color("fff4b7")
			board.draw_line(tail,tip,ink,width*unit)
			for side in [-1,1]:
				board.draw_line(tip,tip + (normal*side-d)*unit*5,ink,width*unit)
	if sky and not active:
		Platform.rim(board,self)
	board = null


# Two short coiling gusts stay close to the pressed plate. They unwind
# toward the wheel only when the resolved preview actually releases it.
func _stored_wind(releasing: bool) -> void:
	var phase := clock * 2.6
	for side: int in [-1,1]:
		var anchor := Vector2(side*8, -4+side*sin(phase))
		var radius := 2.3 + 0.5*sin(phase) + (1.3 if releasing else 0.0)
		for j in 11:
			var f := j/10.0
			var angle_at := side*(f*4.7 - 0.4 + 0.28*sin(phase))
			var p: Vector2 = anchor + polar(angle_at,radius*(1.0-0.72*f))
			px(p.x,p.y+1,1,1,LILAC)
			px(p.x,p.y,1,1,"ffe393" if releasing else CREAM)
		px(side*9-2, 2+round(sin(phase)), 4, 1, ICE)


func wind_line(src: Vector2) -> void:
	var length := (c-src).length()/unit - 29
	board.draw_set_transform(src,(c-src).angle(),Vector2.ONE*unit)
	var steps := ceili(length*1.5)
	for i in 3:
		for j in steps:
			var u := float(j)/steps
			if t>=0 and (u>t/0.30 or u<(t-0.22)/0.38): continue
			if t<0 and posmod(j-int(clock*25)+i*4,12)<5: continue
			var y := sin(u*5.1)*6+i*3+u*3
			var x := 9+u*length
			px(x,y+1,2,1,"ac9ed3")
			px(x,y,2,1,"fff9d7" if t>=0 else CREAM)
	reset_xf()


func px(x,y,w,h,col):
	board.draw_rect(Rect2(round(x),round(y),w,h),Color(col))


func blob(p,r,col):
	for j in range(-r,r+1):
		var a=roundi(sqrt((r+0.25)*(r+0.25)-j*j))
		px(p.x-a,p.y+j,a*2+1,1,col)


func polar(a,r):
	return Vector2.from_angle(a)*r


func arclet(o,r,a,length,col,width=1):
	var count=ceili(abs(length)*r*1.6)+1
	for j in count:
		var p=o+polar(a+j*length/count,r)
		px(p.x,p.y,width,width,col)


func reset_xf():
	board.draw_set_transform(Vector2.ZERO)


func origin_at(where):
	board.draw_set_transform(where,0,Vector2.ONE*unit)


## 60-pixel pool from the two-bank prototype. Mirror the spiral for left turns.
func _pool() -> void:
	var scale: float = board.tile()/30.0
	board.draw_set_transform(c,0,Vector2.ONE*scale)
	var pull := sin(PI*smoothstep(0.0,0.55,t))
	for i in 4:
		px((i%2-1)*30,(i/2-1)*30,30,30,"cee5df" if i in [0,3] else "bedbdf")
	for layer in 10:
		var radius := 28-layer*2.35
		for y in range(-floori(radius),floori(radius)+1):
			var dx := roundi(sqrt(radius*radius-y*y)*0.97)
			px(-dx+roundi(0.82*sin(0.37*y+0.66*layer+clock)),y,2*dx+1,1,"38999c30" if layer<5 else "28758e39")
	for k in 4:
		var base := spin+k*PI/2+0.11*sin(k*7+clock*0.7)
		for j in 86:
			var f := j/86.0
			var a := sign_dir*(base+f*3.72+0.08*sin(f*10+clock+k))
			var r := 26-23*f+1.1*sin(f*7+3*k+clock)-pull*3*sin(PI*f)
			var w := roundi(2*sin(f*PI))
			blob(polar(a,r),w,["84c5c3","70b6b9","5ba5b0","4b95a8"][int(f*4)])
			var p: Vector2 = polar(a,r+w)
			if j<58:
				px(p.x,p.y,1,1,"a9ded6")
			if j<70 and sin(j*0.24-clock*1.45+k)>0.25:
				px(p.x,p.y,2 if j<33 else 1,1,CREAM if j<39 else "c2e9df")
		var foam: Vector2 = polar(sign_dir*(base+0.43),26-9*pull+1.5*sin(k+clock*1.3))
		px(foam.x-1,foam.y-1,2,2,CREAM)
	blob(Vector2.ZERO,5,"458a9d")
	blob(Vector2.ZERO,3,"336f84")
	for j in 36:
		var p: Vector2 = polar(sign_dir*(spin+j*0.145),4.6-j*0.1)
		px(p.x,p.y,1,1,"87caca" if j<18 else "c8efe2")
	px(-30,0,60,1,"366d7d38")
	px(0,-30,1,60,"366d7d38")
	reset_xf()
	if not active and board.animation.is_empty() and board.push == null:
		_current_arrows()


# Mirror the upper arc for reverse currents. The lower arc is its half-turn.
# Draw below the paper so the straight launch preview stays readable.
func _current_arrows() -> void:
	var u := maxf(1,roundf(board.tile()/28.0))
	var radius := roundf(board.tile()*0.76)
	var fill := Color("e5fffa" if cue.is_empty() else "ffe59c")
	for side: int in [-1,1]:
		if not cue.is_empty() and cue.shift.y*side < 0:
			continue
		var center := (c+Vector2.UP*radius*side).round()
		for border in [1,0]:
			var ink := Color("235469") if border else fill
			for span: Vector3i in CURRENT_ARROW:
				var x := span.x if sign_dir*side>0 else -span.x-span.z
				var y := span.y if side>0 else -span.y-1
				var box := Rect2(center+Vector2(x,y)*u,Vector2(span.z,1)*u)
				board.draw_rect(box.grow(border),ink)


# Horizontal runs in the top clockwise arrow, in local pixel units.
const CURRENT_ARROW := [
	Vector3i(4,-5,1), Vector3i(4,-4,2), Vector3i(4,-3,3),
	Vector3i(-3,-2,11), Vector3i(-5,-1,14), Vector3i(-7,0,6),
	Vector3i(2,0,8), Vector3i(-8,1,4), Vector3i(3,1,6),
	Vector3i(-9,2,3), Vector3i(3,2,5), Vector3i(-10,3,2),
	Vector3i(3,3,3), Vector3i(3,4,1)
]


func vortex():
	origin_at(c)
	# Rippled shoals fade into alternate board squares.
	for layer in 10:
		var r=43-layer*3
		for y in range(-r,r+1):
			var dx=roundi(sqrt(r*r-y*y)*0.97)
			var shift=roundi(1.5*sin(y*0.24+layer*0.6+clock*1.5))
			px(-dx+shift,y,2*dx+1,1,"499fa22b" if layer<6 else "327e932a")
	var draw_in := smoothstep(0.0,0.26,t) * (1.0-smoothstep(0.26,0.60,t))
	for k in 4:
		var base=sign_dir*spin+k*PI/2
		for j in 92:
			var u=j/92.0
			var a=base+sign_dir*(u*3.65+0.08*sin(u*10+clock+k))
			var r=41-36*u+sin(7*u+k*3+clock)*1.8 - draw_in*6*sin(PI*u)
			var p=polar(a,r)
			var w=roundi(sin(PI*u)*3+1)
			blob(p,w,["82caca","77bbbb","61adba","569fae"][int(u*4)])
			var q=polar(a,r+0.9*w)
			px(q.x,q.y,2,2,"a2dfd5")
			if sin(j*0.22-clock*2+k)>0.34 and u<0.86:
				px(q.x,q.y,2,1,CREAM)
			if j%19==7: blob(polar(a,r+w+3),1,"f4ffffbf")
	if active and t < 0.33:
		var gather := smoothstep(0.0,0.30,t)
		for i in 8:
			var p: Vector2 = polar(i*TAU/8 + sign_dir*gather*0.85, (37-i%3*3)*(1.0-gather)+5)
			px(p.x,p.y,2,1,Color("fffbea",sin(PI*gather)))
	blob(Vector2.ZERO,6,"41889a")
	blob(Vector2.ZERO,4,"357186")
	arclet(Vector2.ZERO,5,spin,3.1,"8ed1ce",2)
	arclet(Vector2.ZERO,2,spin+PI,3,"ccf6e8")
	for i in [-14,13]:
		px(i,-40,1,81,"346b8055")
		px(-40,i,81,1,"346b8055")
	reset_xf()


func cloud(p,s):
	# A low stepped plinth stays put as the cloud compresses.
	px(-9,4,18,3,"665781")
	px(-7,7,14,1,"665781")
	px(-8,4,16,2,"dfa05c")
	px(-7,4,14,1,"ffeaab")
	for i in 3:
		var col=[LILAC,"d5cfea",CREAM][i]
		var y=p.y+(1-i)*s
		for a in [[-6,0,4],[0,-3,6],[6,0,4]]:
			blob(Vector2(p.x+a[0]*s,y+a[1]*s),maxi(1,roundi(a[2]*s-i*0.5)),col)
		px(p.x-6*s,y,round(13*s),maxi(1,roundi((4-i)*s)),col)


func windmark(p,quiet := false):
	for j in 2:
		var q=p+Vector2(j*2-1,j*3-2)
		px(q.x-4,q.y+1,6,2,"935834")
		px(q.x-4,q.y,6,1,"bca2ab" if quiet else "f3ad49")
		px(q.x+2,q.y-2,2,3,"936f87" if quiet else "ce8e4d")
		px(q.x+1,q.y-2,2,1,"ffdb8e")


func wing(a,pts,color):
	var poly=PackedVector2Array()
	for v in pts: poly.append(Vector2(v[0]*sign_dir,v[1]).rotated(a).round())
	board.draw_colored_polygon(poly,Color(color))


func windmill(rise, orientation):
	for i in 4:
		arclet(Vector2.ZERO,38,i*PI/2+0.17+clock*0.15,0.62,"fffdf0",2)
		arclet(Vector2.ZERO,41,i*PI/2+0.22+clock*0.15,0.33,"c8c2e2",1)
	var points=[[-3,1],[-22,-19],[0,-34],[14,-17],[2,3]]
	for pass_id in 2:
		origin_at(c+Vector2.DOWN*(6 if pass_id==0 else -rise))
		for i in 4:
			var a=i*PI/2+orientation
			if pass_id==0:
				wing(a,points,"72639848")
				continue
			wing(a,points,"736992")
			wing(a,[[-2,0],[-20,-19],[0,-32],[12,-17],[1,1]],["c8bde4","aed7e4"][i%2])
			wing(a,[[-1,-1],[-20,-19],[0,-32]],["fffaf1","eaf8fc"][i%2])
			wing(a,[[0,-32],[12,-17],[0,-13]],["e5dff7","c9e9f5"][i%2])
			wing(a,[[-20,-19],[-2,-16],[0,-2]],["dfd6f0","b3cfe3"][i%2])
			wing(a,[[0,-2],[0,-15],[12,-17]],["9387be","779abb"][i%2])
	blob(Vector2.ZERO,5,"7e5c51")
	blob(Vector2.ZERO,4,"d79959")
	blob(Vector2.UP,3,"ffde91")
	px(-2,-3,2,2,"ffffed")
