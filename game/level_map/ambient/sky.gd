extends RefCounted

static func paint(c, phase: float) -> void:
	c.prop(10, 74 + 9*sin(phase), -1675)
	c.prop(4, 135 + 5*sin(phase+1), -1619)
	for x in [3,35,71,100,142,177,213]:
		c.prop(4, x+6*sin(phase+x/34.0), -891+5*sin(x/22.0)+2*sin(phase+x/18.0))
	for p: Vector2 in [Vector2(17,-963),Vector2(205,-1093),Vector2(8,-1244),
			Vector2(203,-1417),Vector2(22,-1566),Vector2(194,-1642)]:
		var a := phase + p.y / 60
		c.prop(10, p.x+13*sin(a), p.y+2*sin(a*2))
	c.prop(7, 176, -1168+4*sin(phase+1))
	c.prop(8, 26, -1314+3*sin(phase*2))
	c.prop(9, 35, -1489+4*sin(phase+3))
	for i in range(20, 30):
		var p: Vector2 = c.points[i]
		var a := phase + i*1.8
		if i in [20,22,25,27]:
			c.prop(4, p.x+4*sin(a), p.y+14+2*sin(a*2))
		else:
			c.prop(6 if i == 29 else 5, p.x, p.y+12+2*sin(a))
	for p: Vector2 in [Vector2(19,-1050),Vector2(177,-1116),Vector2(25,-1207),Vector2(162,-1355),
			Vector2(65,-1264),Vector2(90,-1456),Vector2(176,-1567),Vector2(53,-1637),Vector2(160,-945)]:
		c.prop(11, p.x+16*sin(phase+p.y), p.y)
	for p: Vector2 in [Vector2(46,-995),Vector2(198,-1034),Vector2(60,-1091),Vector2(137,-1151),
			Vector2(101,-1258),Vector2(190,-1301),Vector2(118,-1399),Vector2(32,-1380),
			Vector2(154,-1448),Vector2(87,-1523),Vector2(162,-1613),Vector2(65,-1599)]:
		c.bar(p.x, p.y, 1, 1, "fffaf2")
		if sin(phase*2+p.x) > 0:
			c.bar(p.x-1,p.y,3,1,"fffaf2")
			c.bar(p.x,p.y-2,1,5,"fffaf2")
