extends RefCounted
## Ocean cutter. One pixel grid for the shell, feet and independently posed pincers.
const PALETTE := {
	"#": Color("664837"), "s": Color("c76a4d"), "r": Color("ed8966"),
	"p": Color("ffb483"), "w": Color("ffefd1"), "b": Color("eb6858")
}
const SHELL := [
	"...########...",
	".##wwpppppp##.",
	"#rwprrrrrrrpr#",
	"#rprrrrrrrrrr#",
	"#rr##rrrr##rr#",
	"#rr##rrrr##rr#",
	"#bbrrr##rrrbb#",
	".#rrpppppprr#.",
	"..#ssssssss#..",
	"...########...",
]
const OPEN := [
	".##..#.",
	"#wp##r#",
	"#pr..r#",
	"#rr#rs#",
	".#rrs#.",
	"..###..",
]
const CLOSED := [
	".......",
	".#####.",
	"#wpppr#",
	"#rrrrs#",
	".#rrs#.",
	"..###..",
]
const FOOT := [".###", "#rs#", "#.#."]


static func home(state: Dictionary) -> Vector2:
	var s: Dictionary = state.scissors
	var edge := Vector2(s.start)
	if s.direction.x != 0:
		edge.x = 0 if s.direction.x > 0 else state.size.x
	else:
		edge.y = 0 if s.direction.y > 0 else state.size.y
	return edge


# The crab's route to the first bite is cosmetic. Check both banks after all
# earlier mechanisms have settled. A wall or a covered bank calls for a dive.
static func needs_dive(state: Dictionary, first: Vector2i) -> bool:
	const links = preload("res://board/scissor_links.gd")
	var d: Vector2i = state.scissors.direction
	var at := Vector2i(home(state))
	while at != first:
		var pair := links.crossing(at,d)
		if state.stacks.has(Vector2i(pair.x,pair.y)) or state.stacks.has(Vector2i(pair.z,pair.w)):
			return true
		if links.wall_at(state,at,d) != Vector4i.ZERO:
			return true
		at += d
	return false


static func forecast(board: Control, cuts: Array, first := 0, progress := 0.0) -> void:
	var axis := Vector2(board.state.scissors.direction)
	var origin: Vector2 = board.board_rect().position
	var size: float = board.tile()
	var ends := {}
	for i in range(first,cuts.size()):
		var bite: Dictionary = cuts[i]
		if bite.colors.is_empty():
			continue
		var a: Vector2 = (origin+Vector2(bite.vertex)*size).round()
		var b: Vector2 = (origin+(Vector2(bite.vertex)+axis)*size).round()
		if i==first:
			a = a.lerp(b,progress).round()
		if a==b:
			continue
		if not board.scissors.active or (board.scissors.phase=="approach" and board.scissors.elapsed<0.24):
			preload("crab_signal.gd").bubble(board,(a+b)*0.5,axis,i,true)
		board.draw_line(a,b,Color("fff6d8"),6)
		board.draw_line(a,b,Color("b73832"),3)
		for point in [a,b]:
			if ends.has(point):
				ends.erase(point)
			else:
				ends[point] = true
	for point: Vector2 in ends:
		board.draw_rect(Rect2(point-Vector2.ONE*5,Vector2.ONE*10),Color("fff4d6"))
		board.draw_rect(Rect2(point-Vector2.ONE*4,Vector2.ONE*8),Color("a84534"))
		board.draw_rect(Rect2(point-Vector2.ONE*2,Vector2.ONE*4),Color("ffe1a1"))


# A sideways crab reaches with its leading claw. Looking up or down it
# brings both claws together at the centre of the seam.
const SIDE := [
	"...########...", ".##wwpppppp##.", "#rwprrrrrrrpr#", "#rprrrrrrrrrr#",
	"#rrrr##rrr##r#", "#rrrr##rrr##r#", "#rrbbrrr#rrbb#", ".#rrpppppprr#.",
	"..#ssssssss#..", "...########...",
]
const UP := [
	"...##....##...", "..#ww#..#ww#..", "..####..####..", ".##pppppppp##.",
	"#wwprrrrrrrrp#", "#prrrpppprrrr#", "#rrrrrrrrrrrr#", "#srrrrrrrrrrs#",
	".#ssssssssss#.", "..##########..",
]
const JAWS := [
	["..####..",".#wppr##","#wrrs###","#rrs#...","#rrs#...",".#rrs###","..#####."],
	["........","..#####.",".#wpprr#","#rrrs##.","#rrs###.",".#rrsrr#","..#####."],
	["........","..####..",".#wppr#.","#rrrrrs#","#rrssrs#",".#ssss#.","..####.."],
]
const PINCH := [".###..","#wpr#.","#prrr#","#rrs##",".#ss#.","..##.."]
const LEG := ["###.",".rs#","..##"]


static func stamp(board: Control, rows: Array, at: Vector2, mirror := false, limit := 100, flip := false) -> void:
	for y in rows.size():
		if at.y+y >= limit:
			break
		var row: String = rows[rows.size()-1-y if flip else y]
		var x := 0
		while x < row.length():
			var key := row[x]
			var end := x+1
			while end < row.length() and row[end] == key:
				end += 1
			if key != ".":
				var left := row.length()-end if mirror else x
				board.draw_rect(Rect2(at+Vector2(left,y),Vector2(end-x,1)),PALETTE[key])
			x = end


static func _foam(board: Control, motion, depth: float) -> void:
	var t: float = motion.elapsed
	var radius := roundi(11*sin(PI*depth)+4*depth)
	for side in [-1,1]:
		var x := -radius if side<0 else 1
		board.draw_rect(Rect2(x,6,radius,2),Color("6eafba"))
		board.draw_rect(Rect2(x,6,radius,1),Color("fff6dc"))
	for i in 5:
		var f := fposmod(t*1.4+float(i)*0.37,1.0)
		var r := roundi(depth*(1.0+sin(f*PI)))
		if r==0:
			continue
		var trail := -Vector2(motion.direction)*f*8 if motion.phase=="approach" else Vector2(motion.direction)*f*8
		var at := (trail+Vector2((i-2)*3+sin(f*TAU)*1.5,5-13*f)).round()
		board.draw_rect(Rect2(at,Vector2.ONE*(r+1)),Color("5399a8"))
		board.draw_rect(Rect2(at,Vector2.ONE*r),Color("eefcff"))


static func draw(board: Control, motion, center: Vector2, above: bool) -> void:
	var u := maxf(1, floorf(board.tile()/22.0))
	var d: Vector2i = motion.direction
	var pose := 0.0
	if motion.active:
		pose = 1.0
		if motion.phase=="approach":
			pose = smoothstep(0,0.23,motion.elapsed)
		elif motion.phase=="settle":
			pose = 1.0-smoothstep(0.06,motion.duration,motion.elapsed)
		elif motion.phase=="exit":
			pose = 0.0
	var vertical := d.y!=0
	var reach := 12.0 if vertical else 14.0
	# Match the logical cut front even on boards with a different pixel scale.
	center += Vector2(d)*(board.tile()*motion.REACH-reach*u)*pose
	var bounds: Rect2 = board.get_global_transform().affine_inverse()*board.get_viewport_rect()
	center.x = clampf(center.x,bounds.position.x+15*u,bounds.end.x-15*u)
	var depth: float = motion.submersion
	var dip := roundi(16*depth)
	var limit := 7-dip if depth>0 else 100
	var sleeping: bool = not motion.active and motion.anticipation<0.05
	var alert: bool = (not motion.active and motion.anticipation>0.3) or (motion.phase=="approach" and motion.elapsed<0.16)
	var breath := roundi(sin(motion.idle_time*2.5))
	if sleeping:
		center.y += (1+breath)*u
	elif alert:
		center.y -= roundf(2*sin(PI*motion.anticipation))*u
	var walking: bool = motion.active and motion.phase!="settle"
	var stride := int(floor(motion.position.dot(Vector2(d))*4)) & 1 if walking else 0
	board.draw_set_transform(center.round(),0,Vector2.ONE*u)
	if not above:
		if depth<0.9:
			board.draw_rect(Rect2(-8,5,16,2),Color("63453640",0.25*(1-depth)))
		board.draw_set_transform(Vector2.ZERO)
		return
	if dip<16:
		board.draw_set_transform(center.round()+Vector2.DOWN*dip*u,0,Vector2.ONE*u)
		var gap := roundi(motion.aperture*3)
		for side: int in [-1,1]:
			for j in 2:
				var step := (stride+j+int(side<0))%2
				var foot := Vector2(-10+j*3 if side<0 else 6-j*3,3+step)
				if vertical and pose>0.5:
					foot = Vector2(-11 if side<0 else 7,-2+j*4+d.y*step)
				stamp(board,LEG if vertical and pose>0.5 else FOOT,foot,side<0,limit)
			var hand := Vector2(-13 if side<0 else 6,-7)
			var raised: float = motion.anticipation
			# Wind up with the leading claw, or both for a vertical snip.
			var lead := vertical or side == d.x
			hand.y -= roundf(raised * (5.0 if lead else 2.0))
			hand.x += side * roundf(raised * 1.5)
			if sleeping:
				hand.y += 4
				hand.x -= side*2
			var sprite := CLOSED if sleeping else OPEN
			var mirrored := side>0
			var flip := false
			if vertical:
				var target := Vector2((-6-gap) if side<0 else gap,-12 if d.y<0 else 6)
				# Travel around the sides of the shell when reaching down.
				hand = hand.lerp(target,pose)
				if d.y>0:
					hand.x += side*5*sin(PI*pose)
				if pose>0.42:
					sprite = PINCH
					flip = d.y>0
			elif side==d.x:
				hand = hand.lerp(Vector2(-14 if side<0 else 6,-3),pose)
				if pose>0.45:
					sprite = JAWS[roundi((1.0-motion.aperture)*2)]
					mirrored = side<0
			else:
				hand.y += pose*(3+stride)
			hand = hand.round()
			var arm := Vector2(side*5,0)
			for k in 7:
				var at := arm.lerp(hand+Vector2(3,3),k/6.0).round()
				stamp(board,["###","#s#","###"],at-Vector2.ONE,false,limit)
			stamp(board,sprite,hand,mirrored,limit,flip)
		var body := SHELL
		if pose>0.5:
			if not vertical:
				body = SIDE
			elif d.y<0:
				body = UP
		stamp(board,body,Vector2(-7,-4-stride),d.x<0,limit)
		if sleeping:
			stamp(board,["rrrrrrrrrr","r###rr###r","brrr##rrrb"],Vector2(-5,0))
			var side := -1 if d.x<0 else 1
			stamp(board,["wwwwww","w####w","www#ww","ww#www","w####w","wwwwww"],Vector2(side*4-3,-11+breath))
			stamp(board,["wwwwwww","w#####w","wwww#ww","www#www","ww#wwww","w#####w","wwwwwww"],Vector2(side*10-3,-18+breath))
		elif alert:
			stamp(board,[".##....##.","#ww#..#ww#","#w##..#w##","#ww#..#ww#",".##....##."],Vector2(-5,-3))
			stamp(board,["##","##"],Vector2(-1,2))
			stamp(board,[".###.","#wpb#","#wbb#","#pbb#","#bbb#",".#b#.","..#..",".....",".###.",".#p#.",".###."],Vector2(-2,-18))
			for side in [-1,1]:
				stamp(board,["##","#p#",".##"],Vector2(-7 if side<0 else 4,-15),side>0)
	if depth>0:
		board.draw_set_transform(center.round(),0,Vector2.ONE*u)
		_foam(board,motion,depth)
	board.draw_set_transform(Vector2.ZERO)
	if motion.active and motion.phase=="close" and not motion.lifted_colors.is_empty():
		var t := smoothstep(0.08,0.32,motion.elapsed)
		var tip: Vector2 = board.board_rect().position + (Vector2(motion.vertex)+Vector2(d)*0.78)*board.tile()
		var normal := Vector2(d).orthogonal()
		var alpha := sin(PI*t)
		for side in [-1,1]:
			for i in 3:
				var at: Vector2 = tip + normal*side*(4+t*(10+i*3)) + Vector2(d)*(i-1)*t*11
				board.draw_rect(Rect2(at.round()-Vector2.ONE,Vector2(5,5)),Color("3684a1",alpha))
				board.draw_rect(Rect2(at.round(),Vector2(3,3)),Color("f2ffff",alpha))
