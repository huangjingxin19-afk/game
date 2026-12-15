extends Control

const UI = preload("res://ui_pixel/components/pixel_ui.gd")
const TITLE = preload("../assets/home/title.png")
const SOUND = preload("../assets/home/sound.png")
const MUTE = preload("../assets/home/mute.png")
const INKS = ["43583d","2e5969","5e527c"]
const TRIM = ["7ba565","65a5b1","9889b6"]
const Opening = preload("home_intro.gd")
const Action = preload("home_action.gd")
var action := Action.new()
var gear := Button.new()
var sound := Button.new()
var locate := Button.new()
var atlas := Button.new()
var unseen := false
var held: Button
var bounced := false
var hop := 0.0
var sparkle := 0.0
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
	_icon(locate,null,"定位当前关卡")
	_icon(atlas,null,"折纸图鉴")
	for button in [atlas, locate]:
		button.size = Vector2(38,44)
		button.mouse_filter = MOUSE_FILTER_IGNORE
		button.draw.connect(_draw_shortcut.bind(button))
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
	action.position = Vector2(45,roundf(height)-65)
	atlas.position = Vector2(5,roundf(height)-63)
	locate.position = Vector2(172,roundf(height)-63)
	queue_redraw()

func update_chapter(index: int, name_text: String, done: int, total: int, bottom: float) -> void:
	title = name_text
	status = "敬请期待" if total == 0 else "%02d / %02d" % [done,total]
	if action.chapter != index:
		atlas.queue_redraw()
		locate.queue_redraw()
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
		button.mouse_filter = MOUSE_FILTER_IGNORE if opening or button in [action,atlas,locate] else MOUSE_FILTER_STOP
	hold(null)
	queue_redraw()

func tick(delta: float, dragging: bool, elapsed: float) -> void:
	delay = 0.35 if dragging else maxf(0,delay-delta)
	var hiding := delay > 0
	var last_fade := fade
	fade = move_toward(fade,1.0 if hiding else 0.0,delta*(8 if hiding else 5))
	modulate.a = smoothstep(Opening.REVEAL,Opening.DURATION,elapsed)
	action.modulate.a = 1.0-smoothstep(0,1,fade)
	action.disabled = blocked or opening or hiding or fade > 0.28
	for button in [atlas,locate]:
		button.modulate.a = action.modulate.a
		button.disabled = action.disabled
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


func hold(button: Button) -> void:
	if held == button:
		return
	if held:
		held.queue_redraw()
	held = button
	action.held = held == action
	if held:
		held.queue_redraw()


func tick_icons(delta: float, motion: bool, away: bool) -> void:
	if not away or not motion:
		if hop > 0:
			locate.queue_redraw()
		bounced = false
		hop = 0
	if motion and away and not bounced and fade == 0 and delay == 0:
		bounced = true
		hop = 0.42
	if hop > 0:
		hop = maxf(0,hop-delta)
		locate.queue_redraw()
	var lit := sparkle > 2.2
	sparkle = fposmod(sparkle+delta,2.5) if unseen and motion else 0.0
	if lit != (sparkle > 2.2):
		atlas.queue_redraw()


func _sea_shortcut(button: Button, ink: Color) -> void:
	# A folded paper hull with a little life ring over the nameplate.
	var foam := Color("fff9eb")
	var rim := Color("95bfc0")
	var stripe := Color("e5845c")
	for row in 18:
		var inset := maxi(0, int((row-8)/2))
		button.draw_rect(Rect2(inset,25+row,38-2*inset,1),ink)
		if row == 0 or row == 17:
			continue
		button.draw_rect(Rect2(inset+1,25+row,36-2*inset,1),rim)
		if row < 15:
			var fold := 2+int((14-row)/3)
			button.draw_rect(Rect2(fold,25+row,38-2*fold,1),foam)
	for ring in [[16,ink],[15,foam],[12,ink],[11,Color("d7edeb")]]:
		button.draw_circle(Vector2(19,16),ring[0],ring[1])
	for side in [-1,1]:
		button.draw_rect(Rect2(16,14*side+16-int(side>0),6,2),stripe)
		button.draw_rect(Rect2(14*side+19-int(side>0),13,2,6),stripe)
	# Let the label overlap the lower arc.
	button.draw_rect(Rect2(4,26,30,13),foam)
	button.draw_rect(Rect2(7,40,24,1),Color("d7edeb"))


func _draw_shortcut(button: Button) -> void:
	var down := int(held == button or button.button_pressed)
	var theme_id := action.chapter
	var ink := Color(["76543f","39545b","665977"][theme_id])
	var face := Color("fae5c2" if theme_id == 0 else "fff7f4")
	var origin := Vector2(0,down)
	button.draw_set_transform(origin)
	if theme_id == 1:
		_sea_shortcut(button, ink)
	else:
		var shadow := Color("bf906a" if theme_id == 0 else "c6bada")
		for layer in [[0,2,38,41,ink],[1,3,36,39,shadow],[2,4,34,36,ink],[3,5,32,34,face]]:
			var box := Rect2(layer[0],layer[1],layer[2],layer[3])
			var corner := 4 if theme_id==2 else 2
			button.draw_rect(box.grow_individual(-corner,0,-corner,0),layer[4])
			button.draw_rect(box.grow_individual(0,-corner,0,-corner),layer[4])
	match theme_id:
		0:
			for i in 4:
				button.draw_rect(Rect2(2+i,2+i,5,2),Color("55704a"))
				button.draw_rect(Rect2(3+i,2+i,3,1),Color("98b872"))
		2:
			for x in [10,19,28]:
				var center := Vector2(x,6 if x==19 else 7)
				button.draw_circle(center,6,ink)
				button.draw_circle(center+Vector2.DOWN,5,face)
			button.draw_rect(Rect2(6,6,26,8),face)
	if button == atlas:
		if theme_id == 1:
			UI.draw_book(button,unseen,Vector2(9,5+down),0.8)
		else:
			UI.draw_book(button,unseen,Vector2(6,1+down))
		button.draw_set_transform(origin)
		if unseen and sparkle>2.2:
			var star := Vector2(26,8) if theme_id == 1 else Vector2(28,4)
			button.draw_rect(Rect2(star-Vector2(2,0),Vector2(5,1)),Color("fffbee"))
			button.draw_rect(Rect2(star-Vector2(0,2),Vector2(1,5)),Color("fffbee"))
	else:
		var pin := origin-Vector2(0,roundf(3*sin(PI*hop/0.42)))
		if theme_id == 1:
			button.draw_set_transform(pin+Vector2(3,4),0,Vector2.ONE*0.85)
		else:
			button.draw_set_transform(pin)
		for i in 7:
			button.draw_rect(Rect2(12+i,18+i,14-i*2,1),ink)
			if i < 5:
				button.draw_rect(Rect2(14+i,18+i,10-i*2,1),Color("df8157"))
		button.draw_circle(Vector2(19,13),9,ink)
		button.draw_circle(Vector2(19,13),8,Color("df8157"))
		button.draw_rect(Rect2(13,7,12,12),ink)
		button.draw_rect(Rect2(14,8,10,10),Color("a5d6b7"))
		button.draw_rect(Rect2(15,9,3,1),Color("ffffdb"))
		for x in [16,21]:
			button.draw_rect(Rect2(x,12,1,2),UI.INK)
		button.draw_rect(Rect2(18,15,2,1),UI.INK)
		button.draw_set_transform(origin)
	button.draw_string(UI.DISPLAY_FONT,Vector2(0,37),"图鉴" if button==atlas else "定位",HORIZONTAL_ALIGNMENT_CENTER,38,12,Color(INKS[theme_id]))
	button.draw_set_transform(Vector2.ZERO)
