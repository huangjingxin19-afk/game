extends Control

const TITLE = preload("../assets/home/title.png")
const PAIR = [preload("res://ui_pixel/assets/mascots/cyan_idle.png"),preload("res://ui_pixel/assets/mascots/orange_idle.png")]
var elapsed := 1.5
var target := Vector2.ZERO
var zoom := 1.0

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()

func advance(seconds: float) -> void:
	elapsed = minf(1.5,seconds)
	visible = elapsed < 1.5
	queue_redraw()

func _draw() -> void:
	var move := smoothstep(0.78,1.5,elapsed)
	var hop := smoothstep(0.07,0.52,elapsed)
	var unfold := smoothstep(0.33,0.78,elapsed)
	var tint := Color(1,1,1,1-move)
	draw_rect(Rect2(Vector2.ZERO,size),Color("fbf2db")*tint)
	var unit := size.x / 215.0
	for y in range(4,ceili(size.y/unit),17):
		for x in range(5,215,17):
			draw_rect(Rect2(Vector2(x,y)*unit,Vector2.ONE*unit),Color("e9dcc2")*tint)
	var center := (size*Vector2(0.5,0.44)).lerp(target,move).round()
	var scale_now := lerpf(unit*1.25,zoom,move)
	var region := Rect2(61*(1-unfold),0,122*unfold,46)
	if unfold > 0:
		draw_texture_rect_region(TITLE,Rect2(center-region.size*scale_now/2,region.size*scale_now),region)
	var side := roundf((40-14*unfold)*unit)
	for i in 2:
		var pos := center + Vector2((2*i-1)*(132-111*hop+59*unfold),12*(1-hop-sin(PI*hop)))*unit
		draw_texture_rect(PAIR[i],Rect2((pos-Vector2.ONE*side/2).round(),Vector2.ONE*side),false,tint)
