extends Control
## Feathers drift along the side margins, leaving the result buttons clear.
var elapsed := 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func _process(delta: float) -> void:
	elapsed += delta
	if elapsed > 3.6:
		queue_free()
	queue_redraw()


func _draw() -> void:
	for i in 22:
		var t := elapsed - (i%5)*0.16
		if t < 0.0:
			continue
		var x := 18.0 + (i*13)%25 + sin(t*4+i)*9
		if i%2 == 1:
			x = size.x-x
		var alpha := smoothstep(0,0.2,t)*(1.0-smoothstep(2.2,2.9,t))
		if i < 8:
			draw_set_transform(Vector2(x,t*size.y/2.7).round(), roundf(sin(t*3+i)*2)*PI/8)
			draw_rect(Rect2(-3,-6,6,11),Color("fff9dc",alpha))
			draw_rect(Rect2(-5,-4,10,6),Color("fdfaff",alpha))
			draw_rect(Rect2(-1,-3,2,12),Color("b9b7dc",alpha))
			draw_rect(Rect2(2,0,3,2),Color("b9b7dc",alpha))
		else:
			var at := Vector2(x, (i*97)%int(maxf(1,size.y))-20*t)
			draw_set_transform(at.round(),0)
			var radius := roundf(3+2*sin(t*6+i))
			draw_rect(Rect2(-1,-radius,2,2*radius),Color("fff2af",alpha))
			draw_rect(Rect2(-radius,-1,2*radius,2),Color("fff2af",alpha))
	draw_set_transform(Vector2.ZERO,0)
