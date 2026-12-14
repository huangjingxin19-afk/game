extends SceneTree
var bg=Node2D.new()
var k
func _initialize():
	run.call_deferred()
func paint():
	match k:
		0: woodland()
		1: coast()
		2: sky()
# Run from game/ with Godot --resolution 430x820 --script ../design-assets/scenery.gd
# One atlas per theme. Each row contains the 73 px lower band for one paper.
# The sky island has its own 50 px upper band after those four rows.
var actor := -1

func run():
	root.add_child(bg)
	bg.scale=Vector2(2,2)
	bg.draw.connect(paint)
	bg.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	for i in 3:
		k=i
		var path = "res://themes/" + ["forest","ocean","sky"][i]
		var atlas := Image.create(215,342 if i==2 else 292,false,Image.FORMAT_RGBA8)
		var base: Image
		for layer in range(-1,4):
			actor=layer
			bg.queue_redraw()
			await RenderingServer.frame_post_draw
			var im=root.get_texture().get_image()
			assert(im.get_size()==Vector2i(430,820))
			im.resize(215,410,Image.INTERPOLATE_NEAREST)
			if layer < 0:
				base=im
				save_layer(base, path+".png")
				continue
			# Capture only visible pixels. Foreground grass, hull and clouds hide the rest.
			for y in 410:
				for x in 215:
					var pixel = im.get_pixel(x,y)
					if pixel==base.get_pixel(x,y): continue
					if y>=277 and y<350:
						atlas.set_pixel(x,layer*73+y-277,pixel)
					else:
						assert(i==2 and layer==0 and y>=50 and y<100)
						atlas.set_pixel(x,292+y-50,pixel)
		save_layer(atlas, path+"_friends.png")
	quit()

func save_layer(image: Image, path: String):
	if image.save_png(path)!=OK:
		push_error("Could not save " + path)
		quit(1)

func r(x,y,w,h,c):
	if w>0 and h>0:bg.draw_rect(Rect2(round(x),round(y),round(w),round(h)),Color(c))
func block(x,y,w,h,c,d=2):
	r(x+d,y,w-2*d,h,c)
	r(x,y+d,w,h-2*d,c)
	if d>=3:r(x+1,y+1,w-2,h-2,c)
func puff(x,y,s,c):
	for j in range(-s,s+1):
		var a=roundi(sqrt(s*s-j*j))
		r(x-a,y+j,2*a+1,1,c)
func cloud(x,y,c):
	r(x,y,35,2,c)
	r(x+5,y-3,24,4,c)
	r(x+10,y-7,12,4,c)
	r(x+13,y-9,6,3,c)
	r(x+29,y-1,10,2,c)
func sprig(x,y):
	r(x,y,2,4,"54684b")
	r(x-3,y-1,3,2,"678353")
	r(x-2,y+1,3,1,"678353")
	r(x+2,y-3,3,3,"638651")
	r(x+1,y-1,2,2,"638651")
	r(x+2,y-3,2,1,"c7d68b")
	r(x-3,y-1,2,1,"adca75")
func flower(x,y):
	r(x,y,1,4,"819765")
	r(x-2,y-1,5,2,"fff5ce")
	r(x-1,y-2,3,4,"fff5ce")
	r(x,y-1,1,2,"e2a65a")
func arch(x,y):
	for i in [0,23]:
		r(x+i,y,7,22,"8d9e87")
		r(x+i,y,4,22,"bfbea2")
		r(x+i-1,y+3,9,2,"7c947c")
		r(x+i-1,y+2,9,2,"d2cfaf")
	for i in 5:
		r(x+i*2,y-i*2,30-i*4,2,"9ea890")
		r(x+i*2,y-i*2,7,2,"c7c5a6")
		r(x+7+i*2,y-i*2,16-i*4,2,"b1cdbb")
	r(x+8,y-10,14,6,"bcbca2")
	r(x+6,y-10,12,2,"8ea366")
	r(x+10,y-10,3,4,"8ea366")
func woodland():
	r(0,0,215,410,"d5e6da")
	cloud(67,64,"edf1da")
	for i in 44:
		var y=79+8*sin(i*0.35)+5*cos(i*0.14)
		r(5*i,y,5,65,"b1cdbb")
	r(0,119,215,291,"b3c990")
	arch(39,79)
	arch(150,85)
	for i in 22:
		puff(i*11,105+roundi(5*sin(i*2.6)),12,"95b69b")
	for side in [0,1]:
		var x=side*214
		r(x-6,0,13,280,"80745a")
		for i in 7:
			puff(x+(1-2*side)*(i*7),58-i*6,18,"729578")
			puff(x+(1-2*side)*(i*7),47-i*6,20,"547e68")
		for j in 8:
			puff(x+(1-2*side)*(j*6),64-j*5+roundi(4*sin(j*2)),8+j%4,"729578")
			puff(x+(1-2*side)*(j*6),55-j*5+roundi(4*sin(j*2)),8+j%4,"547e68")
		for j in 6:
			puff(x,260+j*9,20-j,"80a372")
	meadow()
func coast():
	r(0,0,215,410,"c5dfe0")
	cloud(8,64,"e4f0e9")
	cloud(92,75,"e4f0e9")
	r(0,94,215,316,"8eb7bd")
	for x in range(0,215,3):
		var h=roundi(max(0,18-abs(x-168)*0.49+sin(x*0.32)*2))
		r(x,94-h,3,h,"869f92")
		r(x,92-h,3,min(h,4),"97b594")
	r(173,61,7,17,"fcf0cf")
	r(173,67,7,4,"cb8060")
	r(172,62,9,2,"7a7c73")
	r(173,58,7,4,"f8da8d")
	r(172,57,9,2,"b66c53")
	r(174,55,5,2,"b66c53")
	r(0,213,215,147,"99c8c7")
	for i in 62:
		r(i*53%215,97+i*37%250,4+i%8,1,"c8e2dc")
	for i in 55:
		var y=342+roundi(5*sin(i*0.26)+2*cos(i*0.68))
		r(i*4,y-4,4,8,"c4dfd5")
		r(i*4,y,4,70,"f1e1bd")
		r(i*4,y,4,2,"fbf5d8")
	for i in 26:r(i*37%215,384+i*13%26,2+i%3,1,"ddc89e")
	harbor()
func sky():
	r(0,0,215,410,"b8cbe2")
	for i in 6:
		r(0,105+42*i,215,45,Color("b8cbe2").lerp(Color("e8dcef"),float(i)/5))
	cloud(60,64,"e2e9f1")
	cloud(174,70,"f1edea")
	cloud(112,86,"e2e9f1")
	for x in [171]:
		for i in 10:
			r(x+i,82+i,24-i*2,1,"9996bf")
			r(x+i,82+i,10-i,1,"b2accd")
		r(x,80,24,3,"99b999")
		r(x+6,70,4,10,"f8eed9")
		r(x+4,69,8,2,"f8eed9")
		r(x+12,74,4,6,"f8eed9")
	for z in 3:
		for i in 17:
			var y=328+roundi(13*sin(i*0.65))
			if z==0:
				puff(i*14,y,16,"f9f1ec")
				r(i*14-7,y,15,95,"f9f1ec")
			if z==1:
				puff(i*14,y+12,14,"e2dbec")
				r(i*14-7,y+12,15,85,"e2dbec")
			if z==2:puff(i*14,408-roundi(6*cos(i)),18,"fff5ec")
	high_clouds()
	for a in [23,51,111,184]:
		var v=297+a%16
		r(a,v,1,5,"fff7de")
		r(a-1,v+2,3,1,"fff7de")
# Body, shaded paper edge and ink. Faces and folds stay on the native pixel grid.
const COLORS = [
	["a6dabb","71b497","43594c"], ["ffbb83","de8657","754d39"],
	["cbb9e8","a38ac9","544764"], ["f8dc81","d3a348","695134"]
]

func paper(id,x,y,left=false):
	var c=COLORS[id]
	var ink=c[2]
	block(x,y,16,15,ink,1)
	r(x+1,y+1,14,13,c[1])
	r(x+1,y+1,14,11,c[0])
	r(x+2,y+1,11,1,"fff1c88c")
	# Dog-ear on the side away from the gaze.
	var step=-1 if left else 1
	var edge=x+14 if left else x+1
	for j in 4:
		r(edge+step*j,y+4-j,1,1,ink)
		for n in range(3-j): r(edge+step*j,y+1+n,1,1,"fff3cd")
	var mid=x+6 if left else x+9
	for eye in [mid-3,mid+2]:
		if id==1:
			r(eye,y+7,2,1,ink)
			r(eye-1,y+8,1,1,ink)
			r(eye+2,y+8,1,1,ink)
		elif id==2:
			r(eye,y+8,2,1,ink)
		else:
			r(eye,y+6,2,3,ink)
		r(eye,y+10,2,1,"dc8364")
	r(mid-1,y+9,2,1,ink)
	if id==1:
		r(mid-1,y+10,2,1,ink)
	if id==0 and k==0:
		r(x+8,y-3,1,3,"526743")
		r(x+5,y-3,3,2,"658749")
		r(x+9,y-4,3,2,"688846")
		r(x+10,y-4,2,1,"b5cd68")

func sit(id,x,y,left=false):
	paper(id,x,y,left)
	for foot in [x+3,x+10]:
		r(foot,y+13,3,4,COLORS[id][2])
		r(foot+1,y+13,1,3,COLORS[id][1])
		r(foot+(-1 if left else 1),y+16,3,2,COLORS[id][2])

func paws(id,x,y):
	for hand in [x+1,x+11]:
		block(hand,y,4,4,COLORS[id][2],1)
		r(hand+1,y+1,2,2,COLORS[id][0])

func meadow():
	for i in 11:
		block(7+i*18,278,22,5+i%3,"98b27d",2)
	for i in 52:
		var x=(37*i+8)%215
		var y=286+(i*31)%120
		r(x,y,3+i%4,1,"c6d69a")
		if i%5==0:r(x+3,y+2,2,1,"93b177")
	for s in [[103,282,15,3],[99,287,12,3],[113,287,8,3],[109,293,18,4],[104,301,12,5],[118,301,16,5],[115,311,25,6],[127,322,20,6],[149,323,8,5],[140,336,28,7],[126,338,11,6]]:
		var x=s[0]
		var y=s[1]
		var w=s[2]
		var h=s[3]
		block(x-1,y+1,w+2,h+1,"97ad76",2)
		block(x,y,w,h+1,"b4ab83",1)
		block(x,y,w,h,"d6ce9f",1)
		r(x+2,y,w-5,1,"e6dbac")
		r(x+w-5,y+h-2,3,1,"c6bc90")
	for x in [1,12,21,185,198,210]:
		var y=299+x%9
		puff(x,y,11,"79985f")
		puff(x,y-4,10,"8aa86b")
		sprig(x,y+7)
	for p in [[91,293],[139,306],[110,319],[175,338],[41,337],[20,322],[85,333],[161,296],[66,296],[86,398],[153,391]]:
		sprig(p[0],p[1])
		if p[0]%2:flower(p[0]+5,p[1]+1)
	# A tree stump and a curious pair in the clearing.
	block(26,316,36,5,"8ca96b",2)
	block(29,307,27,12,"6c563d",2)
	block(30,307,25,11,"ab8057",2)
	for x in [32,38,47,51]:r(x,310,2,5+x%3,"835e43")
	block(28,304,29,7,"785838",2)
	block(29,305,27,5,"e7bb80",2)
	r(33,308,17,1,"ba915f")
	if actor==0:
		r(32,306,21,2,"ac784b")
		sit(0,34,292)
		r(49,300,4,3,"43594c")
		r(49,300,3,2,"a6dabb")
	sprig(30,315)
	flower(36,318)
	if actor==1:
		block(59,325,24,4,"92ad6a",2)
		paper(1,63,311,true)
		for x in [64,75]: r(x,325,3,2,"754d39")
		sprig(74,325)
	if actor==2:
		r(118,312,17,2,"afa577")
		sit(2,119,298,true)
	if actor==3:
		paper(3,170,293,true)
		puff(183,311,7,"79985f")
		puff(173,311,5,"8aa86b")
		paws(3,170,305)
		flower(185,307)
	sprig(62,325)
	flower(82,321)
	# Small butterfly between the two.
	for x in [57,62]:
		r(x,297,4,3,"cf894e")
		r(x,297,3,2,"ffdda2")
		r(x+1,300,2,2,"efb760")
	r(61,299,1,3,"715348")
	for x in [8,21,189,203]:
		puff(x,411,17,"739a6e")
		puff(x,404,12,"86ad78")
		flower(x,395)

func harbor():
	# A short landing on the left, a paper boat on the right.
	for x in [7,45]:
		r(x,310,5,12,"8e7153")
		r(x-3,322,12,1,"cce8db")
	for j in 5:
		block(-2,298+j*4,56,5,"765b45",1)
		r(0,299+j*4,52,3,"d2a06b")
		r(6+j*3,299+j*4,12,1,"efd499")
	for x in [5,46]:
		block(x,305,6,14,"7d5d47",1)
		r(x+1,307,3,10,"a97e55")
		r(x,307,6,2,"f0ca88")
	if actor==1:
		r(28,301,19,2,"a8754d")
		sit(1,30,287)
		# A little fishing float beyond the pier.
		for j in 11: r(45+j*2,294-j,3,1,"825a40")
		r(66,285,1,27,"e6f0dd")
		r(61,313,11,1,"e6f0dd")
		r(64,311,5,3,"c76a4f")
		r(65,310,3,2,"fff0ca")
		r(44,293,3,3,"754d39")
		r(44,293,2,2,"ffbb83")
	if actor==2: sit(2,9,286)
	if actor==3:
		paper(3,176,311,true)
		block(173,323,22,6,"b96949",2)
		block(174,323,20,4,"fff0ca",1)
		r(171,329,27,1,"ecf7e3")
		paws(3,176,322)
	r(51,314,12,1,"e2eee0")
	for i in 5:r(83+i*7,320-i%2*2,4,1,"daeee1")
	r(112,321,44,2,"7eafb1")
	r(108,319,51,1,"e0eee1")
	if actor==0: paper(0,114,295)
	for j in 19:
		r(141-int(j*0.62),289+j,int(j*0.62)+1,1,"fff4d5")
		r(142,289+j,int(j*0.58),1,"e5c79d")
	r(141,287,1,22,"95694d")
	r(142,287,8,4,"cb7b5e")
	for i in 10:
		r(110+i,308+i,49-i*2,1,"a07656")
		if i<9:
			r(112+i,308+i,45-i*2,1,"fff3d1")
			r(134+i,308+i,23-2*i,1,"e9c39a")

	if actor==0: paws(0,114,307)

func high_clouds():
	for i in 12:
		r(32+i,82+i,34-2*i,1,"958eb9")
		r(32+i,82+i,18-i,1,"aaa3ca")
	block(31,79,36,5,"839e88",2)
	r(33,79,31,2,"b5cd91")
	if actor==0:
		r(38,80,20,1,"7b9960")
		sit(0,40,66)
	flower(61,76)
	cloud(14,89,"f5f2f2")
	for d in [0,1]:
		for p in [[129,325,6],[139,322,10],[154,320,12],[166,324,8]]:
			puff(p[0],p[1]-d*2,p[2],"b0a5ce" if d==0 else "fff6ef")
		block(125,323-d*2,48,8,"b0a5ce" if d==0 else "fff6ef",3)
	if actor==1:
		paper(1,144,297,true)
		puff(151,315,5,"fff6ef")
		paws(1,144,309)
	if actor==2:
		paper(2,123,299)
		puff(130,317,6,"fff6ef")
		paws(2,123,311)
	if actor==3:
		paper(3,47,312)
		for x in [47,55,63]: puff(x,330,6,"fff6ef")
		paws(3,47,324)
	puff(141,314,4,"fff6ef")
	puff(160,314,4,"fff6ef")
	for j in 12:
		r(105-2*j,303+j,j+1,1,"807fa5")
		if j>1:r(106-2*j,303+j,j-1,1,"fff6dc")
	for j in 8:r(105-j,303+j*2,1,2,"9687b2")
	for j in 6:r(93+j,314,1,6-j,"9d92ba")
	for i in 7:r(80-7*i,316+i*2,4,1,"fff5e9")
