extends Control

const UI = preload("res://ui_pixel/components/pixel_ui.gd")
const TITLE = preload("../assets/home/title.png")
const SOUND = preload("../assets/home/sound.png")
const MUTE = preload("../assets/home/mute.png")
const INKS = ["43583d","2e5969","5e527c"]
const TRIM = ["7ba565","65a5b1","9889b6"]
const Action = preload("home_action.gd")
var action := Action.new()
var gear := Button.new()
var sound := Button.new()
var locate := Button.new()
var atlas := Button.new()
var unseen := false
var title := ""
var status := ""
var notice := ""
var blocked := false
var opening := false
var fade := 0.0
var delay := 0.0
var bottom_color := Color.WHITE
var lower_inset := 0.0

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(action)
	_icon(gear,preload("../assets/home/gear.png"),"设置")
	_icon(sound,SOUND,"关闭声音")
	_icon(locate,preload("../assets/home/locate.png"),"定位当前关卡")
	_icon(atlas,null,"折纸图鉴")
	atlas.draw.connect(_draw_book)
	gear.position = Vector2(7,16)
	sound.position = Vector2(182,16)

func _icon(button: Button, icon: Texture2D, label: String) -> void:
	add_child(button)
	button.icon = icon
	button.accessibility_name = label
	button.flat = true
	for state in ["normal","pressed","hover","disabled","hover_pressed"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.size = Vector2(26,26)

func set_muted(value: bool) -> void:
	sound.icon = MUTE if value else SOUND
	sound.accessibility_name = "开启声音" if value else "关闭声音"

func layout(height: float) -> void:
	size = Vector2(215,height)
	lower_inset = (get_parent().size.y-position.y)/scale.y-height
	action.position = Vector2(19,roundf(height)-74)
	atlas.position = Vector2(7,roundf(height)-118)
	locate.position = Vector2(182,roundf(height)-118)
	queue_redraw()

func update_chapter(index: int, name_text: String, done: int, total: int, bottom: float) -> void:
	title = name_text
	status = "敬请期待" if total == 0 else "%02d / %02d" % [done,total]
	action.chapter = index
	action.queue_redraw()
	bottom_color = Color("b3c98b")
	for band in [[-141,"f1e1bd"],[-170,"99c8c7"],[-505,"8eb7bd"],[-890,"dfd9ed"],[-1020,"d5d5ea"],[-1160,"cbd2e7"],[-1320,"c1cde4"]]:
		if bottom < band[0]:
			bottom_color = Color(band[1])
	queue_redraw()

func lock(value: bool, intro: bool) -> void:
	blocked = value
	opening = intro
	for button in [gear,sound,locate,atlas,action]:
		button.disabled = blocked or opening
		button.mouse_filter = MOUSE_FILTER_IGNORE if opening or button == action else MOUSE_FILTER_STOP
	action.held = false
	queue_redraw()

func tick(delta: float, dragging: bool, elapsed: float) -> void:
	delay = 0.35 if dragging else maxf(0,delay-delta)
	var hiding := delay > 0
	var last_fade := fade
	fade = move_toward(fade,1.0 if hiding else 0.0,delta*(8 if hiding else 5))
	modulate.a = smoothstep(0.77,1.5,elapsed)
	action.modulate.a = 1.0-smoothstep(0,1,fade)
	action.disabled = blocked or opening or hiding or fade > 0.28
	action.tick(delta)
	if fade != last_fade:
		queue_redraw()

func _draw() -> void:
	if not opening:
		draw_texture(TITLE,Vector2(46,8))
	var ink := Color(INKS[action.chapter])
	draw_rect(Rect2(45,56,125,19),ink)
	draw_rect(Rect2(44,58,127,15),ink)
	draw_rect(Rect2(45,57,125,16),Color("fff9e6"))
	draw_rect(Rect2(49,60,3,10),Color(TRIM[action.chapter]))
	draw_string(UI.DISPLAY_FONT,Vector2(53,69),title+"  "+status,HORIZONTAL_ALIGNMENT_CENTER,114,12,ink)
	for y in 81:
		var color := bottom_color
		color.a = action.modulate.a*smoothstep(0,39,y)
		draw_rect(Rect2(-position.x/scale.x,size.y-80+y,get_parent().size.x/scale.x,1.1 if y < 80 else lower_inset),color)
	if not notice.is_empty():
		var middle := roundf(size.y/2)
		draw_style_box(UI.THEME.get_stylebox("panel","PanelContainer"),Rect2(9,middle-14,197,28))
		draw_string(UI.DISPLAY_FONT,Vector2(9,middle+4),notice,HORIZONTAL_ALIGNMENT_CENTER,197,12,UI.INK)


func _draw_book() -> void:
	var ink := Color("694b37")
	atlas.draw_set_transform(Vector2(0,1 if atlas.button_pressed else 0))
	for spec in [[2,4,22,19,ink],[3,3,20,21,ink],[4,4,18,19,Color("b77544")],
			[4,18,18,4,Color("e6b880")],[6,19,16,2,Color("fff0c6")],[4,4,18,14,Color("f4ca82")],
			[6,4,1,14,Color("b07d51")],[8,6,12,10,Color("ffeac1")],[15,17,3,6,Color("ba5340")]]:
		atlas.draw_rect(Rect2(spec[0],spec[1],spec[2],spec[3]),spec[4])
	for i in 6:
		atlas.draw_rect(Rect2(10+i,8+i,8-i,1),Color("658864"))
	if unseen:
		for y in 7:
			var w: int = [1,2,3,5,3,2,1][y]
			atlas.draw_rect(Rect2(21-w,1+y,w*2,1),Color("fff7db"))
			atlas.draw_rect(Rect2(22-w,1+y,w*2-1,1),Color("ef9545"))
