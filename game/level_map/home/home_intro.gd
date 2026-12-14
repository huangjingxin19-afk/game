extends Control

const TITLE = preload("../assets/home/title.png")
const Friend = preload("../paper_friend.gd")
const DURATION := 2.4
const REVEAL := 1.5
var elapsed := DURATION
var target := Vector2.ZERO
var landing := Vector2.ZERO
var zoom := 1.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST
	hide()


func advance(seconds: float) -> void:
	elapsed = minf(DURATION,seconds)
	visible = elapsed < DURATION
	queue_redraw()


func _sheet(rect: Rect2, id: int, light: float) -> void:
	var palette: Array = Friend.PALETTE[id]
	draw_rect(rect, Color(palette[2]))
	if rect.size.x > 4 and rect.size.y > 4:
		draw_rect(rect.grow(-2), Color(palette[0]).lightened(light))
		var corner := minf(rect.size.x,rect.size.y)*0.27
		var tip := rect.position+Vector2(2,2)
		draw_colored_polygon(PackedVector2Array([tip,tip+Vector2(corner,0),tip+Vector2(0,corner)]),Color("fff3cd"))


# Two hinges open in sequence. Project the moving half about its crease.
func _parcel(center: Vector2, unit: float) -> void:
	var width := 24*unit
	var a := smoothstep(0.08,0.40,elapsed)
	var b := smoothstep(0.36,0.70,elapsed)
	var pivot := center + Vector2((a-1)*width/2,(b-1)*width/2)
	var extent := Vector2.ONE*width
	draw_rect(Rect2(pivot+Vector2(-width*a,3*unit-width*b),extent*Vector2(1+a,1+b)),Color("90663c26"))
	_sheet(Rect2(pivot,extent),1,0)
	var x := cos(PI*a)*width
	_sheet(Rect2(pivot+Vector2(minf(0,x),0),Vector2(absf(x),width)),0,0.22*sin(PI*a))
	if b>0:
		var y := cos(PI*b)*width
		for i in 2:
			_sheet(Rect2(pivot+Vector2((i-1)*width,minf(y,0)),Vector2(width,absf(y))),i+2,0.26*sin(PI*b))


func _draw() -> void:
	var unit := size.x/215.0
	var move := smoothstep(REVEAL,DURATION,elapsed)
	var center := (size*Vector2(0.5,0.44)).round()
	var tint := Color(1,1,1,1-move)
	draw_rect(Rect2(Vector2.ZERO,size),Color("fbf2db")*tint)
	for y in range(4,ceili(size.y/unit),17):
		for x in range(5,215,17):
			draw_rect(Rect2(Vector2(x,y)*unit,Vector2.ONE*unit),Color("e9dcc2")*tint)
	if elapsed < 0.77:
		_parcel(center,unit)
		if elapsed < 0.70:
			return
	var open := smoothstep(0.70,1.29,elapsed)
	var middle := center.lerp(target,move)
	var scale_now := lerpf(unit*1.2,zoom,move)
	var drift := smoothstep(1.32,2.14,elapsed)
	for i in 12:
		var angle := i*TAU/12
		var pos := center+Vector2(cos(angle)*95,sin(angle)*68)*unit*drift
		var pixel := Color(["8ab576","7dbcce","fffefe"][i%3],sin(drift*PI))
		draw_set_transform(pos.round(),0,Vector2.ONE*unit)
		match i%3:
			0:
				for j in 4:
					draw_rect(Rect2(j,-j,3,2),pixel)
			1:
				draw_rect(Rect2(0,0,4,4),pixel,false,1)
				draw_rect(Rect2(-2,5,1,1),pixel)
			2:
				draw_rect(Rect2(0,0,5,1),pixel)
				draw_rect(Rect2(2,-2,1,5),pixel)
		draw_set_transform(Vector2.ZERO)
	# Alternating folds reveal the logo from the centre.
	for i in 4:
		var x1 := roundf(middle.x+(i-2)*30.5*scale_now*open)
		var x2 := roundf(middle.x+(i-1)*30.5*scale_now*open)
		if x2>x1:
			var dest := Rect2(x1,roundf(middle.y-23*scale_now),x2-x1,roundf(46*scale_now))
			draw_texture_rect_region(TITLE,dest,Rect2(i*30.5,0,30.5,46),Color.WHITE.darkened((1-open)*(0.12+0.2*(i%2))))
	for i in 4:
		var side := Vector2(-1 if i%2==0 else 1,-1 if i>=2 else 1)
		var foot := center+(side*Vector2(12+69*open,12+15*open)+Vector2(0,11-7*sin(open*PI)))*unit
		var factor := 1.5
		var alpha := smoothstep(0.70,0.77,elapsed)
		if i == 0:
			foot = foot.lerp(landing,move) + Vector2.UP*sin(move*PI)*unit*14
			factor = lerpf(factor,1.25,move)
		else:
			foot += side*unit*move*48
			alpha *= 1-smoothstep(0.02,0.65,move)
		if alpha>0:
			Friend.paint(self,i,foot,unit*factor,alpha)
