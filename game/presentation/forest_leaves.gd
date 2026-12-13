extends Control
## A short, non-interactive chapter flourish around the result card.
var time := 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func _process(delta: float) -> void:
	time += delta
	if time > 3.4:
		queue_free()
	queue_redraw()


func _draw() -> void:
	for i in 16:
		var t := time-float(i%6)*0.16
		var x := 18+posmod(i*73,int(maxf(1,size.x-36)))+sin(4*t+i)*16
		var y := t*size.y/2.45
		if absf(x-size.x/2)<size.x*0.41 and absf(y-size.y/2)<180:
			continue
		var tint: Color = [Color("c58a43"),Color("86a254"),Color("f3cc74")][i%3]
		draw_set_transform(Vector2(x,y).round(),roundf((i+t)*4)*PI/4)
		draw_rect(Rect2(-3,-5,6,10),tint)
		draw_rect(Rect2(-5,-3,10,6),tint)
		draw_rect(Rect2(-1,-2,2,10),tint.darkened(0.25))
	draw_set_transform(Vector2.ZERO,0)
