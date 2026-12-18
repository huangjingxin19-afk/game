extends RefCounted
## Painted in the map's native 215 px coordinates, beneath the scrolling HUD.
const Marker = preload("level_marker.gd")
const ANCHORS = preload("res://levels/challenges/challenge_catalog.gd").ANCHORS
const OFFSET := [Vector2(-53,20),Vector2(70,21),Vector2(-76,-6),Vector2(65,7),Vector2(80,4),Vector2(-67,8)]
const HIT := Rect2(-36,-24,72,46)
const ARROW := ["###########","#wwwwwwwww#"," #yyyyyyy# ","  #yyyyy#  ","   #yyy#   ","    #y#    ","     #     "]
const STAR := ["    #    ","   #y#   ","   #y#   ","###ywy###","#yyyyyyy#"," #yyyyy# ","  #yyy#  "," #yy#yy# "," ##   ## "]
const PALETTE := {
	"h":"465943","L":"c7d985","T":"365d70","r":"c27355",
	"#":"574940","s":"a79a79","l":"f6e6ba","g":"71874c","G":"a8bf71",
	"d":"745145","b":"b67b51","w":"fff4d8","p":"9485ae","v":"675e80",
	"c":"c8c4dc","y":"edb652","a":"a77438","m":"d7efeb","t":"68959c"}
const LANDMARKS := [
	# 双生古树
	[
	"       hhhhh",
	"     hhLLLLLhh",
	"    hLLLGGGGGgh   hhhhh",
	"   hLLGGGGGgggghhhLLLLLh",
	"  hLGGGGgGGGGgghLLLGGGGgh",
	" hhGGGGGGgggggghLGGGGGGgh",
	"hLLGGggGGGgghhhGGGgGGggggh",
	"hGGGGGGggghhh hGGGGggGGggh",
	"hggGGggghb#    hggGgggggh",
	" hhhhhg#db#  #  hhg#dhhh",
	"    #b##db# #b#   #db#",
	"     #bbdb##b#  # #db# #",
	"      #dbdbd#   #b#db##b#",
	"       #bdb#     #dbdbd#",
	"       #bdb#     #dbb##",
	"    Gh #bddb#   #bdb# Gh",
	"  hGgh#bbddb####bdbb#hGgh",
	" hgg#bbddbdbbbbbdbddb#gggh",
	"  hh###################hh"
	],
	# 沉睡的神殿
	[
	"            ##",
	"          ##ll##",
	"        ##llwwll##",
	"      ##llssyyssll##",
	"    ##llsssywwysssll##",
	"  ##llssssssyyssssssll##",
	" #GGGlllllllllllllllllls#",
	" #gGGgsssss##sssssGGGgss#",
	"  ##g#gg###########g####",
	"   #ls#g#dddddddd#g#ls#",
	"   #ls# #d#dddd#d# #ls#",
	"   #ss# #dd####dd# #ss#",
	"   #ll# #dddddddd# #ll#",
	"   #ls# #dddddddd# #ls#",
	"   #ls# #dddddddd# #ls#",
	"  #Ggss############slss#",
	"  #gggs#llllllllll#lGGg#",
	" #sss##llllllllllll##gss#",
	" ########################"
	],
	# 海底回廊
	[
	"       TTTTTT        m",
	"     TTmmmmmmTT    m  m",
	"    TmmmmmtttttT    mm",
	"   TmmmTTTTTttttT",
	"  TmmTT     TtttTTTTTT",
	"  TmtT       TttTmmmmmtT",
	" TmmtT  mm   TttTtTTTtmtT",
	" TmmtT m  m  TttTT   TttT",
	" TtttT  mm   TttT    TmtT",
	" TmmT        TmmT    TmtT",
	" TmtT     m  TmtT    TttT",
	" TmtT   m    TmtT    TmtT",
	" TmtT        TmtT r  TmtT",
	" TttT        TttT r rTttT",
	"rTmtT r      TmtT rrrTmtT",
	"rrmtTr    mm TmtT  r TmtT",
	" TrrrT  mmm TmmttT rTmmttT",
	"TTTrTTmmttTTTTTTTTTTTTTTTT",
	"  mmmttttttmmmmmmtttttmm"
	],
	[], # 风暴之眼由动态水纹绘制
	# 逆风之翼
	[
	"                       vv",
	"                    vvvwv",
	"       m         vvvwwwcv",
	" mmmmmmm      vvvwwwwccv",
	"            vvwwwwwccpv",
	"         vvvwwwwcccppv",
	"        vwwwwwccppvvvvvv",
	" mmmm  vwwwwccpvvvwwwcv",
	"      vwwwccpvvwwwwccv",
	"     vwwwccpvwwwccppv",
	"    vwwwccpvvccppvvv",
	"   vwwwccpvppvvvwwcv",
	"   vwcccpvvvwwwccpv",
	"  vwcccvcwwwccppvv",
	"  vcccvcccpppvvv",
	" vcccvppvvvvv",
	" vcpvvvv",
	" vpv",
	" vv"
	],
	# 星轨终章
	[
	"            a",
	"         vvvavvv",
	"       vvccayaccvv    vvv",
	"      vpc  aya  cpvvvvwwv",
	"     vpc  aywya  vvwvv cv",
	"    vpc   aywya  vvv  cpv",
	"    v   aaywwwyaa    vcv",
	"   v  aayywwwwwyyaa vcv",
	"   vaayywwwwwwwwwyyaav",
	"  vcv aayywwwwwyyaa  v",
	" vcv    aaywwwyaa   v",
	"vcv  vvv  aywya   cpv",
	"vc vvwvv  aywya  cpv",
	"vwwvvvvpc  aya  cpv",
	"vvv    vvccayaccvv",
	"         vvvavvv",
	"            a"
	]
]
# Use the same landmark and completion star as the map at an integer 4x scale.
static func award_texture(index: int) -> Texture2D:
	var image := Image.create_empty(43,26,false,Image.FORMAT_RGBA8)
	var rows: Array = LANDMARKS[index]
	var width := 0
	for row in rows:
		width = maxi(width,row.length())
	var origin := Vector2i((43-width)>>1, (26-rows.size())>>1)
	for y in rows.size():
		for x in rows[y].length():
			var key: String = rows[y][x]
			if PALETTE.has(key):
				image.set_pixelv(origin+Vector2i(x,y),Color(PALETTE[key]))
	for y in STAR.size():
		for x in STAR[y].length():
			var key: String = STAR[y][x]
			if PALETTE.has(key):
				image.set_pixel(29+x,16+y,Color(PALETTE[key]))
	for at in [Vector2i(5,8),Vector2i(36,4),Vector2i(8,20)]:
		image.fill_rect(Rect2i(at-Vector2i.RIGHT,Vector2i(3,1)),Color("e1a444"))
		image.fill_rect(Rect2i(at-Vector2i.DOWN,Vector2i(1,3)),Color("e1a444"))
		image.set_pixelv(at,Color("fff4bc"))
	return ImageTexture.create_from_image(image)


static func stamp(map, at: Vector2, rows: Array) -> void:
	for y in rows.size():
		for x in rows[y].length():
			var key: String = rows[y][x]
			if key!=" ":
				map.bar(at.x+x,at.y+y,1,1,PALETTE[key])

static func visible_at(map, y: float) -> bool:
	return y >= 4 and y <= map.stage.size.y - 12

static func _landmark(map, index: int, p: Vector2, open: bool) -> void:
	var t: float = map.clock * TAU / 10.0 if map.motion_enabled else 0.0
	var at := p - Vector2(13,9)
	match index:
		0,1:
			map.bar(p.x-16,p.y+7,32,5,"789356",0.55)
			map.bar(p.x-12,p.y+10,24,4,"88a363",0.65)
			stamp(map,at,LANDMARKS[index])
			if index==0:
				for i in 2:
					var fall := fposmod(t/PI+i*0.5,1.0)
					if fall < 0.65:
						var x := p.x+(-9 if i==0 else 7)+sin(fall*12)*3
						map.bar(x,p.y-2+fall*21,2,1,"e6bc64")
						map.bar(x+1,p.y-3+fall*21,2,1,"859440")
			elif open:
				map.bar(p.x-5,p.y,8,6,"edb258",0.68+0.18*sin(t*3))
				map.bar(p.x-4,p.y+2,6,4,"fff0a6",0.72)
				for j in 3:
					map.bar(p.x-5-j,p.y+8+j*2,10+j*2,2,"d5c494")
					map.bar(p.x-5-j,p.y+9+j*2,10+j*2,1,"9f926b")
		2:
			stamp(map,at+Vector2(0,2),LANDMARKS[index])
			var line := p.y+4+roundf(sin(t*3))
			map.bar(p.x-14,line,28,9,"8ebabc",0.74)
			for i in 4:
				map.bar(p.x-17+i*8+sin(t*4+i)*2,line+i%2,6,1,"e3f2de")
			for i in 3:
				var rise := fposmod(t/PI+i/3.0,1.0)
				map.bar(p.x-16+sin(9*rise)*2,line-17*rise,2,2,"edf9ed",1.0-rise)
		3:
			# The three foam crests wind inward around the still eye.
			for r in range(10,0,-1):
				var w := roundi(sqrt(100-r*r+1)*1.45)
				for side in [-1,1]:
					map.bar(p.x-w,p.y+side*(r-1),2*w,1,"508395",0.72)
			for arm in 3:
				for j in 36:
					var a := arm*TAU/3+t*2+j*0.095
					var r := 15.0-j*0.34
					var v := p + Vector2(cos(a),sin(a)*0.60)*r
					map.bar(v.x,v.y,2,2,"a4d9d9" if j<24 else "427180")
					if j in range(4,17):
						map.bar(v.x,v.y,2,1,"eef7df")
			map.bar(p.x-2,p.y-1,5,3,"fcf0ba")
		4:
			map.prop(5,p.x,p.y+10)
			for y in LANDMARKS[index].size():
				var sway := roundf((1.0-y/18.0)*sin(t*3)*2)
				stamp(map,at+Vector2(sway,y-2),[LANDMARKS[index][y]])
		5:
			map.prop(4,p.x,p.y+10)
			stamp(map,at+Vector2(0,-2),LANDMARKS[index])
			for i in 2:
				var a := t*2+i*PI
				var star := p+Vector2(13*cos(a),4*sin(a)-6*cos(a)-3)
				map.bar(star.x-1,star.y-1,3,3,"947ead")
				map.bar(star.x,star.y,2,2,"fff4bc")


static func paint(map, index: int, status: int) -> void:
	var chapter := index / 2
	var root: Vector2 = map.points[ANCHORS[index]-1]
	var center: Vector2 = root + OFFSET[index]
	var screen_y: float = center.y - roundf(map.camera.offset) - map.header_end
	if not visible_at(map, screen_y):
		return
	var open := status >= 0
	for i in range(3,10):
		var pos := root.lerp(center,i/12.0)
		if chapter == 0:
			map.bar(pos.x-2,pos.y,5,3,"a69a71")
			map.bar(pos.x-2,pos.y-1,5,3,"e0d3a7")
		else:
			map.bar(pos.x-1,pos.y,3,2,"fff1cc" if open else "d2cbb7")
	_landmark(map,index,center,open)
	var badge := center + Vector2(13,9)
	map.draw_circle(badge,6,Color("fff4cf"))
	if status in [-1,2]:
		map.draw_texture_rect(Marker.LOCK if not open else Marker.CHECK,Rect2(badge-Vector2(7,7),Vector2(14,14)),false)
	else:
		stamp(map,badge-Vector2(4,4),STAR)
		var bob := roundi(sin(map.clock*2)) if map.motion_enabled and map.branch_cues.has(index) else 0
		stamp(map,center+Vector2(-5,-20+bob),ARROW)
