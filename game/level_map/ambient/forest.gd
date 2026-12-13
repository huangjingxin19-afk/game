extends RefCounted

# Small stepped silhouettes sit in the clearings beside the trail.
static func hills(c) -> void:
	for p: Vector2 in [Vector2(9,176),Vector2(207,355),Vector2(26,493)]:
		if not c.in_view(p.y,28):
			continue
		for i in range(-34,35,2):
			var h := maxi(0,22 - 2*floori(absf(i)*0.34))
			if h > 0:
				c.bar(p.x+i,p.y-h,2,h,"a5bf8c")
			var ridge := maxi(0,15 - 2*floori(absf(i-10)*0.28))
			if ridge > 0:
				c.bar(p.x+i,p.y-ridge,2,ridge,"9bb680")

static func paint(c, t: float) -> void:
	for p: Vector2 in [Vector2(8,10),Vector2(177,41),Vector2(38,-90),Vector2(156,-49),
			Vector2(14,310),Vector2(197,340),Vector2(9,390),Vector2(182,310)]:
		var a := fposmod(t + p.x, 10.0)
		if a < 4 and c.in_view(p.y, 60):
			var x := p.x + (1 if p.x < 110 else -1) * (a*3 + 6*sin(a*2))
			c.bar(x, p.y+14*a, 4, 2, "999346")
			c.bar(x+1, p.y+14*a-1, 3, 2, "d9b961")
	for x in [3, 37, 55, 87, 96, 156, 184, 198]:
		var phase := (int(t * 3) + int(x)) % 3
		var y := 250 + roundi(5*sin(x/22.0)+2*sin(x/10.0))
		c.bar(x+phase*2, y, [5,9,3][phase], 1, "daf0d9")
		c.bar(x+phase+6, y+2, 3, 1, "b8dcd2")
