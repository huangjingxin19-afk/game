extends RefCounted
## Painted in the map's native 215 px coordinates, beneath the scrolling HUD.
const OFFSET := [Vector2(64,13),Vector2(63,6),Vector2(-61,9)]
const PALETTE := {
	"#":"574940","s":"a79a79","l":"f6e6ba","g":"71874c","G":"a8bf71",
	"d":"745145","b":"b67b51","w":"fff4d8","p":"9485ae","v":"675e80",
	"c":"c8c4dc","y":"edb652","a":"a77438","m":"d7efeb","t":"68959c"}
const LANDMARKS := [
	[
	"    gg#########g    ",
	"   g#GglllsllllG#   ",
	"  g#ssG###l###gs#   ",
	"   #ls#ll#s#ll#s#   ",
	"   #sg###lll###l#   ",
	"   #lG#  ###  #s#   ",
	"   #ls#       #l#   ",
	"   #ss#       #s#   ",
	"   #ll#       #s#   ",
	"   #ls#       #l#   ",
	"  #Gss#       #ss#  ",
	"  #ggg#########gG#  ",
	" #sGgssllllllssggs# ",
	"  ################  "],
	[
	"          #bbb      ",
	"          #b        ",
	"        wl#         ",
	"       wll#  w      ",
	"      wwll#  ll     ",
	"     wwwll#  lll    ",
	"    wwwlll#  llll   ",
	"   #      #       # ",
	"   #b#####d#######b#",
	"   #bblllbbbbbllbb# ",
	"    #dd#dd#dd#ddd#  ",
	"     #bbbbbbbbbb#   ",
	"  mmtt##########mmm ",
	"    ttttmmmmtttt    "],
	[
	"          y         ",
	"        vvavv       ",
	"      vvwwlwwvv     ",
	"    vvwwcclccwwvv   ",
	"  vvwwccpplppccwwvv ",
	"   vvvvvvvvvvvvvvv  ",
	"    wc wc    wc wc  ",
	"    cp cp    cp cp  ",
	"    wc wc    wc wc  ",
	"   vvvvvvvvvvvvvvv  ",
	"  wwllllwlllllwllww ",
	"   ccppppppppppccc  ",
	"     vvvpppppvv     ",
	"        vppv        "]
]
const BADGES := [
	["   aaa"," aaywa","ayyyya","awyaa "," aya  ","a     "],
	["  a   "," aya  ","awaya ","  a   ","ayyyya"," aaaa "],
	["   a   ","  aya  ","aayyyaa"," aywya "," ayyya "," a   a "]]

static func stamp(map, at: Vector2, rows: Array) -> void:
	for y in rows.size():
		for x in rows[y].length():
			var key: String = rows[y][x]
			if key!=" ":
				map.bar(at.x+x,at.y+y,1,1,PALETTE[key])

static func paint(map, chapter: int, root: Vector2, status: int) -> void:
	var center: Vector2 = root+OFFSET[chapter]
	if not map.in_view(center.y,30):
		return
	var open := status>=0
	var pulse := 0
	if map.motion_enabled and open:
		pulse = roundi(sin(map.clock*2))
	if open:
		for i in range(4,10):
			var pos := root.lerp(center,i/12.0)
			map.bar(pos.x,pos.y+1,3,2,["8c916b","67939a","9d98b9"][chapter])
			map.bar(pos.x,pos.y,3,2,"fff0bd")
	# Enlarge the tiny silhouettes independently of the dotted path.
	var zoom: float = map.scale_factor
	var origin := Vector2(0,-roundf(map.camera.offset))*zoom
	map.draw_set_transform(origin-center*zoom*0.5,0,Vector2.ONE*zoom*1.5)
	var at := center-Vector2(10,7)
	if chapter==1:
		at.y += pulse if open else 4
	elif chapter==2:
		at.y += pulse
	stamp(map,at,LANDMARKS[chapter])
	match chapter:
		0:
			if open:
				for i in 3:
					map.bar(at.x+7+i,at.y+6+i,7-i*2,5-i,["b57b46","f7c268","fff2bb"][i])
			else:
				stamp(map,at+Vector2(7,6),["gGgggGg","sgGgsGs","ggsgGgs","gsGggGg","GgsgGsg"])
		1:
			if open:
				map.bar(at.x+9,at.y+8,3,3,"efb14d")
				map.bar(at.x+10,at.y+8,1,2,"fffad3")
			else:
				for i in 6:
					map.bar(at.x+i%2,at.y+9+i,20,1,"95b9bc")
		2:
			if not open:
				stamp(map,at+Vector2(0,5),["    www     www","  wwwwwww wwwwww","wwwwwwwwwwwwwwwwwww","cccccccccccccccccccc"])
			else:
				map.bar(at.x+9,at.y+6,2,3,"ffe399")
	if open:
		stamp(map,at+Vector2(19,-1+pulse),["  w  ","  y  ","wywyw","  y  ","  w  "])
	if status>0:
		stamp(map,at+Vector2(7,-7),BADGES[chapter if status==2 else 2])
	map.draw_set_transform(origin,0,Vector2.ONE*zoom)
