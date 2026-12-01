extends Control

const Rules = preload("res://board/fold_rules.gd")
const Session = preload("res://board/session.gd")
const Gesture = preload("res://input/fold_gesture.gd")
const Catalog = preload("res://levels/catalog.gd")
const BoardView = preload("res://presentation/board_view.gd")
const MOUSE := -10
const INK := Color("#302c23")

var levels := Catalog.all()
var level_index := 0
var session: Session
var gesture := Gesture.new()
var selection := Rules.AUTO
var candidate: Dictionary = {}
var animating := false
var board := BoardView.new()
var title_label: Label
var status_label: Label
var hint_label: Label
var guide_label: Label
var level_buttons := ButtonGroup.new()
var paper_buttons := ButtonGroup.new()
var level_tabs: Array[Button] = []
var paper_tabs: Dictionary = {}
var paper_bar := HBoxContainer.new()
var undo_button: Button
var restart_button: Button
var next_button: Button
var layout_margin: MarginContainer


func _ready() -> void:
	_create_layout()
	_select_level(0)
	resized.connect(_apply_safe_area)
	_apply_safe_area()


func _create_layout() -> void:
	var palette := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Noto Sans CJK SC", "Noto Sans SC", "Microsoft YaHei UI", "sans-serif"])
	palette.default_font = font
	palette.default_font_size = 16
	palette.set_color("font_color", "Label", INK)
	palette.set_color("font_color", "Button", INK)
	palette.set_color("font_hover_color", "Button", INK)
	palette.set_color("font_pressed_color", "Button", Color.WHITE)
	palette.set_color("font_focus_color", "Button", INK)
	palette.set_color("font_disabled_color", "Button", Color("#736c60"))
	palette.set_stylebox("normal", "Button", _button_style(Color("#efe2ca")))
	palette.set_stylebox("hover", "Button", _button_style(Color("#e9d7b8")))
	palette.set_stylebox("pressed", "Button", _button_style(Color("#34665e")))
	palette.set_stylebox("disabled", "Button", _button_style(Color("#f2ebe0")))
	theme = palette

	layout_margin = MarginContainer.new()
	add_child(layout_margin)
	layout_margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	layout_margin.add_child(column)
	var masthead := _label("纸间折影", 34)
	masthead.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(masthead)
	var levels_row := HBoxContainer.new()
	column.add_child(levels_row)
	for i in levels.size():
		var button := _button(str(i + 1), levels_row, _select_level.bind(i))
		button.toggle_mode = true
		button.button_group = level_buttons
		button.tooltip_text = levels[i].title
		level_tabs.append(button)
	title_label = _label("", 22)
	column.add_child(title_label)
	status_label = _label("", 15)
	column.add_child(status_label)
	hint_label = _label("", 16)
	hint_label.custom_minimum_size.y = 44
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(hint_label)
	board.size_flags_vertical = SIZE_EXPAND_FILL
	board.custom_minimum_size.y = 276
	board.mouse_filter = MOUSE_FILTER_IGNORE
	column.add_child(board)
	guide_label = _label("", 14)
	guide_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	guide_label.custom_minimum_size.y = 28
	column.add_child(guide_label)
	column.add_child(paper_bar)
	for option: Array in [["自动选纸", Rules.AUTO], ["○ 青纸", Rules.CYAN], ["◇ 橙纸", Rules.ORANGE]]:
		var button := _button(option[0], paper_bar, _select_paper.bind(option[1]))
		button.toggle_mode = true
		button.button_group = paper_buttons
		paper_tabs[option[1]] = button
	var actions := HBoxContainer.new()
	column.add_child(actions)
	undo_button = _button("撤销", actions, _undo)
	restart_button = _button("重来", actions, _restart)
	next_button = _button("下一关", actions, _next)


func _apply_safe_area() -> void:
	var screen := Vector2i(DisplayServer.window_get_size())
	var safe := DisplayServer.get_display_safe_area()
	var insets := Vector4.ZERO
	if OS.has_feature("android") and screen.x > 0 and screen.y > 0 and safe.has_area():
		var scale := size / Vector2(screen)
		insets = Vector4(safe.position.x * scale.x, safe.position.y * scale.y,
			maxi(0, screen.x - safe.end.x) * scale.x, maxi(0, screen.y - safe.end.y) * scale.y)
	layout_margin.add_theme_constant_override("margin_left", 18 + int(insets.x))
	layout_margin.add_theme_constant_override("margin_top", 16 + int(insets.y))
	layout_margin.add_theme_constant_override("margin_right", 18 + int(insets.z))
	layout_margin.add_theme_constant_override("margin_bottom", 20 + int(insets.w))


func _label(value: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	return label


func _button(value: String, parent: Container, callback: Callable) -> Button:
	var button := Button.new()
	button.text = value
	button.custom_minimum_size.y = 46
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _button_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(9)
	return style


func _select_level(index: int) -> void:
	if animating:
		return
	_cancel()
	level_index = index
	session = Session.new(levels[index])
	level_tabs[index].button_pressed = true
	_select_paper(Rules.AUTO)
	_refresh()


func _select_paper(paper: int) -> void:
	if animating:
		return
	_cancel()
	selection = paper
	paper_tabs[paper].button_pressed = true


func _undo() -> void:
	if not animating:
		_cancel()
		session.undo()
		_refresh()


func _restart() -> void:
	if not animating:
		_cancel()
		session.restart()
		_select_paper(Rules.AUTO)
		_refresh()


func _next() -> void:
	if session.won() and level_index + 1 < levels.size():
		_select_level(level_index + 1)


func _refresh() -> void:
	var level := levels[level_index]
	board.state = session.state
	board.goals = session.goals
	title_label.text = "%02d  %s" % [level_index + 1, level.title]
	status_label.text = "%s  ·  %d 步  ·  可用 %d 步完成" % [level.difficulty, session.history.size(), level.minimum]
	hint_label.text = "已通关，棋盘与目标重合。" if session.won() else level.hint
	guide_label.text = "○ 青纸目标"
	if not level.goals[Rules.ORANGE].is_empty():
		guide_label.text += "   ◇ 橙纸目标"
	if level.state.cutter != Rules.NONE:
		guide_label.text += "   × 裁切"
	if level.state.entry != Rules.NONE:
		guide_label.text += "   ● 入口   ◎ 出口"
	paper_bar.visible = not level.goals[Rules.ORANGE].is_empty()
	for tab: Button in level_tabs:
		tab.disabled = false
	for tab: Button in paper_tabs.values():
		tab.disabled = false
	undo_button.disabled = session.history.is_empty()
	restart_button.disabled = session.history.is_empty()
	next_button.disabled = not session.won() or level_index == levels.size() - 1
	board.queue_redraw()


func _input(event: InputEvent) -> void:
	if session == null:
		return
	if event is InputEventScreenTouch:
		_touch(event.index, event.position, event.pressed, event.canceled)
	elif event is InputEventScreenDrag:
		_drag(event.index, event.position)
	elif event.device != InputEvent.DEVICE_ID_EMULATION:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			_touch(MOUSE, event.position, event.pressed, false)
		elif event is InputEventMouseMotion:
			_drag(MOUSE, event.position)


func _touch(index: int, position: Vector2, pressed: bool, canceled: bool) -> void:
	var point := _board_point(position)
	var bounds := Rect2(Vector2.ZERO, Vector2(session.state.size))
	if animating:
		get_viewport().set_input_as_handled()
		return
	if gesture.active:
		get_viewport().set_input_as_handled()
		if gesture.finger != index:
			return
		if canceled:
			_cancel()
		elif not pressed:
			var accepted := gesture.release(index, point, bounds)
			var result := candidate
			_cancel()
			if accepted and result.get("valid", false):
				_play_fold(result)
	elif pressed and not canceled and not session.won() and bounds.has_point(point):
		get_viewport().set_input_as_handled()
		if gesture.begin(index, point, session.state, selection):
			_show_gesture()


func _drag(index: int, position: Vector2) -> void:
	if not gesture.active or gesture.finger != index:
		return
	get_viewport().set_input_as_handled()
	var prior := gesture.direction
	gesture.drag(index, _board_point(position), Rect2(Vector2.ZERO, Vector2(session.state.size)))
	if not gesture.active:
		_cancel()
	elif gesture.direction != prior:
		candidate = {} if gesture.direction == Vector2i.ZERO else session.preview(gesture.paper, gesture.cell, gesture.direction)
		if not candidate.is_empty():
			candidate.direction = gesture.direction
			candidate.paper = gesture.paper
		_show_gesture()


func _board_point(position: Vector2) -> Vector2:
	return (board.get_global_transform_with_canvas().affine_inverse() * position - board.board_rect().position) / board.tile()


func _show_gesture() -> void:
	board.selected = gesture.cell if gesture.active else Rules.NONE
	board.direction = gesture.direction
	board.paper = gesture.paper
	board.preview = candidate
	hint_label.text = levels[level_index].hint
	if not candidate.is_empty() and not candidate.valid:
		hint_label.text = "这次翻折会出界。" if candidate.reason == "out_of_bounds" else "折痕两侧都要有这张纸。"
	board.queue_redraw()


func _cancel() -> void:
	gesture.cancel()
	candidate = {}
	_show_gesture()


func _play_fold(result: Dictionary) -> void:
	var before := session.state
	if not session.commit(result):
		return
	var during := before.duplicate(true)
	for move: Dictionary in result.moves:
		during.stacks[move.from].erase(result.paper)
		if during.stacks[move.from].is_empty():
			during.stacks.erase(move.from)
		if before.portal_owner == result.paper and before.entry == move.from:
			during.entry = Rules.NONE
			result.entry_from = move.from
	animating = true
	for tab: Button in level_tabs:
		tab.disabled = true
	for tab: Button in paper_tabs.values():
		tab.disabled = true
	undo_button.disabled = true
	restart_button.disabled = true
	next_button.disabled = true
	board.state = during
	board.animation = result
	_frame(0.0)
	var tween := create_tween()
	tween.tween_method(_frame, 0.0, 1.0, 0.43 if result.transfer_from != Rules.NONE else 0.28)
	await tween.finished
	board.animation = {}
	animating = false
	_refresh()


func _frame(fraction: float) -> void:
	board.animation_time = fraction
	board.queue_redraw()


func _notification(what: int) -> void:
	if session != null and what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		if gesture.active:
			_cancel()
