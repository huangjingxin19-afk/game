extends RefCounted
## The platform stays in grid space even as the pinwheel turns.
const CLOUD := Color("fffdf3")
const SHADE := Color("817bac")
const GOLD := Color("efc575")


static func base(board: Control, pivot: Vector2i) -> void:
	for x in range(-1,2):
		for y in range(-1,2):
			var rect: Rect2 = board._cell_rect(pivot+Vector2i(x,y),0.5)
			board.draw_rect(rect, Color("dce8f6") if (x+y)%2 == 0 else Color("d4daf0"))


static func sheets(board: Control, stacks: Dictionary, rotor) -> void:
	var on_deck := {}
	var rest := {}
	var raising: bool = not rotor.cue.is_empty() and board.preview.valid
	var area := Rect2i(board.state.turntable.pivot-Vector2i.ONE,Vector2i(3,3))
	for cell: Vector2i in stacks:
		if area.has_point(cell):
			on_deck[cell] = stacks[cell]
		else:
			rest[cell] = stacks[cell]
	if raising:
		# Only lift the visible cargo. Never split a connected overhanging sheet.
		var lifted := {}
		for cell: Vector2i in on_deck:
			if board._top_at(stacks,cell) in rotor.cue.cargo.get(cell,[]):
				lifted[cell] = stacks[cell]
			else:
				rest[cell] = stacks[cell]
		board._draw_papers(rest)
		board.draw_set_transform(Vector2.UP*maxf(1,roundf(board.tile()/27.0)))
		board._draw_papers(lifted)
		on_deck = lifted
	else:
		board._draw_papers(stacks)
	for cell: Vector2i in on_deck:
		board.draw_rect(board._cell_rect(cell,2),Color("ddf3ff",0.18 if raising else 0.10))
	board.draw_set_transform(Vector2.ZERO)


static func rim(board: Control, rotor) -> void:
	var lit: bool = rotor.active or not rotor.cue.is_empty() or board.preview.has("overhang")
	var tile: float = board.tile()
	var size := roundf(tile*3)
	var half := size*0.5
	var corners := [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]
	var cloud := Color(CLOUD,1.0 if lit else 0.90)
	var shade := Color(SHADE,0.88 if lit else 0.64)
	if board.preview.has("overhang"):
		cloud = Color("fff3c6")
		shade = Color("886c96")
	var u := maxf(1,roundf(tile/28.0))
	for i in 4:
		var start: Vector2 = (rotor.c+corners[i]*half).round()
		board.draw_set_transform(start,i*PI/2)
		# A soft ribbon and occasional stepped wisps, distinct from goal dashes.
		board.draw_rect(Rect2(4,-2,size-8,4),shade)
		board.draw_rect(Rect2(4,-1,size-8,2),cloud)
		if lit:
			board.draw_rect(Rect2(5,2,size-10,u),Color("d4f5ff",0.8))
		for x in [roundf(size*0.15),roundf(size*0.82)]:
			board.draw_rect(Rect2(x-4*u,-2*u-1,8*u,2*u),Color(SHADE,0.40))
			board.draw_rect(Rect2(x-u,-3*u-1,3*u,u),Color(SHADE,0.40))
			board.draw_rect(Rect2(x-4*u,-2*u,8*u,2*u),cloud)
			board.draw_rect(Rect2(x-u,-3*u,3*u,u),cloud)
		# A slow glint follows the spin without moving the actual hit boundary.
		var travel := fposmod(float(rotor.breeze)*rotor.sign_dir-i,4.0)
		if travel < 1.0:
			var x := roundf(lerpf(6,size-6,travel))
			board.draw_rect(Rect2(x-5,2,10,2),CLOUD)
			board.draw_rect(Rect2(x-2,4,4,1),CLOUD)
		# Small inward folded tabs, with a single warm facet.
		for row in 5:
			var width := (5-row)*u
			board.draw_rect(Rect2(-u,(row-1)*u,width+1,u+1),SHADE)
			if row in [1,2,3]:
				board.draw_rect(Rect2(0,(row-1)*u,width-u,u),GOLD if row==1 else CLOUD)
	board.draw_set_transform(Vector2.ZERO)
