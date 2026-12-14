extends ColorRect
signal closed
signal page_turned
const Index = preload("index.gd")
const UI = preload("res://ui_pixel/components/pixel_ui.gd")
const Stamp = preload("stamp.gd")
const Demo = preload("res://tutorial/tutorial_board.gd")
const Player = preload("res://tutorial/tutorial_player.gd")
const PAGE := Vector2(386,618)
const INK := Color("614936")
const PAPER := Color("fff5d9")
const TINT := [Color("c6d7a1"),Color("b6dce0"),Color("d9d3ed")]
const PIGMENT := [Color("54724a"),Color("396878"),Color("69578c")]
var index := Index.new()
var page := Control.new()
var content := Control.new()
var demo := Demo.new()
var book_fold := Control.new()
var safe := Vector4.ZERO
var guides: Dictionary
var tab := 0
var item := ""
var skin := []
var paused := false
var motion := true
var flip := 1.0
var caption: Label
var dots: Label
var pause_button: Button
var tabs: Array[Button] = []
var entries := {}
var variants := {}
var examples := {}


func _ready() -> void:
	color = Color("30253daf")
	mouse_filter = MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	texture_filter = TEXTURE_FILTER_NEAREST
	page.size = PAGE
	add_child(page)
	page.draw.connect(_paper)
	page.add_child(content)
	content.size = PAGE
	page.add_child(demo)
	demo.mouse_filter = MOUSE_FILTER_IGNORE
	demo.caption_changed.connect(_caption)
	page.add_child(book_fold)
	book_fold.mouse_filter = MOUSE_FILTER_IGNORE
	book_fold.draw.connect(_curl)
	resized.connect(_fit)
	hide()


func _fit() -> void:
	var room := size-Vector2(safe.x+safe.z,safe.y+safe.w)
	var ratio := minf(1.0,minf((room.x-18)/PAGE.x,(room.y-22)/PAGE.y))
	page.scale = Vector2.ONE*ratio
	page.position = (Vector2(safe.x,safe.y)+(room-PAGE*ratio)*0.5).round()


func _paper() -> void:
	for data in [[Rect2(0,6,386,614),"503a32"],[Rect2(2,4,382,611),"be8759"],
			[Rect2(4,3,378,608),"6e5039"],[Rect2(6,3,374,606),"e6c89d"],
			[Rect2(7,0,374,605),"76563d"],[Rect2(9,2,370,601),"fff5d9"],
			[Rect2(9,2,11,601),"ecd6ae"],[Rect2(21,4,2,596),"f4e1bc"]]:
		draw_page_rect(data[0],Color(data[1]))
	for i in 24:
		draw_page_rect(Rect2(14,13+i*25,2,11),Color("b58762"))
	for i in 7:
		draw_page_rect(Rect2(32+i*49,83,42,2),Color("d8bf98"))
	for i in 10:
		draw_page_rect(Rect2(378-2*i,583+i*2,2*i,2),Color("dec092"))
		draw_page_rect(Rect2(357,583+i*2,20-2*i,2),Color("f6da9b"))
	draw_page_rect(Rect2(40,0,26,45),Color("994e37"))
	draw_page_rect(Rect2(42,0,22,43),Color("ce7050"))
	for i in 6:
		draw_page_rect(Rect2(40+i*2,45+i*2,26-i*4,2),Color("ce7050"))
	_star(page,Vector2(53,29))


func draw_page_rect(rect: Rect2, tint: Color) -> void:
	page.draw_rect(rect,tint)


static func _star(node: Control, c: Vector2) -> void:
	for i in 7:
		var w: int = [1,2,3,7,3,2,1][i]
		node.draw_rect(Rect2(c.x-w,c.y-7+i*2,w*2,2),Color("ffdf78"))


func _curl() -> void:
	if flip >= 1.0:
		return
	var x := 376.0-roundf(350*flip)
	var w := roundf(22*sin(PI*flip))
	book_fold.draw_rect(Rect2(x,4,w,596),Color("90644030"))
	book_fold.draw_rect(Rect2(x,4,w*0.72,596),Color("f6dfb6"))
	book_fold.draw_rect(Rect2(x,4,2,596),PAPER)


func _process(delta: float) -> void:
	if not visible:
		return
	if flip < 1.0:
		flip = minf(1.0,flip+delta*5.5)
		book_fold.queue_redraw()
	if demo.visible and demo.player:
		var n := demo.player.clips.size()
		dots.text = "%d/%d"%[demo.player.current_step()+1,n] if n>1 else "循环演示"


func _reset(turn := true) -> void:
	demo.stop()
	for n in content.get_children():
		content.remove_child(n)
		n.queue_free()
	variants.clear()
	examples.clear()
	entries.clear()
	tabs.clear()
	if turn:
		page_turned.emit()
	flip = 0.0 if turn and motion else 1.0
	book_fold.queue_redraw()


func _place(node: Control,x: float,y: float,w: float,h: float) -> void:
	content.add_child(node)
	node.position = Vector2(x,y)
	node.size = Vector2(w,h)


func _label(text: String,x: int,y: int,w: int,h: int,sz:=16,tint:=INK,wrap:=false) -> Label:
	var l := Label.new()
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.add_theme_color_override("font_color",tint)
	l.add_theme_font_size_override("font_size",sz)
	UI.display_font(l)
	_place(l,x,y,w,h)
	l.text = text
	return l


func _button(text: String,rect: Rect2,callback: Callable,tint:=Color("fffaf0"),sz:=16) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = text
	UI.display_font(b)
	b.add_theme_font_size_override("font_size",sz)
	for mode in ["normal","hover","pressed","disabled","focus"]:
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(3)
		box.corner_detail = 1
		box.anti_aliasing = false
		box.border_color = Color("ba9864") if mode=="focus" else Color("926e51")
		box.set_border_width_all(2)
		box.bg_color = tint.darkened(0.08) if mode=="pressed" else tint
		box.draw_center = mode!="focus"
		if mode=="normal" or mode=="hover":
			box.border_width_bottom = 4
		b.add_theme_stylebox_override(mode,box)
		b.add_theme_color_override("font_"+("" if mode=="normal" else mode+"_")+"color",INK)
	b.pressed.connect(callback)
	_place(b,rect.position.x,rect.position.y,rect.size.x,rect.size.y)
	return b


func _icon(id: String,art: Resource,x: int,y: int,animate:=false) -> void:
	var icon := Stamp.new()
	icon.key = id
	icon.stage_art = art
	icon.animated = animate and motion
	_place(icon,x,y,68,60)


func open(level: Dictionary, animate: bool, current: Dictionary = {}, reason := "") -> void:
	motion = animate
	index.focus_level(level,current,reason)
	tab = 0
	if index.relevant.is_empty():
		for i in Index.ITEMS.size():
			if Index.ITEMS[i].any(func(k):return index.fresh(k)):
				tab = i
				break
	else:
		for i in Index.ITEMS.size():
			if index.relevant.front() in Index.ITEMS[i]:
				tab = i
	show()
	_fit()
	directory(tab,false)


func back() -> void:
	if item!="":
		directory(tab)
	else:
		dismiss()


func dismiss() -> void:
	_reset(false)
	hide()
	closed.emit()


func directory(section: int,turn:=true) -> void:
	_reset(turn)
	item = ""
	tab = section
	_label("折纸图鉴",74,13,246,40,26)
	_label("已收录  %02d / %02d"%[index.count(Index.SKINS.keys()),Index.SKINS.size()],80,50,232,23,15,UI.MUTED)
	_button("×",Rect2(319,20,44,44),dismiss,PAPER,22).accessibility_name = "关闭图鉴"
	for i in 3:
		var b := _button(Index.TABS[i],Rect2(34+i*111,99,105,44),directory.bind(i),TINT[i] if tab==i else Color("f7e7c4"))
		tabs.append(b)
		if i!=tab and Index.ITEMS[i].any(func(k):return index.fresh(k)):
			b.draw.connect(_star.bind(b,Vector2(96,7)))
	var list: Array = Index.ITEMS[section].duplicate()
	var priority := index.relevant.duplicate()
	priority.reverse()
	for key in priority:
		if key in list:
			list.erase(key)
			list.push_front(key)
	for i in list.size():
		var name_key: String = list[i]
		var choice := index.preferred(name_key)
		var locked := choice.is_empty()
		var x := 34+(i%3)*111
		var y := 164+floori(i/3.0)*131
		var here := name_key in index.relevant and not locked
		var fill := Color("efe2c8") if locked else (Color("ffe3a7") if here else Color("fffbec"))
		var b := _button("",Rect2(x,y,105,119),open_related.bind(name_key),fill)
		b.disabled = locked
		b.accessibility_name = "尚未遇到" if locked else name_key
		entries[name_key] = b
		_icon("" if locked else choice[0],Index.ART[0 if locked else choice[1]],x+18,y+11)
		_label("未发现" if locked else name_key,x+1,y+74,103,34,17,UI.MUTED if locked else INK)
		if here:
			_label("本关",x+3,y+3,36,17,12,Color("a35c30"))
		if index.fresh(name_key):
			b.draw.connect(_star.bind(b,Vector2(92,14)))
	_label("章节印章",36,428,326,26,16,UI.MUTED)
	for i in 3:
		var stamped := index.stamp(i)
		var badge := _label(Index.THEMES[i]+("  ✓" if stamped else "  ·"),44+i*106,466,94,36,17,PIGMENT[i] if stamped else Color("a59175"))
		badge.draw.connect(_seal.bind(badge,stamped,i))
	var related := index.relevant.filter(func(k): return not index.preferred(k).is_empty())
	if related.is_empty():
		_label("遇到新机关时，图鉴会自动收录",30,535,336,34,15,UI.MUTED)
	else:
		_label("本关",34,516,44,42,15,UI.MUTED)
		var columns := 4 if related.size()>6 else mini(related.size(),3)
		var width := floori(282.0/columns)
		for i in related.size():
			var key: String = related[i]
			var rect := Rect2(80+(i%columns)*width,516+floori(i/float(columns))*43,width-4,39)
			_button(key,rect,open_related.bind(key),Color("ffe3a7"),13 if columns==4 else 15)


func open_related(key: String) -> void:
	for i in Index.ITEMS.size():
		if key in Index.ITEMS[i]:
			tab = i
	detail(key,index.preferred(key),index.examples.get(key,""))


func _seal(badge: Control,stamped: bool,i: int) -> void:
	var color: Color = PIGMENT[i] if stamped else Color("d8bd97")
	badge.draw_rect(Rect2(1,0,92,36),color,false,2)
	if stamped:
		badge.draw_rect(Rect2(4,3,86,30),color,false,1)


func detail(key: String,choice: Array,example_id: String="") -> void:
	if choice.is_empty() or not index.unlocked(choice): return
	var id: String = choice[0] if example_id=="" else example_id
	var player := Player.new()
	if not guides.has(id) or not player.prepare(guides[id]):
		return
	_reset()
	item = key
	skin = choice
	index.viewed(id)
	var art: Resource = Index.ART[choice[1]]
	var tint: Color = TINT[choice[1]]
	_button("目录",Rect2(77,18,64,43),directory.bind(tab))
	_label(key,144,16,166,46,22)
	_button("×",Rect2(319,18,44,43),dismiss,PAPER,22).accessibility_name = "关闭图鉴"
	var skins: Array = Index.SKINS[key].filter(func(option): return option[2]!="")
	for i in skins.size():
		var option: Array = skins[i]
		var ok := index.unlocked(option)
		var w := floorf(327.0/skins.size())
		var title: String = ["森林遗迹","浅海浮台","云端秘境"][option[1]]+"  ·  "+("基础" if key in Index.ITEMS[0] else "机关") if skins.size()==1 else Index.THEMES[option[1]]
		var b := _button(title if ok else "未发现",Rect2(35+i*w,98,w-4,41),detail.bind(key,option),tint if option==choice else PAPER)
		b.disabled = not ok or option==choice
		variants[option[0]] = b
		if ok and skins.size()>1 and index.skin_fresh(option[0]): b.draw.connect(_star.bind(b,Vector2(w-15,10)))
	_icon(choice[0],art,32,150,true)
	_label(player.guide.note,108,145,250,80,16,INK,true)
	if skins.size()>1:
		_label(guides[choice[0]].title,29,209,78,24,14,PIGMENT[choice[1]])
	var bg := ColorRect.new()
	bg.color = tint.lerp(PAPER,0.55)
	_place(bg,34,240,326,186)
	demo.position = Vector2(40,242)
	demo.size = Vector2(314,182)
	caption = _label("",32,432,332,30,16)
	var choices := [[{"wave":"一档","gust":"二档","crab":"感应","wheel":"转动"}.get(choice[0],"示范"),choice[0]]]
	for extra in Index.EXTRAS.get(choice[0],[]):
		if index.visited.has(extra[2]): choices.append(extra)
	if choice[0]=="gust":
		var first = choices.pop_at(1)
		choices.push_front(first)
	if choices.size()>1:
		for i in choices.size():
			var w := floorf(327.0/choices.size())
			var b := _button(choices[i][0],Rect2(35+i*w,467,w-4,40),detail.bind(key,choice,choices[i][1]),tint if choices[i][1]==id else PAPER,15)
			examples[choices[i][1]] = b
			if not index.seen.has(choices[i][1]):
				b.draw.connect(_star.bind(b,Vector2(w-11,7)))
	else:
		_label("◆",74,464,246,38,16,PIGMENT[choice[1]])
	_button("重播",Rect2(36,515,92,41),restart)
	dots = _label("",130,515,132,41,16)
	if player.clips.size()>1:
		_button("‹",Rect2(130,515,40,41),skip_step.bind(-1)).accessibility_name = "上一步"
		_button("›",Rect2(222,515,40,41),skip_step.bind(1)).accessibility_name = "下一步"
	pause_button = _button("暂停",Rect2(266,515,92,41),toggle,tint)
	_button("‹ 上一个",Rect2(36,561,145,39),navigate.bind(-1),PAPER)
	_button("下一个 ›",Rect2(213,561,145,39),navigate.bind(1),PAPER)
	paused = false
	demo.play(player,art)


func _caption(message: String,_won: bool) -> void:
	caption.text = message


func skip_step(delta: int) -> void:
	var player = demo.player
	var step := posmod(player.current_step()+delta,player.clips.size())
	player.seek(demo,player.clips[step].start_time+0.001)


func restart() -> void:
	demo.player.seek(demo,0.0)
	if paused: toggle()


func toggle() -> void:
	paused = not paused
	demo.set_process(not paused)
	pause_button.text = "继续" if paused else "暂停"


func navigate(dir: int) -> void:
	var unlocked := []
	for group in Index.ITEMS:
		for key in group:
			if not index.preferred(key).is_empty(): unlocked.append(key)
	var next: String = unlocked[posmod(unlocked.find(item)+dir,unlocked.size())]
	open_related(next)
