extends Control

const Rules = preload("res://board/fold_rules.gd")
const Session = preload("res://board/session.gd")
const Board = preload("res://presentation/board_view.gd")
const Gesture = preload("res://input/fold_gesture.gd")
const Renderer = preload("res://presentation/fold_renderer.gd")
const DIRS := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const STARTS := [Vector2i(1,3),Vector2i(3,1),Vector2i(6,3),Vector2i(3,5)]

class LabBoard extends Board:
	func tile() -> float:
		return super.tile() * 0.84

var board := LabBoard.new()
var session: Session
var gesture := Gesture.new()
var column := VBoxContainer.new()
var status := Label.new()
var dir := 0
var shape := 0
var rig_time := 0.0
var shape_choice: OptionButton
var range_choice: OptionButton
var range_toggle: CheckButton
var blocked := false
var paused := false
var rate := 1.0
var fold_time := 0.0
var record := false
var captured := 0
var capture_dir := ""


func _ready() -> void:
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 14)
	add_child(column)
	var title := Label.new()
	title.text = "纸间折影   /   剪刀试验台"
	title.add_theme_font_size_override("font_size", 24)
	column.add_child(title)
	board.custom_minimum_size = Vector2(0, 310)
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(board)
	column.add_child(status)
	var row := _row()
	_button(row, "演示折叠", demo)
	_button(row, "撤销", undo)
	_button(row, "重置", reset)
	_button(row, "暂停 / 播放", func(): paused = not paused)
	_button(row, "单帧", func(): paused = true; tick(1.0/60))
	row = _row()
	_choice(row, ["向右","向下","向左","向上"], func(i): dir = i; reset())
	shape_choice = _choice(row, ["长纸","短纸","缺角纸","空载验形","隔空长纸"], func(i): shape = i; reset())
	_choice(row, ["畅通","第三段后阻挡"], func(i): blocked = i == 1)
	row = _row()
	_choice(row, ["常速","¼ 速","½ 速"], func(i): rate = [1.0,0.25,0.5][i])
	_choice(row, ["默认推进","慢推进","快推进"], func(i): board.scissors.speed = [2.8,1.4,4.2][i])
	_choice(row, ["默认开合","慢开合","快开合"], func(i): board.scissors.frequency = [3.0,1.5,4.5][i])
	row = _row()
	range_choice = _choice(row, ["感应至边缘"], func(_i): reset())
	for n in range(1, 7):
		range_choice.add_item("感应 %d 格" % n)
	range_toggle = CheckButton.new()
	range_toggle.text = "显示范围"
	range_toggle.button_pressed = true
	for theme_color in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color"]:
		range_toggle.add_theme_color_override(theme_color, Color("#59463d"))
	range_toggle.toggled.connect(func(enabled):
		board.scissors.show_range = enabled
		board.queue_redraw())
	row.add_child(range_toggle)
	for label in [title,status]:
		label.add_theme_color_override("font_color", Color("#59463d"))
	board.gui_input.connect(_board_input)
	reset()
	if "--rig" in OS.get_cmdline_user_args():
		shape = 3
		shape_choice.select(3)
		reset()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sensor="):
			shape = 4
			shape_choice.select(shape)
			range_choice.select(clampi(arg.trim_prefix("--sensor=").to_int(), 1, 6))
			reset()
		if arg.begins_with("--capture="):
			capture_dir = arg.trim_prefix("--capture=")
			DirAccess.make_dir_recursive_absolute(capture_dir)
			record = true
			_record.call_deferred()


func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	column.add_child(row)
	return row


func _button(row: Control, caption: String, action: Callable) -> void:
	var button := Button.new()
	button.text = caption
	button.pressed.connect(action)
	row.add_child(button)


func _choice(row: Control, names: Array, action: Callable) -> OptionButton:
	var choice := OptionButton.new()
	for item in names:
		choice.add_item(item)
	choice.item_selected.connect(action)
	row.add_child(choice)
	return choice


func reset() -> void:
	var cells := []
	for x in range(3 if shape == 4 else 1, 4 if shape == 1 else 6):
		for y in range(1,5):
			if shape != 2 or x < 5 or y < 3:
				cells.append(Vector2i(x,y))
	cells.append(Vector2i(3 if shape == 4 else 2,0))
	if shape == 3:
		cells.clear()
		rig_time = 0.0
	var state := Rules.new_state(Vector2i(7,6),cells,[])
	var limit := 6 if dir % 2 == 0 else 5
	range_choice.set_item_disabled(6, limit < 6)
	if range_choice.selected > limit:
		range_choice.select(limit)
	var reach := range_choice.selected
	state = Rules.Links.configure(state, STARTS[dir], DIRS[dir], reach if reach > 0 else -1)
	board.scissors.show_range = range_toggle.button_pressed and shape != 3
	range_toggle.disabled = shape == 3
	session = Session.new({"state":state, "goals":[[],[]]})
	session.cut_blocker = func(state_now, vertex_now, direction_now): return blocked and Vector2(vertex_now - state_now.scissors.start).dot(Vector2(direction_now)) >= 3
	board.goals = session.goals
	_idle()


func _idle() -> void:
	gesture.cancel()
	board.animation = {}
	board.selected = Rules.NONE
	board.preview = {}
	board.state = session.state
	board.scissors.park(session.state)
	board.queue_redraw()
	_info()


func demo() -> void:
	if shape != 3 and session.actions.is_empty():
		fold(0,Vector2i(3 if shape == 4 else 2,0),Vector2i.DOWN)


func undo() -> void:
	if session.undo():
		_idle()


func fold(color: int, cell: Vector2i, direction: Vector2i) -> void:
	if board.scissors.active or not board.animation.is_empty():
		return
	var result := session.preview(color,cell,direction)
	var before := session.state
	if not session.commit(result):
		return
	result.paper = color
	result.direction = direction
	result.buried = Renderer.buried_cells(before,result)
	board.state = before
	board.animation = result.duplicate()
	board.animation.state = result.steps[0].state
	board.configure_fold_timing(result)
	board.animation_time = 0.0
	fold_time = 0.0
	board.queue_redraw()


func _board_input(event: InputEvent) -> void:
	if board.scissors.active or not board.animation.is_empty():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var p: Vector2 = (event.position - board.board_rect().position) / board.tile()
		if event.pressed:
			gesture.begin(0,p,session.state,Rules.AUTO)
		elif gesture.active:
			var d := gesture.direction
			if gesture.release(0,p,Rect2(Vector2.ZERO,Vector2(session.state.size))):
				fold(gesture.paper,gesture.cell,d)
	elif event is InputEventMouseMotion and gesture.active:
		gesture.drag(0,(event.position-board.board_rect().position)/board.tile(),Rect2(Vector2.ZERO,Vector2(session.state.size)))


func _process(delta: float) -> void:
	if not record and not paused:
		tick(delta * rate)


func tick(delta: float) -> void:
	if shape == 3:
		rig_time += delta
		board.scissors.position = Vector2(3.5, 3.0)
		board.scissors.aperture = (1.0 + cos(rig_time * TAU * board.scissors.frequency)) * 0.5
		board.queue_redraw()
		return
	if not board.animation.is_empty():
		fold_time += delta
		board.animation_time = minf(1,fold_time / board.animation_duration)
		if board.animation_time >= 1:
			board.animation = {}
			board.state = session.state
			if board.scissors.start(session.take_steps()):
				board.state = board.scissors.shown_state
	elif board.scissors.active:
		board.scissors.tick(delta)
		board.state = board.scissors.shown_state if board.scissors.active else session.state
	else:
		return
	board.queue_redraw()
	_info()


func _info() -> void:
	var remaining: Array = session.state.stacks.keys()
	var pieces := 0
	while not remaining.is_empty():
		for cell in Rules.Links.component(session.state.links[0],remaining[0]):
			remaining.erase(cell)
		pieces += 1
	var note := "拖动纸格可折叠所选纸片"
	if not board.animation.is_empty():
		note = "折叠中"
	elif board.scissors.active:
		note = "已触发 · 沿纸边剪切中"
	elif not session.actions.is_empty():
		note = "已停止 · 拖动纸格继续折叠" if session.actions.back()[5] else "未触发 · 剪刀待机"
	status.text = "青纸 %d 片　·　%d 格　·　%d 条连接\n%s" % [pieces, session.state.stacks.size(), session.state.links[0].size(), note]


func _record() -> void:
	for i in 160:
		if i == 10:
			demo()
		tick(1.0/24)
		await RenderingServer.frame_post_draw
		var error := get_viewport().get_texture().get_image().save_png(capture_dir.path_join("%03d.png" % i))
		if error != OK:
			get_tree().quit(1)
			return
		if i > (45 if shape == 3 else 25) and not board.scissors.active and board.animation.is_empty():
			captured += 1
			if captured >= 12:
				break
	get_tree().quit()
