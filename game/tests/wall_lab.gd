extends Control
## Standalone workspace. Uses the real board, gestures and session with
## in-memory level resources. Nothing is added to the campaign or player save.
const Level = preload("res://levels/level_data.gd")
const Rules = preload("res://board/fold_rules.gd")
const Session = preload("res://board/session.gd")
const Renderer = preload("res://presentation/fold_renderer.gd")
const UI = preload("res://ui_pixel/components/pixel_ui.gd")
const Decor = preload("res://ui_pixel/components/table_decor.gd")
const ART := [preload("res://themes/forest.tres"), preload("res://themes/ocean.tres"), preload("res://themes/sky.tres")]
const CASES := ["长短组合", "一格短墙", "连续长墙", "转角拼接", "扫过墙头", "贴墙翻折", "剪刀遇墙", "推到墙前", "贴墙受力"]
enum { MIXED, SHORT, LONG, JOINTS, SWEEP, ALONG, SCISSORS, PUSH, FLUSH }
var board := preload("res://presentation/board_view.gd").new()
var gesture := preload("res://input/fold_gesture.gd").new()
var session: Session
var skins := OptionButton.new()
var layouts := OptionButton.new()
var play: Button
var speed: Button
var demo_button: Button
var note: Label
var decor: Decor
var start: Vector2i
var direction: Vector2i
var paused := false
var rate := 1.0
var release_in := 0.0
var cue_in := 0.0


func _ready() -> void:
	UI.apply(self)
	var page := VBoxContainer.new()
	add_child(page)
	page.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 18)
	page.add_theme_constant_override("separation", 10)
	var top := _row(page)
	for caption in ["森林 · 倒木", "浅海 · 礁脊", "天空 · 断崖"]:
		skins.add_item(caption)
	for caption in CASES:
		layouts.add_item(caption)
	for choice: OptionButton in [skins, layouts]:
		top.add_child(choice)
		choice.selected = 0
		choice.alignment = HORIZONTAL_ALIGNMENT_CENTER
		choice.custom_minimum_size = Vector2(178 if choice == skins else 117, 58)
		choice.size_flags_horizontal = SIZE_EXPAND_FILL
		choice.add_theme_font_size_override("font_size", 17)
		UI.display_font(choice)
		choice.item_selected.connect(func(_i): reset())
	play = UI.button(top, "暂停", _pause)
	play.size_flags_horizontal = SIZE_FILL
	play.custom_minimum_size.x = 68
	page.add_child(board)
	board.size_flags_vertical = SIZE_EXPAND_FILL
	board.set_process(false)
	board.gui_input.connect(_input_board)
	var actions := _row(page)
	var undo_button := UI.button(actions, "撤销", undo, "", "undo")
	var restart := UI.button(actions, "重置", reset, "", "restart")
	demo_button = UI.button(actions, "演示碰墙", demo)
	decor = Decor.new(page, layouts, board, actions)
	var plaques: Array[Control] = [skins, layouts, play, undo_button, restart, demo_button]
	decor.bind_plaques(plaques)
	page.add_child(decor)
	page.move_child(decor, 0)
	for button: Button in plaques:
		for key in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			var blank := StyleBoxEmpty.new()
			blank.content_margin_left = 18 if button == skins else 10
			blank.content_margin_right = 10
			blank.content_margin_bottom = 4
			button.add_theme_stylebox_override(key, blank)
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			button.add_theme_color_override(key, UI.INK)
	var footer := _row(page)
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	footer.add_child(panel)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#fff9e8df")
	bg.set_corner_radius_all(4)
	panel.add_theme_stylebox_override("panel", bg)
	note = UI.label(panel, "", 15, true)
	speed = UI.button(footer, "常速", _speed, "", "", 36)
	speed.add_theme_font_size_override("font_size", 15)
	speed.size_flags_horizontal = SIZE_FILL
	speed.custom_minimum_size.x = 76
	reset()


func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	parent.add_child(row)
	row.add_theme_constant_override("separation", 8)
	return row


func _speed() -> void:
	rate = 0.5 if rate == 1.0 else (0.25 if rate == 0.5 else 1.0)
	speed.text = "常速" if rate == 1 else ("半速" if rate == 0.5 else "慢速")


func _pause() -> void:
	paused = not paused
	play.text = "继续" if paused else "暂停"


func reset() -> void:
	if paused:
		_pause()
	for id in [PUSH, FLUSH]:
		layouts.set_item_disabled(id, skins.selected == 0)
	if skins.selected == 0 and layouts.selected >= PUSH:
		layouts.select(MIXED)
	board.apply_art(ART[skins.selected])
	decor.queue_redraw()
	var level := Level.new()
	var rect := Rect2i(1,2,3,2)
	start = Vector2i(2,2)
	direction = Vector2i.RIGHT
	note.text = "拖动纸张试折，或点演示查看碰撞"
	demo_button.text = "演示碰墙"
	match layouts.selected:
		MIXED:
			level.wall_segments = [Vector4i(1,1,4,1), Vector4i(4,2,4,5), Vector4i(5,2,6,2), Vector4i(1,5,2,5)]
			level.orange = [Vector2i(5,3), Vector2i(5,4), Vector2i(6,4)]
			level.cyan_goal = [Vector2i(4,2), Vector2i(4,3)]
			level.orange_goal = [Vector2i(5,2)]
		SHORT:
			rect = Rect2i(2,1,3,3)
			level.wall_segments = [Vector4i(3,4,4,4)]
			direction = Vector2i.DOWN
		LONG:
			level.wall_segments = [Vector4i(4,1,4,5)]
		JOINTS:
			level.wall_segments = [Vector4i(1,1,4,1), Vector4i(4,1,4,4), Vector4i(4,2,6,2),
				Vector4i(5,3,5,5), Vector4i(4,4,6,4), Vector4i(1,5,3,5), Vector4i(2,4,2,5)]
		SWEEP:
			rect = Rect2i(1,2,2,2)
			level.cyan.append(Vector2i(3,2))
			level.wall_segments = [Vector4i(3,3,4,3)]
		ALONG:
			rect = Rect2i(1,1,3,3)
			level.wall_segments = [Vector4i(4,1,4,5)]
			direction = Vector2i.DOWN
			demo_button.text = "演示贴墙"
		SCISSORS:
			rect = Rect2i(2,2,5,3)
			start = Vector2i(6,3)
			direction = Vector2i.LEFT
			level.scissors_start = Vector2i(2,3)
			level.wall_segments = [Vector4i(5,3,5,4), Vector4i(1,1,4,1)]
			demo_button.text = "演示剪切"
			note.text = "向左折最右列，剪刀将在墙头停下"
		PUSH, FLUSH:
			rect = Rect2i(2,1 if layouts.selected == PUSH else 2,3,1)
			level.wall_segments = [Vector4i(1,3,6,3), Vector4i(1,3,1,4), Vector4i(5,5,6,5)]
			start = Vector2i(3,rect.position.y)
			direction = Vector2i.DOWN
			demo_button.text = "演示海浪" if skins.selected == 1 else "演示阵风"
			note.text = "三档推力 · 手动预演，不改变纸张状态"
	for x in range(rect.position.x, rect.end.x):
		for y in range(rect.position.y, rect.end.y):
			if layouts.selected != SCISSORS or Vector2i(x,y) != Vector2i(5,3):
				level.cyan.append(Vector2i(x,y))
	session = Session.new(level.to_level())
	_idle()


func _idle() -> void:
	gesture.cancel()
	board.clear_push()
	board.preview = {}
	board.selected = Rules.NONE
	board.motion.reset()
	board.animation = {}
	board.animation_time = 0
	board.wall_edge = Vector4i.ZERO
	board.state = session.state
	board.goals = session.goals
	board.scissors.park(board.state)
	board.queue_redraw()
	release_in = 0
	cue_in = 0


func undo() -> void:
	if board.push != null or session.undo():
		_idle()
		note.text = "已还原，可继续试折"


func demo() -> void:
	reset()
	if layouts.selected >= PUSH:
		if board.prepare_push(start, direction, 3):
			board.push.armed = true
			cue_in = 0.6
		return
	_preview(start, direction, 0.54)
	release_in = 0.46 if board.preview.valid else 0.64


func _preview(cell: Vector2i, d: Vector2i, lift: float) -> void:
	var paper := Rules.paper_at(session.state, cell)
	var result := board.preview
	if board.selected != cell or board.direction != d or result.is_empty():
		result = {} if d == Vector2i.ZERO else session.preview(paper, cell, d)
		if not result.is_empty():
			result.paper = paper
			result.direction = d
			if result.valid or result.has("blocked_edge"):
				result.buried = Renderer.buried_cells(session.state, result)
			if result.has("blocked_edge"):
				note.text = "墙挡住了这次翻折 · 步数不变"
			elif not result.valid:
				note.text = "请换一条折痕或换个方向"
			else:
				note.text = "松手完成折叠"
	board.track_drag(result, lift)
	board.selected = cell
	board.direction = d
	board.paper = paper
	board.preview = result
	board.queue_redraw()


func _release(accept: bool) -> void:
	var fold := board.preview
	board.preview = {}
	board.selected = Rules.NONE
	board.motion.request({})
	if accept and session.commit(fold):
		board.animation_start_angle = board.motion.angle if board.motion.same_fold(fold) else 0.0
		board.animation_start_velocity = 0.0
		board.motion.reset()
		var during := board.state.duplicate()
		during.stacks = Renderer.lift_stacks(board.state.stacks, fold)
		board.state = during
		board.animation = fold.duplicate()
		board.animation.state = fold.steps[0].state
		board.configure_fold_timing(fold)
		board.animation_time = 0.0
		note.text = "折纸中"
	board.queue_redraw()


func _input_board(event: InputEvent) -> void:
	if paused or not board.animation.is_empty() or board.scissors.active or release_in > 0 or board.push != null:
		return
	# The project maps primary touch to the same mouse gesture.
	if not (event is InputEventMouseButton or event is InputEventMouseMotion):
		return
	var p: Vector2 = (event.position - board.board_rect().position) / board.tile()
	var bounds := Rect2(Vector2.ZERO, Vector2(session.state.size))
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if gesture.begin(0,p,session.state,Rules.AUTO):
				_preview(gesture.cell, Vector2i.ZERO, 0)
		elif gesture.active:
			_release(gesture.release(0,p,bounds))
	elif event is InputEventMouseMotion and gesture.active:
		gesture.drag(0,p,bounds)
		if gesture.active:
			_preview(gesture.cell, gesture.direction, gesture.lift_ratio(p))
		else:
			_release(false)


func _process(delta: float) -> void:
	if not paused:
		tick(delta * rate)


func tick(delta: float) -> void:
	board._process(delta)
	if release_in > 0.0:
		release_in = maxf(0, release_in - delta)
		if release_in == 0:
			_release(true)
	elif not board.animation.is_empty():
		board.animation_time = minf(1, board.animation_time + delta / board.animation_duration)
		if board.animation_time >= 1:
			board.animation = {}
			board.state = session.state
			note.text = "已折叠 · 共 %d 步" % session.actions.size()
			if board.scissors.start(session.take_steps()):
				board.state = board.scissors.shown_state
				note.text = "剪刀正在沿格线前进"
		board.queue_redraw()
	elif board.scissors.active:
		board.scissors.tick(delta)
		board.state = board.scissors.shown_state if board.scissors.active else session.state
		if not board.scissors.active:
			note.text = "剪切停止 · 已剪 %d 段" % session.actions.back()[5]
		board.queue_redraw()
	elif board.push != null:
		if cue_in > 0:
			cue_in = maxf(0, cue_in - delta)
			if cue_in == 0:
				board.push.start()
		if board.push.impact_time >= 0:
			note.text = "已触墙 · 实际移动 %d 格" % board.push.distance
