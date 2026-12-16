extends RefCounted
## The same two-pixel drawing grid is used for HUD plaques and board rims.
var bg: CanvasItem
var k: int
var ink: String
var shade: String
var fill: String
var light: String


func setup(canvas: CanvasItem, art: Resource) -> void:
	bg = canvas
	k = art.PIXEL_SCENES.find(art.id)
	ink = ["514938", "624938", "625979"][k]
	shade = ["a3a183", "c38f60", "b6abc9"][k]
	fill = ["e1dfbd", "efd2a2", "f6f2ed"][k]
	light = ["fff3d1", "fff0cd", "fffdfa"][k]


func pixel_rect(x, y, w, h, c):
	if w>0 and h>0:
		bg.draw_rect(Rect2(round(x), round(y), round(w), round(h)), Color(c))


func block(x, y, w, h, c, d = 2):
	pixel_rect(x+d, y, w-2*d, h, c)
	pixel_rect(x, y+d, w, h-2*d, c)
	if d >= 3:
		pixel_rect(x+1, y+1, w-2, h-2, c)


func puff(x, y, s, c):
	for j in range(-s, s+1):
		var a = roundi(sqrt(s*s-j*j))
		pixel_rect(x-a, y+j, 2*a+1, 1, c)


func sprig(x, y):
	pixel_rect(x, y, 2, 4, "54684b")
	pixel_rect(x-3, y-1, 3, 2, "678353")
	pixel_rect(x-2, y+1, 3, 1, "678353")
	pixel_rect(x+2, y-3, 3, 3, "638651")
	pixel_rect(x+1, y-1, 2, 2, "638651")
	pixel_rect(x+2, y-3, 2, 1, "c7d68b")
	pixel_rect(x-3, y-1, 2, 1, "adca75")


func flower(x, y):
	pixel_rect(x, y, 1, 4, "819765")
	pixel_rect(x-2, y-1, 5, 2, "fff5ce")
	pixel_rect(x-1, y-2, 3, 4, "fff5ce")
	pixel_rect(x, y-1, 1, 2, "e2a65a")


# Roles follow the order in PixelLayout.bind_plaques.
enum { BANNER, COUNTER, PAUSE, UNDO, RESTART, HINT, BOOK }


func plaque(x, y, w, h, role, suggest_undo := false):
	if k == 2 and role == BANNER:
		x += 4
		w -= 8
	var paper = fill if role != HINT else "f8e9b7"
	if k == 1 and role in [UNDO, RESTART]:
		paper = "b6d7d6"
	if suggest_undo and role == UNDO:
		paper = "ffe6a1"
	var d = 2 if k != 2 else 5
	if k == 1 and role == COUNTER:
		d = 7
	block(x, y+2, w, h, "49465435", d)
	block(x, y, w, h, ink, d)
	block(x+1, y+1, w-2, h-2, shade, d)
	block(x+1, y+1, w-2, h-4, paper, d)
	pixel_rect(x+d+1, y+1, w-2*d-2, 1, light)
	if k == 0:
		for px in [x+4, x+w-9]:
			pixel_rect(px, y+h-6, 3, 1, shade)
			pixel_rect(px+2, y+h-7, 2, 1, shade)
		if role in [BANNER, PAUSE, UNDO, HINT]:
			var px = x+6 if role != UNDO else x+w-17
			pixel_rect(px, y, 11, 2, "668151")
			pixel_rect(px+1, y, 7, 1, "a3bc67")
			pixel_rect(px+6, y+1, 2, 3, "779a52")
			if role == BANNER:
				sprig(px+4, y-2)
	elif k == 1:
		for px in [x+2, x+w-4]:
			for py in [y+4, y+h-7]:
				pixel_rect(px, py, 2, 2, ink)
				pixel_rect(px, py, 1, 1, light)
		if role == BANNER:
			for px in [x+7, x+w-10]:
				pixel_rect(px, 0, 3, y+4, ink)
				pixel_rect(px+1, 0, 1, y+3, "edc988")
				pixel_rect(px-1, y+1, 5, 2, "b98758")
		if role in [UNDO, RESTART, HINT]:
			pixel_rect(x+6, y+h-6, w-12, 1, "ca976c")
			pixel_rect(x+13, y+h-6, 6, 1, paper)
	else:
		if role != BANNER:
			for depth in [0, 1]:
				for j in [0, 1, 2]:
					var px = x+roundi(w/2)+7*(j-1)
					puff(px, y+1, 4+(j%2)*2-depth, ink if depth == 0 else paper)
			pixel_rect(x+4, y+1, w-8, 7, paper)
		if role == BANNER:
			for s in [1, -1]:
				var left = x if s == 1 else x+w-1
				for j in 3:
					for t in range(10-j*2):
						var px = left+s*(t-7+j*2)
						var py = y+5+j*4+int(t/3)
						pixel_rect(px, py, 1, 5, ink)
						if t>0:
							pixel_rect(px, py+1, 1, 3, "fff7e4")
							pixel_rect(px, py+3, 1, 1, "d3cce5")


func draw(canvas: Control, face: Rect2, art: Resource) -> void:
	setup(canvas, art)
	# Fit both outside edges exactly even when the board has an odd width.
	var w := maxi(1, roundi(face.size.x / 2))
	var h := maxi(1, roundi(face.size.y / 2))
	canvas.draw_set_transform(face.position, 0, face.size / Vector2(w, h))
	var base := h + 4
	if k == 0:
		var count := maxi(1, roundi(w / 18.0))
		for i in count:
			var x := roundi(float(i * (w+8)) / count) - 4
			var span := roundi(float((i+1) * (w+8)) / count) - x - 4
			block(x, base-1, span, 10, ink, 1)
			block(x+1, base, span-2, 8, "a19b78", 1)
			pixel_rect(x+2, base, span-5, 3, "c5bd95")
			if i%3 == 0:
				pixel_rect(x+6, base+6, 4, 1, "82795d")
		pixel_rect(-3, base-1, w+6, 3, "66844f")
		for i in range(0, w-6, 9):
			pixel_rect(i, base-1, 7, 2+i%4, "90af61")
		if w >= 56:
			for x in [0, 14, w-23, w-6]:
				sprig(x, -6)
			flower(6, -7)
	elif k == 1:
		pixel_rect(-3, base+5, w+6, 3, "719eaa")
		for x in range(-4, w+4, 20):
			var span := mini(20, w+4-x)
			block(x, base-2, span, 8, ink, 1)
			pixel_rect(x+1, base-1, span-2, 5, "c38a56")
			pixel_rect(x+1, base-1, span-2, 2, "efbc7e")
		for x in [7, w-15]:
			for j in 3:
				pixel_rect(x+j*3, base-2, 2, 8, "ffe0a5")
	else:
		var depth := mini(24, roundi(w*0.16))
		for i in depth:
			var radius := maxf(1, w * (0.48 - 0.4*i/depth) - absf(i%5-2))
			var mid := w*0.5
			pixel_rect(mid-radius, base-1+i, radius*2, 1, "978cb7")
			pixel_rect(mid-radius, base-1+i, radius, 1, "b4add0")
			pixel_rect(mid-radius, base-1+i, radius*0.55, 1, "cfc2de")
		for fraction in [0.03, 0.12, 0.22, 0.78, 0.88, 0.97]:
			var x := roundi(w*fraction)
			puff(x, base+5, mini(9, depth), "d3c6df")
			puff(x, base+2, mini(9, depth), "fcf4f0")
	for x in [-4, w]:
		pixel_rect(x, 0, 4, h, ink)
		pixel_rect(x+1, 0, 2, h, ["a9aa87", "d09c65", "c8badb"][k])
		for y in range(7, h, 23):
			pixel_rect(x+1, y, 2, 1, shade)
	for y in [-4, h]:
		pixel_rect(-4, y, w+8, 4, ink)
		pixel_rect(-3, y+1, w+6, 2, ["90a95d", "d09c65", "d6cbe4"][k])
		for x in range(8, w-6, 25):
			pixel_rect(x, y+1, 1, 2, ink if k == 1 else shade)
			pixel_rect(x+2, y+1, 5, 1, light)
		for x in [-2, w+1]:
			if k == 0:
				block(x-3, y-2, 7, 7, ink, 1)
				block(x-2, y-1, 5, 5, fill, 1)
				pixel_rect(x, y, 2, 2, shade)
				sprig(x-1, y-2)
			elif k == 1:
				block(x-3, y-3, 7, 10, ink, 1)
				pixel_rect(x-2, y-2, 5, 8, "bf8d60")
				for j in range(5):
					pixel_rect(x-2+j, y-1+j, 1, 2, "ffe0a1")
					pixel_rect(x+2-j, y-1+j, 1, 2, "ffe0a1")
			else:
				for j in 8:
					var px = x-2 if x<0 else x-5+j
					var py = y-1+j if y<0 else y+4-j
					pixel_rect(px, py, 8-j, 1, ink)
					if j>0:
						pixel_rect(px+1, py, 6-j, 1, "fff3cf")
	canvas.draw_set_transform(Vector2.ZERO)
	bg = null
