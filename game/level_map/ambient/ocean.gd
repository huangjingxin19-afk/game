extends RefCounted

static func wake(c, x: float, y: float, w: int, t: float) -> void:
	for i in 2:
		var p := fposmod(t*0.4+x*0.13+i*0.5,1)
		var r := roundi(w*(0.45+p*0.5))
		c.bar(x-r, y+5*p, r*2, 1, "f8fbe3", 0.85*(1-p))

static func paint(c, t: float, phase: float) -> void:
	for i in 122:
		var y := -183.0-i*5.6
		if not c.in_view(y,1):
			continue
		var x := (i*137+(i/4)*53)%205
		var blocked := (x<68 and y<-451 and y>-525) or (x>150 and y<-810) or (x<48 and y<-570 and y>-605)
		for j in range(10,20):
			var p: Vector2 = c.points[j]
			if absf(p.x-x)<34 and absf(p.y-y)<25:
				blocked = true
		if not blocked:
			var a := phase*2+x*0.15+y*0.07
			c.bar(x+4*sin(a), y, 3+roundi((i%6)*(1+sin(a))*0.5), 1, "e7f2e5" if sin(a)>0.3 else "b0d2d2")
	for p: Vector2 in [Vector2(177,-284),Vector2(185,-291),Vector2(104,-325),Vector2(172,-651),
			Vector2(23,-741),Vector2(66,-801),Vector2(176,-538)]:
		var a := phase*3+p.x*0.4
		c.prop(1,p.x+sin(a),p.y+1.6*sin(a+0.8))
		wake(c,p.x,p.y+3,8,t)
	for i in range(10,20):
		var p: Vector2 = c.points[i]
		if i not in [11,14,16,19]:
			c.bar(p.x-22,p.y+16,44,4,"79a7ad")
			c.prop(0,p.x,p.y+6+1.4*sin(phase*2+i*1.8))
		wake(c,p.x,p.y+23,24,t)
	for p: Vector2 in [Vector2(38,-468),Vector2(181,-825)]:
		var k := pow(maxf(0, sin(phase*2+p.x)),3)
		c.bar(p.x-3,p.y-45,7,6,"fffde0",0.9*k)
		c.bar(p.x-12,p.y-43,25,1,"ffeb9d",k)
		wake(c,p.x,p.y+13,20,t)
	var bx := 162+8*sin(phase)
	var by := -571+2*sin(phase*3+0.4)
	c.prop(2,bx,by)
	# The boat and its passenger share the same bob and pixel rounding.
	c.draw_set_transform(Vector2.ZERO)
	c.hero.Friend.paint(c,0,Vector2(roundf(bx)-13,roundf(by)-roundf(c.camera.offset)-12)*c.scale_factor,c.scale_factor)
	c.draw_set_transform(Vector2(0,-roundf(c.camera.offset))*c.scale_factor,0,Vector2.ONE*c.scale_factor)
	wake(c,bx,-570,25,t)
	c.prop(3,174+7*sin(phase-0.8),-327+2*sin(phase*3))
	if c.in_view(-166, 15):
		for x in 215:
			if x<91 or x>125:
				var y := -166+roundi(5*sin(x/29.0)+3*sin(x/8.0))
				c.bar(x,y-4+2*sin(phase*2+x/22.0),1,2,"edf6df")
