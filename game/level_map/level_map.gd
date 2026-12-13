extends Control

signal level_selected(index: int)
signal back_requested

const UI = preload("res://ui_pixel/components/pixel_ui.gd")
const Marker = preload("level_marker.gd")
const Forest = preload("ambient/forest.gd")
const Ocean = preload("ambient/ocean.gd")
const SkyMotion = preload("ambient/sky.gd")
const TERRAIN = preload("assets/terrain.png")
const PROPS = preload("assets/props.png")
const HILLS = preload("assets/hills.png")
const SEA = preload("res://themes/ocean.png")
const AIR = preload("res://themes/sky.png")
const PANEL = preload("res://ui_pixel/assets/skins/panel.png")
const CHAPTERS = [preload("chapters/forest.tres"),preload("chapters/ocean.tres"),preload("chapters/sky.tres")]
const VIEW = Vector2(215,410)
const MOUSE := -10

var panel := StyleBoxTexture.new()
var camera := preload("map_camera.gd").new()
var progress := preload("map_progress.gd").new()
var hero := preload("mascot.gd").new()
var points := PackedVector2Array()
var markers: Array[Button] = []
var back := Button.new()
var locate := Button.new()
var stage := Control.new()
var chapter := 0
var message := ""
var remaining := 0.0
var clock := 0.0
var locked := false
var scale_factor := 1.0
var origin := Vector2.ZERO

func _ready() -> void:
	panel.texture = PANEL
	panel.set_texture_margin_all(10)
	stage.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(stage)
	for section in CHAPTERS:
		points.append_array(section.points)
	for i in points.size():
		var marker := Marker.new()
		stage.add_child(marker)
		markers.append(marker)
		marker.pressed.connect(_choose.bind(i))
		marker.focus_entered.connect(_focus.bind(i))
	for button in [back,locate]:
		stage.add_child(button)
		button.flat = true
		for state in ["normal","pressed","hover","focus","disabled","hover_pressed"]:
			button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		button.add_theme_color_override("font_color", UI.INK)
		button.add_theme_color_override("font_hover_color", UI.GREEN)
		button.add_theme_color_override("font_pressed_color", UI.GREEN)
		button.size = Vector2(24,24)
		button.add_theme_font_size_override("font_size",12)
		UI.display_font(button)
	back.position = Vector2(8,9)
	back.icon = UI.texture("icons/back.png")
	back.expand_icon = true
	back.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	back.add_theme_constant_override("icon_max_width",16)
	back.accessibility_name = "返回主菜单"
	back.pressed.connect(func(): back_requested.emit())
	locate.position = Vector2(169,9)
	locate.size = Vector2(34,24)
	locate.text = "定位"
	locate.accessibility_name = "定位当前关卡"
	locate.pressed.connect(_locate)
	resized.connect(_place)
	visibility_changed.connect(_sync_activity)
	_sync_activity()

func _sync_activity() -> void:
	camera.pointer = -1
	set_process(is_visible_in_tree() and not locked)

func block_input(value: bool) -> void:
	locked = value
	back.disabled = value
	locate.disabled = value
	_sync_activity()

func set_progress(nodes: Array, current_id: String, animate := false, preserve := false) -> void:
	progress.refresh(CHAPTERS,nodes,current_id)
	for i in points.size():
		markers[i].configure(i,progress.slots[i],i == progress.active)
	hero.follow(points,progress.active,animate)
	message = ""
	if not preserve:
		camera.locate(points[progress.active])
	_place()

func _focus(i: int) -> void:
	if markers[i].position.y < 60 or markers[i].position.y > 360:
		camera.locate(points[i])
		_place()

func _locate() -> void:
	camera.locate(points[progress.active])
	_place()

func _place() -> void:
	if progress.slots.is_empty() or size.x <= 0 or size.y <= 0:
		return
	scale_factor = minf(size.x/VIEW.x, size.y/VIEW.y)
	origin = ((size-VIEW*scale_factor)*0.5).round()
	stage.position = origin
	stage.scale = Vector2.ONE*scale_factor
	chapter = 2 if camera.offset <= -1130 else (1 if camera.offset <= -395 else 0)
	for i in markers.size():
		var pos := points[i] - Vector2(0,roundf(camera.offset))
		markers[i].position = pos - Vector2(15,15)
		markers[i].visible = pos.y >= 64 and pos.y <= 406
		markers[i].modulate.a = clampf((pos.y-53)/34,0,1)
	queue_redraw()

func _choose(i: int) -> void:
	if locked or not is_visible_in_tree() or not markers[i].visible:
		return
	var node: Dictionary = progress.slots[i]
	if node.get("unlocked",false):
		level_selected.emit(node.index)
		return
	message = CHAPTERS[i/10].title + " · 敬请期待" if node.is_empty() else "请先完成前面的关卡"
	remaining = 1.6
	queue_redraw()

func _pointer(id: int, pos: Vector2, pressed: bool, cancelled: bool) -> void:
	if pressed:
		camera.begin(id,pos)
	elif camera.pointer == id:
		camera.motion(id,pos)
		camera.pointer = -1
		_place()
		if not cancelled and not camera.dragged:
			for i in markers.size():
				if markers[i].visible and markers[i].get_rect().has_point(pos):
					_choose(i)
					return

func _gui_input(event: InputEvent) -> void:
	if locked or progress.slots.is_empty() or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_pointer(MOUSE,(event.position-origin)/scale_factor,event.pressed,event.canceled)
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			camera.move_to(camera.offset + (-38 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 38))
			_place()
	elif event is InputEventScreenTouch:
		_pointer(event.index,(event.position-origin)/scale_factor,event.pressed,event.canceled)
	elif event is InputEventMouseMotion or event is InputEventScreenDrag:
		var id: int = MOUSE if event is InputEventMouseMotion else event.index
		if id == camera.pointer:
			camera.motion(id,(event.position-origin)/scale_factor)
			_place()
	else:
		return
	accept_event()

func _process(delta: float) -> void:
	clock = fposmod(clock + delta,40)
	hero.elapsed = minf(1,hero.elapsed+delta/0.85)
	remaining -= delta
	if remaining <= 0:
		message = ""
	queue_redraw()

func in_view(y: float, pad: float) -> bool:
	return y >= camera.offset+42-pad and y <= camera.offset+410+pad

func prop(id: int, x: float, y: float) -> void:
	if in_view(y,38):
		draw_texture_rect_region(PROPS,Rect2(roundf(x)-53,roundf(y)-38,106,64),
			Rect2(id%2*106,id/2*64,106,64))

func bar(x: float, y: float, w: int, h: int, rgb: String, alpha := 1.0) -> void:
	if in_view(y,h):
		draw_rect(Rect2(roundf(x),roundf(y),w,h),Color(Color(rgb),alpha))

func _draw() -> void:
	if progress.slots.is_empty():
		return
	var top := roundf(camera.offset)
	var phase := clock * TAU / 10
	draw_rect(Rect2(Vector2.ZERO,size),Color("faf3dd"))
	var zoom := Vector2.ONE*scale_factor
	draw_set_transform(origin-Vector2(0,top)*scale_factor,0,zoom)
	draw_rect(Rect2(0,top,215,410),Color("b3c98b"))
	draw_texture(TERRAIN,Vector2(0,-1750))
	if top > -570:
		Forest.paint(self,clock)
	if top < -145 and top > -1300:
		Ocean.paint(self,clock,phase)
	if top < -502:
		SkyMotion.paint(self,phase)
	draw_set_transform(origin,0,zoom)
	if origin.y > 0:
		draw_rect(Rect2(-1,-origin.y/scale_factor-1,217,origin.y/scale_factor+1),Color("faf3dd"))
		draw_rect(Rect2(-1,410,217,origin.y/scale_factor+2),Color("faf3dd"))
	_horizon(top,phase)
	hero.paint(self,top)
	_header()

func _horizon(top: float, phase: float) -> void:
	var sea := clampf((-top-225)/100,0,1)
	var air := clampf((-top-951)/104,0,1)
	if sea < 1:
		_backdrop(HILLS,1.0,1.0-sea)
		var x := 88+roundi(27*sin(phase/4))
		draw_texture_rect_region(PROPS,Rect2(x-53,21,106,64),Rect2(106,320,106,64))
	if sea > 0 and air < 1:
		_backdrop(SEA,sea,sea*(1.0-air))
		draw_rect(Rect2(0,49,134,32),Color(Color("c5dfe0"),sea))
		for x in [27,104]:
			var y := 64 if x == 27 else 76
			var pos := Vector2(x+roundi(10*sin(phase+x))-53,y-38)
			draw_texture_rect_region(PROPS,Rect2(pos,Vector2(106,64)),Rect2(106,320,106,64),Color(1,1,1,sea))
	if air > 0:
		var blue := Color("b8cbe2")
		draw_rect(Rect2(0,0,215,82),Color(blue,air))
		for j in 15:
			draw_rect(Rect2(0,82+j*2,215,2),Color(blue,air*(1-j/15.0)))
		var x := 40+roundi(13*sin(phase))
		draw_texture_rect_region(PROPS,Rect2(x-53,28,106,64),Rect2(106,320,106,64),Color(1,1,1,air))
		var isle := Vector2(152+roundi(4*sin(phase)),50+roundi(3*sin(phase*2)))
		draw_texture_rect_region(AIR,Rect2(isle,Vector2(47,41)),Rect2(168,55,47,41),Color(1,1,1,air))

func _backdrop(image: Texture2D, opacity: float, edge: float) -> void:
	var horizon := Rect2(0,0,215,82)
	draw_texture_rect_region(image,horizon,horizon,Color(1,1,1,opacity))
	for i in 15:
		var r := Rect2(0,82+i*2,215,2)
		draw_texture_rect_region(image,r,r,Color(1,1,1,edge*(1-i/15.0)))

func _header() -> void:
	draw_style_box(panel,Rect2(6,5,203,33))
	draw_string(UI.DISPLAY_FONT,Vector2(34,25),CHAPTERS[chapter].title,HORIZONTAL_ALIGNMENT_CENTER,58,12,UI.INK)
	var status := "敬请期待"
	if progress.totals[chapter] > 0:
		status = "%02d / %02d" % [progress.counts[chapter],progress.totals[chapter]]
	draw_string(UI.DISPLAY_FONT,Vector2(102,25),status,HORIZONTAL_ALIGNMENT_CENTER,66,12,UI.INK)
	if not message.is_empty():
		draw_style_box(panel,Rect2(26,42,163,21))
		draw_string(UI.DISPLAY_FONT,Vector2(26,56),message,HORIZONTAL_ALIGNMENT_CENTER,163,12,UI.INK)
