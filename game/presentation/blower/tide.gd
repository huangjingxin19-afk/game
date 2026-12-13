extends "res://presentation/blower/flow_base.gd"
## One breaker. Increase its speed, spread and foam with grade.
const WHITE := Color("fffef2")
const ICE := Color("c1e5dc")
const BLUE := Color("549aa7")
const AQUA := Color("85c8c3")
const SX := 156
var water: Image
var surface_tex: ImageTexture
var surge := 0.0
var impact := 0.0
var release := 0.0
var radius := 0.0
var local_time := 0.0
var entry_y := 0.0
var crest := 0.0
const REST_Y := 0.0


func contact() -> float:
	return [0.0, 0.9, 0.73, 0.59][power] + 0.1 * (gap - 1)


func duration() -> float:
	return contact() + 1.44


func sample_time(t: float) -> void:
	elapsed = minf(t, duration())
	clock = maxf(0, elapsed)
	local_time = elapsed-contact()
	var flight = 0.47+0.068*power
	var m = clampf((local_time-0.035)/flight, 0, 1)
	# Short acceleration, long glide. Only the paper covers the exact integer distance.
	moving = 1.0-pow(1.0-m, 2.6)*(1.0+2.6*m)
	lift = smoothstep(0.0, 0.12, local_time)*(1.0-smoothstep(flight*0.39, flight+0.09, local_time))
	set_travel(moving*power)
	surge = smoothstep(-0.035, 0.21, t)*(1.0-smoothstep(0.54, 1.38, local_time))
	impact = smoothstep(-0.01, 0.14, local_time)*(1.0-smoothstep(0.22, 0.68, local_time))
	release = smoothstep(0.25, 1.31, local_time)


func surface(p: Vector2) -> Vector2:
	if lift == 0.0:
		return p
	var u = maxf(0, p.y / UNIT)
	var x = p.x / UNIT
	var bow = exp(-1.6*x*x)
	var outward = sin(absf(x)*4.4-local_time*12+0.17*x)
	var lip = exp(-3.4*u)
	var rise = lift*(1.7+power*1.25)*(1.0+bow*1.4+0.26*outward)
	var d = lip*rise+sin(u*PI)*lift*1.2
	return (p+Vector2(x*lip*lift*0.7, d)).round()


func draw_back(canvas: CanvasItem) -> void:
	entry_y = -gap * UNIT - margin
	if surge <= 0.0:
		return
	var u = clampf(clock/contact(), 0, 1)
	# A single curved breaker, initially fed by the sea behind the frame.
	var h = REST_Y-entry_y
	var contact_y = surface(Vector2(0.0, REST_Y)).y+roundf(travel*UNIT)
	crest = entry_y+3+(h-3)*(0.24*u+0.76*u*u)
	if local_time >= 0:
		crest = contact_y+impact*(4+power)-release*(12+power*3)
	radius = (22+power*17)+(10+power*8)*smoothstep(0.05, 1.0, u)+impact*(11+power*4)+release*11
	var rows := ceili((power * UNIT - entry_y + 72) / 2)
	if water == null or water.get_height() != rows:
		water = Image.create(SX, rows, false, Image.FORMAT_RGBA8)
		surface_tex = ImageTexture.create_from_image(water)
	water.fill(Color.TRANSPARENT)
	var depth = crest-entry_y
	var pressure = smoothstep(0, 36, depth)
	var back = lerpf(0.0, depth*0.52, release)
	var breakup = smoothstep(0.22, 0.98, local_time)
	var spread = smoothstep(0.015, 0.68, local_time)
	var flow = clock*36+travel*13
	for col in SX:
		var dx = 2.0*col-SX
		var t = dx/radius
		if absf(t)>1.15:
			continue
		var x = dx+5*sin(flow*0.04)+7.0*sin(clock*4.0+dx*0.024)
		var lobe = sin(x*0.071+0.8)*3+sin(x*0.146-clock*3)*1.7
		var fan = pow(absf(t), 2.25)
		var roll = (7+power*4)*fan*smoothstep(0, 41, depth)
		var arc = depth-roll+pressure*lobe+sin(x*0.047+clock*3.3)*2.5
		# Foam wraps around the two corners as the center loses momentum.
		var edge = absf(dx)
		var wings = smoothstep(48, 88, edge)
		if local_time >= 0:
			arc += wings*(impact*(16+power*6)+spread*16)
			arc += breakup*(13*sin(dx*0.073+clock*2)+6*sin(dx*0.19))
			if edge <= 80:
				arc = lerpf(arc, maxf(arc, depth-roll*(1-0.8*impact)-2), impact)
		var thickness = (9+power*3+sin(dx*0.093-clock*4)*2)*pressure*(1-0.7*breakup)
		var swash = back+sin(dx*0.10+2.1)*release*11
		var hi = mini(rows-1, floori(arc/2))
		var lo = maxi(0, floori((swash-10)/2))
		var offset = sin(dx*0.044+clock*2.8)*3+sin(dx*0.135-clock*1.5)*2
		var split = 1.0-smoothstep(0.0, 0.80, absf(t))
		var shore = sin(x*0.087-clock*3)+0.32*cos(x*0.16+clock*1.7)
		for row in range(lo, hi+1):
			var y = 2.0*row
			var d = 2.0*(hi-row)
			var eddy = sin(y*0.1+clock*3.2+dx*0.05)
			var width = radius*(0.92-0.22*smoothstep(0, 86, d))+5*eddy+shore*4
			var side = width-absf(dx+offset)
			if side<0:
				continue
			var tail = smoothstep(swash-10, swash+14, y)
			var swell = sin(dx*0.1+clock*2+0.05*y)+0.52*sin(dx*0.21-0.13*y+clock*5.0)
			var washout = smoothstep(0.16, 0.58, 1.06-breakup*1.75-split*spread*0.47+0.25*swell+0.10*shore)
			var mask = surge*tail*washout
			if mask<0.05:
				continue
			# Flat colors, in discrete 2px steps like the scenery. Keep grid visible.
			var c = AQUA
			var a = 0.17
			if d>thickness*3.7:
				a = 0.09
			elif d<thickness*2.15+eddy*3:
				a = 0.37
			if d<thickness+2*eddy:
				c = BLUE
				a = 0.79
			if d<thickness*0.57+swell*2:
				c = AQUA
				a = 0.98
			if d<4+2.5*swell+power or (side<3 and d<21):
				c = ICE
				a = 1.0
			if d<2.0 or (d<4.1 and swell>0.67):
				c = WHITE
				a = 1.0
			if side<4 and d>22:
				a *= 0.6
			water.set_pixel(col, row, Color(c, a*mask))
	surface_tex.update(water)
	canvas.draw_texture_rect(surface_tex, Rect2(-SX, entry_y, SX*2, rows*2), false)
	# Short, horizontal glints echo the water behind the raft.
	for i in range(3+power*3):
		var q = fposmod(clock*0.84+i*0.618, 1.0)
		var dx = sin(i*14.42)*radius*0.63
		var y = lerpf(back, depth, q)
		if depth-y<17 or y<6:
			continue
		var a = surge*sin(PI*q)*(1-breakup)
		var w = 4+2*(i%4)
		canvas.draw_rect(Rect2(roundf(dx/2)*2, entry_y+roundf(y/2)*2, w, 2), Color(WHITE, a*0.76))
	spray(canvas, -gap*UNIT-6, clock-contact()*sqrt(margin / (-entry_y)), 0.62)
	for side in [-1, 1]:
		for i in range(1+power):
			var p = (local_time-0.105-i*0.072)/0.53
			if p <= 0 or p >= 1:
				continue
			var y = crest+(19+3*power)*sin(PI*p)-i*4+7*cos(i*8+side)
			var x = side*(60+power*6+sin(i*1.3)*10+34*p)
			var a = sin(p*PI)
			var w = 4 if i%2 else 8
			var xx = roundf(x/2)*2
			var yy = roundf(y/2)*2
			canvas.draw_rect(Rect2(xx, yy, w, 4), Color(AQUA, a))
			canvas.draw_rect(Rect2(xx, yy, w-2, 2), Color(WHITE, a))


func spray(canvas: CanvasItem, y: float, t: float, scale_factor: float) -> void:
	for i in range(2+2*power):
		var spread = sin(i*21.3+0.6)
		var life = 0.22+0.03*(i%5)
		var p = (t-absf(spread)*0.096-(i%3)*0.021)/life
		if p <= 0 or p >= 1:
			continue
		var dx = spread*(radius*0.66+p*(10+power*4)*scale_factor)
		var dy = -4*p*(1-p)*(8+power*(3+i%4))*scale_factor+5*p
		var a = surge*(1-smoothstep(0.53, 1, p))
		var size = 2 if i%3 else 4
		var pos = (Vector2(dx, y+dy)*0.5).round()*2
		canvas.draw_rect(Rect2(pos, Vector2(size, size)), Color(ICE, a))
		canvas.draw_rect(Rect2(pos, Vector2(2, 2)), Color(WHITE, a))


func draw_front(canvas: CanvasItem) -> void:
	# Contact foam sits in front of the paper and spreads out from its center.
	if local_time<0 or local_time>0.72:
		return
	var offset = roundf(UNIT*travel)
	spray(canvas, REST_Y+offset, local_time, 1.0)
	for i in range(int(left/2), int(right/2)+1):
		var dx = i*2.0
		var p = local_time-absf(dx)/(210.0 + power*30)
		if p<0:
			continue
		var alpha = (1-smoothstep(0.09, 0.37, p))*impact
		if alpha <= 0:
			continue
		var lip = surface(Vector2(dx, REST_Y)).y+offset
		var width = 2+roundi((1.0+power)*(1+sin(i*0.34-8*p))*0.5)
		canvas.draw_rect(Rect2(dx, lip-4, 2, width+3), Color(ICE, alpha*0.91))
		canvas.draw_rect(Rect2(dx, lip-1, 2, 2), Color(WHITE, alpha))
