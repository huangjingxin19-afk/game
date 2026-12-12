extends RefCounted
## Single water drop or feather. The highlight is driven by the caller.
const WHITE := Color("fffdf0")
var overlay: CanvasItem
var opacity := 1.0


func rect(x, y, w, h, c, a = 1.0):
	overlay.draw_rect(Rect2(roundf(x), roundf(y), w, h), Color(c, opacity*a))


func sparkle(x, y, c):
	rect(x-3, y, 8, 2, c)
	rect(x, y-3, 2, 8, c)


func draw(canvas: CanvasItem, sea: bool, time: float, light: float, fade: float,
		gap: int, left: float, right: float) -> void:
	opacity = fade
	var tint := Color("71c7c6") if sea else Color("b89fe4")
	var dark := Color("307989") if sea else Color("7365a2")
	overlay = canvas

	var x = 0.0
	var y = -gap*54.0
	var pulse = 0.5+0.5*cos(time*6.2)
	var amplitude = 1+light*2
	# A small part of the scenery crosses the rail, without occupying any cell.
	if sea:
		for i in range(-13, 14):
			var top = y-9-amplitude*(1.1+sin(i*0.57+time*4))
			var h = 6+2*cos(i*0.44+time*3)
			rect(x+2*i, top, 2, h+2, dark)
			rect(x+2*i, top-1, 2, h, tint)
			rect(x+2*i, top-1, 2, 2, WHITE)
		for j in 3:
			var u = fposmod(time*0.61+j*0.33, 1)
			var xx = x+[-18, 1, 14][j]+sin(u*6)*3
			var yy = y-12-u*(13+light*7)
			rect(xx, yy, 4, 4, WHITE, sin(u*PI))
			rect(xx+1, yy+1, 2, 2, tint, sin(u*PI))
	else:
		for j in range(2):
			for i in 23:
				var xx = x-26+2*i+j*6
				var yy = y-9-j*7+roundf(amplitude*sin(i*0.27-time*4))
				rect(xx, yy, 2, 4, dark)
				rect(xx, yy, 2, 2, WHITE)
			for i in 20:
				var a = i*0.25
				var xx = x+18+j*6+sin(a)*5
				var yy = y-9-j*7+roundf(amplitude*sin(22*0.27-time*4))-(1-cos(a))*4
				rect(xx, yy, 2, 4, dark)
				rect(xx, yy, 2, 2, WHITE)
		if pulse>0.5:
			sparkle(x-16, y-24, WHITE)
	# One flowing glint visually connects the environment to the receiving edge.
	var dist = -y
	var phase = fposmod(time*1.13, 1.0)
	var yy = y+9+(dist-17)*phase
	var a = sin(PI*phase)*(0.7+0.3*light) if gap > 0 else 0.0
	if sea:
		var xx = x-4
		var drop = ["  #  "," #o# "," #o# ","#woo#","#woo#","#ooo#"," ### "]
		for row in drop.size():
			for col in 5:
				var v = drop[row][col]
				if v != " ":
					rect(xx+col*2, yy+row*2-7, 2, 2, {"#":dark,"w":WHITE,"o":tint}[v], a)
	else:
		var xx = x-7+sin(phase*TAU)*6
		var feather = ["     ###","   ##ow#","  #ooww#"," #ooww# "," #oww#  "," #w##   "," #      ","#       "]
		for row in feather.size():
			for col in 8:
				var v = feather[row][col]
				if v != " ":
					rect(xx+col*2, yy+row*2-7, 2, 2, {"#":dark,"w":WHITE,"o":tint}[v], a)
	if light<0.01:
		overlay = null
		return
	var start := lerpf(-15, left, light)
	var end := lerpf(15, right, light)
	var w = (end-start)/2
	x = start+w
	var top = 0.0
	rect(x-w, top-3, 2*w, 7, dark, light*0.95)
	rect(x-w, top-1, 2*w, 4, tint, light)
	rect(x-w, top, 2*w, 2, WHITE, light)
	for side in [-1, 1]:
		var xx = x+w*side
		rect(xx-2, top-3, 4, 9+light*6, dark, light)
		rect(xx-1, top-1, 2, 6+light*6, WHITE, light)
		if light>0.78:
			var sx = xx-side*9
			if sea:
				rect(sx, top-9-pulse*3, 4, 4, dark, 0.75)
				rect(sx, top-9-pulse*3, 2, 2, WHITE)
			else:
				sparkle(sx, top-8-2*pulse, tint)

	overlay = null
