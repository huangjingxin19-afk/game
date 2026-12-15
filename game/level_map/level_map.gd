extends Control

signal intro_started
signal intro_skipped
signal chapter_changed(index: int, dragged: bool)
signal sound_cue(cue: StringName)
signal branch_selected(index: int)
const BranchArt = preload("branch_art.gd")
var branches := [-1,-1,-1,-1,-1,-1]
var branch_cues := {}
var branch_focus := preload("branch_focus.gd").new()

func focus_unlock(labels: Dictionary) -> void:
	locating = false
	branch_focus.begin(self,labels)


func announce_branches(number: int) -> void:
	for i in BranchArt.ANCHORS.size():
		if BranchArt.ANCHORS[i] == number:
			branch_cues[i] = 3.0

func _advance_branch_cues(delta: float) -> void:
	for i in branch_cues.keys():
		var y: float = points[BranchArt.ANCHORS[i]-1].y + BranchArt.OFFSET[i].y - roundf(camera.offset) - header_end
		if y < 24 or y > stage.size.y - 18 or camera.dragged and camera.pointer != -1:
			continue
		branch_cues[i] -= delta
		if branch_cues[i] <= 0:
			branch_cues.erase(i)
			queue_redraw()

signal level_selected(index: int)
signal start_requested
signal settings_requested
signal sound_requested

const Marker = preload("level_marker.gd")
const Forest = preload("ambient/forest.gd")
const Ocean = preload("ambient/ocean.gd")
const SkyMotion = preload("ambient/sky.gd")
const TERRAIN = preload("assets/terrain.png")
const PROPS = preload("assets/props.png")
const CHAPTERS = [preload("chapters/forest.tres"),preload("chapters/ocean.tres"),preload("chapters/sky.tres")]
const WIDTH := 215.0
const HEADER := 77.0
const MOUSE := -10

var camera := preload("map_camera.gd").new()
var progress := preload("map_progress.gd").new()
var hero := preload("mascot.gd").new()
var points := PackedVector2Array()
var markers: Array[Button] = []
var stage := Control.new()
var hud := preload("home/home_hud.gd").new()
var intro := preload("home/home_intro.gd").new()
var motion_enabled := true
var locating := false
var locate_start := 0.0
var locate_time := 0.0
var insets := Vector4.ZERO
var view_height := 410.0
var footer_height := 76.0
var header_end := HEADER
var chapter := 0
var message := ""
var remaining := 0.0
var clock := 0.0
var locked := false
var scale_factor := 1.0
var origin := Vector2.ZERO

func _ready() -> void:
	stage.mouse_filter = MOUSE_FILTER_IGNORE
	stage.clip_contents = true
	stage.draw.connect(_draw_hero)
	add_child(stage)
	add_child(hud)
	add_child(intro)
	hud.gear.pressed.connect(settings_requested.emit)
	hud.sound.pressed.connect(sound_requested.emit)
	hud.action.pressed.connect(start_requested.emit)
	hud.locate.pressed.connect(_locate)
	for section in CHAPTERS:
		points.append_array(section.points)
	for i in points.size():
		var marker := Marker.new()
		stage.add_child(marker)
		markers.append(marker)
		marker.pressed.connect(_choose.bind(i))
		marker.focus_entered.connect(_focus.bind(i))
	stage.add_child(branch_focus)
	resized.connect(_resize_map)
	_resize_map()
	visibility_changed.connect(_sync_activity)
	_sync_activity()

func _sync_activity() -> void:
	camera.pointer = -1
	locating = false
	hud.hold(null)
	set_process(is_visible_in_tree() and not locked)

func block_input(value: bool) -> void:
	locked = value
	hud.lock(value,intro.visible)
	_sync_activity()

func play_intro() -> void:
	if progress.active >= 0 and not points.is_empty():
		camera.locate(points[progress.active])
		_place()
	intro_started.emit()
	stage.queue_redraw()
	intro.advance(0)
	hud.lock(locked,true)
	hud.tick(0,false,0)

func skip_intro() -> void:
	if intro.visible:
		intro_skipped.emit()
	intro.advance(intro.DURATION)
	stage.queue_redraw()
	hud.lock(locked,false)
	hud.tick(0,false,intro.DURATION)

func notify(text: String) -> void:
	message = text
	remaining = 2.2
	hud.notice = text
	hud.queue_redraw()

func set_progress(nodes: Array, current_id: String, animate := false, preserve := false) -> void:
	locating = false
	branch_focus.hide()
	progress.refresh(CHAPTERS,nodes,current_id)
	for i in points.size():
		markers[i].configure(i,progress.slots[i],i == progress.active)
	hero.follow(points,progress.active,animate)
	message = ""
	hud.notice = ""
	hud.fade = 0
	hud.delay = 0
	hud.tick(0,false,intro.elapsed)
	if not preserve:
		camera.locate(points[progress.active])
	_place()

func _focus(i: int) -> void:
	if markers[i].position.y < 0 or markers[i].position.y + 30 > stage.size.y:
		camera.locate(points[i])
		_place()

func _locate() -> void:
	branch_focus.hide()
	sound_cue.emit(&"ui_locate")
	camera.dragged = false
	locate_start = camera.offset
	locate_time = 0.0
	locating = true
	if not motion_enabled:
		_move_home(1.0)


func _move_home(delta: float) -> void:
	locate_time = minf(1, locate_time + delta / 0.45)
	var target := clampf(points[progress.active].y-camera.center,camera.top,camera.bottom)
	camera.move_to(lerpf(locate_start,target,smoothstep(0,1,locate_time)))
	_place()
	if locate_time >= 1:
		locating = false
		markers[progress.active].highlight()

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
	hud.layout((size.y-insets.y-insets.w)/hud_scale)
	intro.size = size
	intro.target = hud.position + Vector2(107,31)*hud_scale
	intro.zoom = hud_scale
	footer_height = ceilf((insets.w+76*hud_scale)/scale_factor)
	stage.size = Vector2(WIDTH,maxf(1,view_height-header_end-footer_height))
	locating = false
	hud.hold(null)
	branch_focus.hide()
	camera.resize(view_height,header_end,footer_height)
	camera.top = minf(camera.top,points[-1].y-camera.center)
	_place()

func _place() -> void:
	if progress.slots.is_empty():
		return
	var top := roundf(camera.offset)
	intro.landing = origin + (points[progress.active] + hero.FOOT - Vector2(0,top+header_end))*scale_factor
	var focus := top + camera.center
	var previous := chapter
	chapter = 2 if focus < -890 + (10 if chapter == 2 else -10) else (1 if focus < -166 + (10 if chapter > 0 else -10) else 0)
	if chapter != previous and is_visible_in_tree():
		chapter_changed.emit(chapter, camera.dragged)
	hud.update_chapter(chapter,CHAPTERS[chapter].title,progress.counts[chapter],progress.totals[chapter],top+view_height)
	for i in markers.size():
		var pos := points[i] - Vector2(0,top+header_end)
		markers[i].position = pos - Vector2(15,15)
		var distance := minf(pos.y,stage.size.y-pos.y)
		markers[i].modulate.a = smoothstep(2,19,distance)
		markers[i].visible = distance > 2
	stage.queue_redraw()
	hud.queue_redraw()
	queue_redraw()

func _choose(i: int) -> void:
	if locked or intro.visible or not is_visible_in_tree() or not markers[i].visible or markers[i].modulate.a < 0.5:
		return
	var node: Dictionary = progress.slots[i]
	if node.get("unlocked",false):
		level_selected.emit(node.index)
		return
	sound_cue.emit(&"ui_coming" if node.is_empty() else &"ui_locked")
	notify(CHAPTERS[i/10].title + " · 敬请期待" if node.is_empty() else "请先完成前面的关卡")

func _footer_at(pos: Vector2) -> Button:
	for button in [hud.action, hud.atlas, hud.locate]:
		if not button.disabled and button.get_global_rect().has_point(stage.get_global_transform()*pos):
			return button
	return null

func _pointer(id: int, pos: Vector2, pressed: bool, cancelled: bool) -> void:
	if pressed:
		if camera.pointer != -1:
			return
		var button := _footer_at(pos)
		if not button:
			locating = false
		camera.begin(id,pos)
		hud.hold(button)
	elif camera.pointer == id:
		camera.motion(id,pos)
		camera.pointer = -1
		var button: Button = hud.held
		hud.hold(null)
		_place()
		if cancelled or camera.dragged:
			branch_focus.hide()
			return
		if button:
			if _footer_at(pos) == button:
				button.pressed.emit()
			return
		if Rect2(Vector2.ZERO,stage.size).has_point(pos):
			if branch_focus.visible:
				for i in branch_focus.labels_at:
					if branch_focus.labels_at[i].has_point(pos):
						branch_selected.emit(i)
						return
			for i in branches.size():
				var center: Vector2 = markers[BranchArt.ANCHORS[i]-1].position+Vector2(15,15)+BranchArt.OFFSET[i]
				if BranchArt.visible_at(self,center.y) and BranchArt.HIT.has_point(pos-center):
					branch_selected.emit(i)
					return
			for i in markers.size():
				if markers[i].visible and markers[i].get_rect().has_point(pos):
					_choose(i)
					return

func _gui_input(event: InputEvent) -> void:
	if locked or progress.slots.is_empty() or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if intro.visible:
		if event is InputEventScreenTouch or event is InputEventMouseButton:
			if event.pressed:
				skip_intro()
		accept_event()
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_pointer(MOUSE,(event.position-origin)/scale_factor,event.pressed,event.canceled)
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			branch_focus.hide()
			locating = false
			hud.delay = 0.35
			camera.move_to(camera.offset + (-38 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 38))
			_place()
	elif event is InputEventScreenTouch:
		_pointer(event.index,(event.position-origin)/scale_factor,event.pressed,event.canceled)
	elif event is InputEventMouseMotion or event is InputEventScreenDrag:
		var id: int = MOUSE if event is InputEventMouseMotion else event.index
		if id == camera.pointer:
			camera.motion(id,(event.position-origin)/scale_factor)
			if camera.dragged:
				branch_focus.hide()
				locating = false
				hud.hold(null)
				hud.delay = 0.35
			_place()
	else:
		return
	accept_event()

func _process(delta: float) -> void:
	if intro.visible:
		intro.advance(intro.elapsed+delta)
		if not intro.visible:
			skip_intro()
	hud.tick(delta,camera.pointer != -1 and camera.dragged,intro.elapsed)
	var clearance := lerpf(footer_height,ceilf(insets.w/scale_factor),smoothstep(0,1,hud.fade))
	var available := maxf(1,view_height-header_end-clearance)
	if not is_equal_approx(stage.size.y,available):
		stage.size.y = available
		_place()
	if branch_focus.visible:
		branch_focus.advance(self,delta)
	elif locating:
		_move_home(delta)
	if not progress.slots.is_empty():
		hud.tick_icons(delta,motion_enabled,not markers[progress.active].visible)
		if not intro.visible and not branch_cues.is_empty():
			_advance_branch_cues(delta)
	if motion_enabled:
		clock = fposmod(clock + delta*0.6,40)
		queue_redraw()
	if hero.elapsed < 1.0:
		var previous := hero.elapsed
		hero.elapsed = minf(1,hero.elapsed+delta/0.85)
		if hero.elapsed == 1.0:
			var first: bool = progress.slots[progress.active].get("chapter_number", 0) == 1
			sound_cue.emit(&"chapter_unlock" if first else &"ui_unlock")
		elif previous < 0.4 and hero.elapsed >= 0.4:
			sound_cue.emit(&"map_step")
		stage.queue_redraw()
	if not intro.visible:
		remaining = maxf(0,remaining-delta)
	if remaining <= 0 and not message.is_empty():
		message = ""
		hud.notice = ""
		hud.queue_redraw()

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
	for i in branches.size():
		BranchArt.paint(self,i,branches[i])
	draw_set_transform(Vector2.ZERO)
	_draw_companions(top,phase)


func _draw_companions(top: float, phase: float) -> void:
	# Match the world landmarks. The figures share the map transform and never capture input.
	var spots := [
		[2,1,Vector2(36,305)], [7,3,Vector2(83,24)],
		[9,2,Vector2(26,-592)], [20,3,Vector2(46,-1037)],
		[26,1,Vector2(172,-1398)]
	]
	for spot in spots:
		var foot: Vector2 = spot[2]
		if not in_view(foot.y,24) or not progress.slots[spot[0]].get("unlocked",false):
			continue
		if foot.y < -900:
			foot.y += roundf(2*sin(phase+foot.x))
			draw_set_transform(Vector2(0,-top)*scale_factor,0,Vector2.ONE*scale_factor)
			prop(4,foot.x,foot.y+5)
		hero.Friend.paint(self,spot[1],Vector2(foot.x,foot.y-top)*scale_factor,scale_factor,1.0,true)

func _draw_hero() -> void:
	if not intro.visible:
		hero.paint(stage,roundf(camera.offset)+header_end)
