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
const PANEL = preload("res://ui_pixel/assets/skins/panel.png")
const CHAPTERS = [preload("chapters/forest.tres"),preload("chapters/ocean.tres"),preload("chapters/sky.tres")]
const WIDTH := 215.0
const HEADER := 39.0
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
var hud := Control.new()
var insets := Vector4.ZERO
var view_height := 410.0
var header_end := HEADER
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
	stage.clip_contents = true
	stage.draw.connect(_draw_hero)
	add_child(stage)
	hud.mouse_filter = MOUSE_FILTER_IGNORE
	hud.draw.connect(_header)
	add_child(hud)
	for section in CHAPTERS:
		points.append_array(section.points)
	for i in points.size():
		var marker := Marker.new()
		stage.add_child(marker)
		markers.append(marker)
		marker.pressed.connect(_choose.bind(i))
		marker.focus_entered.connect(_focus.bind(i))
	for button in [back,locate]:
		hud.add_child(button)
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
	resized.connect(_resize_map)
	_resize_map()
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
	if markers[i].position.y < 0 or markers[i].position.y + 30 > stage.size.y:
		camera.locate(points[i])
		_place()

func _locate() -> void:
	camera.locate(points[progress.active])
	_place()

func apply_insets(value: Vector4) -> void:
	insets = value
	_resize_map()

func _resize_map() -> void:
	if size.x <= 0 or size.y <= 0:
		return
	# The world fills the window. Only the HUD is inset from the display edges.
	scale_factor = size.x / WIDTH
	view_height = size.y / scale_factor
	var hud_scale := (size.x - insets.x - insets.z) / WIDTH
	hud.position = Vector2(insets.x,insets.y)
	hud.scale = Vector2.ONE * hud_scale
	header_end = ceilf((insets.y + HEADER * hud_scale) / scale_factor)
	origin = Vector2(0,header_end * scale_factor)
	stage.position = origin
	stage.scale = Vector2.ONE * scale_factor
	stage.size = Vector2(WIDTH,maxf(1,view_height-header_end))
	camera.resize(view_height,header_end,ceilf(insets.w / scale_factor))
	_place()

func _place() -> void:
	if progress.slots.is_empty():
		return
	var top := roundf(camera.offset)
	var focus := top + camera.center
	chapter = 2 if focus < -890 else (1 if focus < -166 else 0)
	for i in markers.size():
		var pos := points[i] - Vector2(0,top+header_end)
		markers[i].position = pos - Vector2(15,15)
		markers[i].visible = pos.y >= -18 and pos.y <= stage.size.y + 15
	stage.queue_redraw()
	hud.queue_redraw()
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
	hud.queue_redraw()

func _pointer(id: int, pos: Vector2, pressed: bool, cancelled: bool) -> void:
	if pressed:
		camera.begin(id,pos)
	elif camera.pointer == id:
		camera.motion(id,pos)
		camera.pointer = -1
		_place()
		if not cancelled and not camera.dragged and Rect2(Vector2.ZERO,stage.size).has_point(pos):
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
	if hero.elapsed < 1.0:
		hero.elapsed = minf(1,hero.elapsed+delta/0.85)
		stage.queue_redraw()
	remaining -= delta
	if remaining <= 0 and not message.is_empty():
		message = ""
		hud.queue_redraw()
	queue_redraw()

func in_view(y: float, pad: float) -> bool:
	return y >= camera.offset-pad and y <= camera.offset+view_height+pad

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
	var bottom := top + view_height
	var zoom := Vector2.ONE * scale_factor
	draw_set_transform(Vector2(0,-top)*scale_factor,0,zoom)
	draw_rect(Rect2(-1,top-1,WIDTH+2,ceilf(view_height)+2),Color("b3c98b"))
	if top < camera.WORLD_START:
		draw_rect(Rect2(0,top,WIDTH,camera.WORLD_START-top+1),Color("b8cbe2"))
	if bottom > -120:
		Forest.hills(self)
	draw_texture(TERRAIN,Vector2(0,camera.WORLD_START))
	if bottom > -120:
		Forest.paint(self,clock)
	if top < -145 and bottom > -890:
		Ocean.paint(self,clock,phase)
	if top < -870:
		SkyMotion.paint(self,phase)

func _draw_hero() -> void:
	hero.paint(stage,roundf(camera.offset)+header_end)

func _header() -> void:
	if progress.slots.is_empty():
		return
	hud.draw_style_box(panel,Rect2(6,5,203,33))
	hud.draw_string(UI.DISPLAY_FONT,Vector2(34,25),CHAPTERS[chapter].title,HORIZONTAL_ALIGNMENT_CENTER,58,12,UI.INK)
	var status := "敬请期待"
	if progress.totals[chapter] > 0:
		status = "%02d / %02d" % [progress.counts[chapter],progress.totals[chapter]]
	hud.draw_string(UI.DISPLAY_FONT,Vector2(102,25),status,HORIZONTAL_ALIGNMENT_CENTER,66,12,UI.INK)
	if not message.is_empty():
		hud.draw_style_box(panel,Rect2(26,42,163,21))
		hud.draw_string(UI.DISPLAY_FONT,Vector2(26,56),message,HORIZONTAL_ALIGNMENT_CENTER,163,12,UI.INK)
