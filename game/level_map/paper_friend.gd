extends RefCounted
## Shared native pixel grid. Anchor is the bottom centre of the sheet.
const PALETTE = [
	["a6dabb","71b497","43594c"], ["ffbb83","de8657","754d39"],
	["cbb9e8","a38ac9","544764"], ["f8dc81","d3a348","695134"]
]


static func paint(c: CanvasItem, id: int, foot: Vector2, unit: float, alpha := 1.0, seated := false) -> void:
	var colors: Array = PALETTE[id]
	var ink := Color(colors[2],alpha)
	var face := Color(colors[0],alpha)
	var edge := Color(colors[1],alpha)
	var cream := Color("fff3cd",alpha)
	c.draw_set_transform(foot.round(),0,Vector2.ONE*unit)
	c.draw_rect(Rect2(-7,-15,14,15),ink)
	c.draw_rect(Rect2(-8,-14,16,13),ink)
	c.draw_rect(Rect2(-7,-14,14,13),edge)
	c.draw_rect(Rect2(-7,-14,14,11),face)
	c.draw_rect(Rect2(-3,-14,8,1),cream)
	var left := id in [1,3]
	for j in 4:
		var x := 6-j if left else -7+j
		c.draw_rect(Rect2(x,-14,1,4-j),cream)
		c.draw_rect(Rect2(x,-11-j,1,1),ink)
	var mid := -2 if left else 1
	for x in [mid-3,mid+2]:
		if id == 1:
			c.draw_rect(Rect2(x,-8,2,1),ink)
			c.draw_rect(Rect2(x-1,-7,1,1),ink)
			c.draw_rect(Rect2(x+2,-7,1,1),ink)
		else:
			c.draw_rect(Rect2(x,-7,2,1) if id==2 else Rect2(x,-9,2,3),ink)
		c.draw_rect(Rect2(x,-5,2,1),Color("dc8364",alpha))
	c.draw_rect(Rect2(mid-1,-6,2,2 if id==1 else 1),ink)
	if id == 0:
		c.draw_rect(Rect2(0,-18,1,3),ink)
		c.draw_rect(Rect2(-3,-18,3,2),Color("658749",alpha))
		c.draw_rect(Rect2(1,-19,3,2),Color("688846",alpha))
		c.draw_rect(Rect2(2,-19,2,1),Color("b5cd68",alpha))
	if seated:
		for x in [-5,2]:
			c.draw_rect(Rect2(x,-2,3,4),ink)
			c.draw_rect(Rect2(x+1,-2,1,3),edge)
	c.draw_set_transform(Vector2.ZERO)
