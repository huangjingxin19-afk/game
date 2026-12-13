extends "res://presentation/blower/flow_base.gd"
## Staggered curls originate in the sky, then reach the same leading edge.
const FOAM := Color("fffdf2")
const IRIS := Color("7c75bc")


func contact() -> float:
	return [0.0, 1.0, 0.84, 0.7][power] + 0.1 * (gap - 1)


func duration() -> float:
	return contact() + 1.03


func sample_time(t: float) -> void:
	clock = maxf(0, t)
	elapsed = minf(t, duration())
	var a = elapsed-contact()
	var flight = 0.34+power*0.06
	moving = clampf((a-0.12)/flight, 0, 1)
	lift = smoothstep(0, 0.12, a)*(1-smoothstep(flight+0.12, flight+0.34, a))
	set_travel(smoothstep(0, 1, moving)*power)


func surface(p: Vector2) -> Vector2:
	var u := maxf(0, p.y / UNIT)
	var x := p.x / UNIT
	var lip := exp(-3.8*u) * (1.0 + 0.14*cos(3*x + elapsed*9))
	var wave := sin(PI*moving) * sin(4.2*u - moving*7.0 - 0.45*x)
	var height := (5 + 2*power)*lip + 2.5*wave + 3*sin(PI*moving)
	var ripple := sin(x*3.5+moving*8)*power*1.15
	var curl := (7*lip + wave - 0.28*height)*(0.5+power*0.24)
	return p + Vector2.DOWN * lift * (curl + exp(-3.4*u)*(power*2+ripple))


func draw_back(canvas: CanvasItem) -> void:
	var start := -gap*UNIT - margin
	var fade := smoothstep(0, 0.17, elapsed)*(1-smoothstep(duration()-0.38, duration()-0.05, elapsed))
	if fade <= 0:
		return
	var u := clampf(elapsed/contact(), 0, 1)
	var head := lerpf(start, travel*UNIT+lift*6, u*u*(2-u))
	gust(canvas, start, head, fade)


func dot(canvas, x, y, w, h, c):
	canvas.draw_rect(Rect2(roundf(x), roundf(y), w, h), c)


func flow_point(y, start, side):
	var u = smoothstep(0, 130, y-start)
	var swing = sin((y-start)*0.051-clock*6+side*1.2)
	return Vector2(-minf(72, -start*0.55)*(1-u)+side*(16+u*35)+swing*(6+power*3), y)


func gust(canvas, start, head, s):
	var span = 67+power*34
	var lanes = [[0.0], [-0.55, 0.53], [0.0, -0.92, 0.9]][power-1]
	for n in lanes.size():
		var side = lanes[n]
		var end = head-[0, 17, 9][n]+sin(clock*6+n)*3
		if end<start+5:
			continue
		var tail = maxf(start, end-span+11*n)
		var points = []
		for j in range(int(tail), int(end), 2):
			var p = flow_point(j, start, side)
			points.append(p)
		if points.size()<3:
			continue
		var tip = points[-1]
		var sign_x = -1 if side<0 else 1
		var rad = minf((end-start)/5.5, 7+power*2+n)
		var curl = n == 0 or (power == 3 and n == 2)
		for j in (29 if curl else 0):
			var angle = j*0.18
			var radius = rad*(1-j*0.021)
			points.append(tip+Vector2(sign_x*(rad-cos(angle)*radius), sin(angle)*radius))
		for layer in 3:
			for j in points.size():
				var p = points[j]
				var size = smoothstep(0, 24, j)*(1-smoothstep(points.size()-21, points.size(), j))
				var thick = [8+power*2, 2+power, 1+power][layer]*size
				if n>0:
					thick *= 0.8
				var dist = points.size()-j
				if dist>31 and fposmod(dist+clock*48+n*12, 40)<7:
					continue
				if thick<0.8:
					continue
				var c = [Color("b4b7ed", s*0.075), Color(IRIS, s*0.68), Color(FOAM, s)][layer]
				var d = roundi(thick)
				dot(canvas, p.x-d*0.5, p.y-d*0.5, d, d, c)
	for j in range(power*3):
		var q = fposmod(clock*1.25+j*0.382, 1)
		var yy = head-(1-q)*span
		if yy<start:
			continue
		var side = sin(j*8.4)*0.46*power
		var p = flow_point(yy, start, side)
		var c = Color(FOAM, s*sin(PI*q))
		if j%3 == 1:
			var rot = clock*7+j
			var v = Vector2(cos(rot), sin(rot))
			var scale_y = 0.4+0.6*absf(cos(clock*9+j))
			var alpha = s*sin(PI*q)
			for m in range(-7, 8):
				var h = roundi(scale_y*(1-absf(m/8.0))*4)
				var pos = p+v*m+v.orthogonal()*cos(m*0.29)*2
				for l in range(-h, h+1):
					var a = pos+v.orthogonal()*l
					dot(canvas, a.x, a.y, 2, 2, Color("ae9cda" if l <= 0 else "fffdf2", alpha))
		elif j%3 == 0:
			dot(canvas, p.x-3, p.y, 8, 2, c)
			dot(canvas, p.x, p.y-3, 2, 8, c)
		else:
			for m in 5:
				var a = flow_point(yy-m*2, start, side)
				dot(canvas, a.x, a.y, 2, 2, c)
