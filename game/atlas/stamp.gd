extends Control
## Draw game sprites at their native pixel grid.
const UI = preload("res://ui_pixel/components/pixel_ui.gd")
const Cutter = preload("res://presentation/theme_cutter.gd")
const Crab = preload("res://presentation/crab_art.gd")
const Wheel = preload("res://presentation/turntable_art.gd")
const Wave = preload("res://presentation/wave_art.gd")
const Wall = preload("res://presentation/wall_art.gd")
const Portal = preload("res://presentation/portal_art.gd")
const Gate = preload("res://assets/board_pixel/portal_sky_fixed.png")
const Moving = preload("res://assets/board_pixel/portal_sky_moving.png")
var vine := preload("res://presentation/vine_art.gd").new()
var key := ""
var stage_art: Resource
var push = null
var state := {}
var clock := 0.0
var animated := false
var grade := 2


func show_grade(value: int) -> void:
	grade = value
	queue_redraw()


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST


func _process(delta: float) -> void:
	if animated and is_visible_in_tree():
		clock += delta
		queue_redraw()


func tile() -> float:
	return 54.0


func board_rect() -> Rect2:
	return Rect2(_center(Vector2i.ZERO)-Vector2(27,0),Vector2(54,54))


func _center(_cell: Vector2i) -> Vector2:
	return (size/2).round()+Vector2(0,roundf(sin(clock*2.8)*2))


func _draw() -> void:
	var c := _center(Vector2i.ZERO)
	match key:
		"clip","shell","storm":
			draw_texture_rect(Cutter.sprite(stage_art.id,0),Rect2(c-Vector2.ONE*25,Vector2.ONE*50),false)
		"crab":
			draw_set_transform(c,0,Vector2.ONE*2)
			Crab.stamp(self,Crab.SHELL,Vector2(-7,-4))
			for side in [-1,1]:
				Crab.stamp(self,Crab.OPEN if fmod(clock,2)<1.7 else Crab.CLOSED,Vector2(-13 if side<0 else 6,-7),side>0)
				Crab.stamp(self,Crab.FOOT,Vector2(-9 if side<0 else 5,4),side>0)
		"star","carrier":
			draw_texture_rect(Portal.face(Gate if key=="star" else Moving),Rect2(c-Vector2.ONE*27,Vector2.ONE*54),false)
		"vortex","wheel":
			var art := Wheel.new()
			art.board = self
			art.unit = 0.61
			art.c = c
			art.sign_dir = 1
			art.spin = clock*0.45
			if key=="vortex":
				art.vortex()
			else:
				draw_set_transform(c,0,Vector2.ONE*0.61)
				art.windmill(0,clock*0.4)
		"wave","gust":
			state = {"wave":{"cell":Vector2i.ZERO,"grade":grade,"direction":Vector2i.RIGHT},"stacks":{}}
			Wave.draw(self,clock if animated else 0.0)
		"log","reef_wall","cliff":
			state = {"wall_edges":{Vector4i(0,0,1,0):true}}
			Wall.new().draw(self)
		"vine":
			vine._draw_plate(self,c,0)
		"helper":
			_sheet(c,Color("e8dabc"))
		"bridge":
			for x in [-1,0,1]:
				for y in [-1,0,1]:
					if x==0 and y!=0: continue
					var rect := Rect2(c+Vector2(x,y)*16-Vector2.ONE*8,Vector2.ONE*16)
					draw_rect(rect,UI.INK)
					draw_rect(rect.grow(-1),Color("b7c992") if (x+y)%2 else Color("e8deab"))
		"fold_goal":
			draw_texture_rect(UI.texture("mascots/cyan_idle.png"),Rect2(c-Vector2.ONE*25,Vector2.ONE*50),false)
		"colors","overlap","layers":
			_sheet(c+Vector2(-9,-6),Color("9fd3b4"))
			_sheet(c+Vector2(9,6),Color("f4b380"))
			if key=="colors":
				draw_circle(c+Vector2(-12,-8),6,Color("387c60"),false,3)
				draw_set_transform(c+Vector2(10,6),PI/4)
				draw_rect(Rect2(-5,-5,10,10),Color("ab542c"),false,3)
			elif key=="layers":
				draw_texture(preload("res://assets/board_pixel/layer_cyan.png"),c-Vector2(6,6))
		_:
			draw_string(UI.DISPLAY_FONT,c+Vector2(-22,11),"?",HORIZONTAL_ALIGNMENT_CENTER,44,32,Color("a69374"))
	draw_set_transform(Vector2.ZERO)


func _sheet(c: Vector2, tint: Color) -> void:
	draw_rect(Rect2(c-Vector2.ONE*17,Vector2.ONE*34),UI.INK)
	draw_rect(Rect2(c-Vector2.ONE*15,Vector2.ONE*30),tint)
	draw_rect(Rect2(c-Vector2.ONE*13,Vector2(8,3)),Color("fffae7"))
	draw_rect(Rect2(c+Vector2(-15,12),Vector2(30,3)),tint.darkened(0.17))
