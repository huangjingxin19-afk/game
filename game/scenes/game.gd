extends Control

const Rules = preload("res://board/fold_rules.gd")
const Session = preload("res://board/session.gd")
const Gesture = preload("res://input/fold_gesture.gd")
const Catalog = preload("res://levels/catalog.gd")
const BoardView = preload("res://presentation/board_view.gd")
const ProgressStore = preload("res://board/progress_store.gd")
const HintTable = preload("res://board/hint_table.gd")
const MOUSE := -10
const INK := Color("#302c23")

var levels := Catalog.all()
var store := ProgressStore.new(levels)
var cleared := 0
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
var paper_buttons := ButtonGroup.new()
var level_tabs: Array[Button] = []
var paper_tabs: Dictionary = {}
var paper_bar := HBoxContainer.new()
var undo_button: Button
var restart_button: Button
var pause_button: Button
var hint_button: Button
var hint_table := HintTable.new()
var hint_result: Dictionary = {}
var hint_stage := 0
var layout_reset := false
var layout_margin: MarginContainer
var game_page: VBoxContainer
var home_page: VBoxContainer
var levels_page: VBoxContainer
var home_start: Button
var home_status: Label
var level_back: Button
var overlay: ColorRect
var overlay_actions: VBoxContainer
var overlay_title: Label
var overlay_note: Label
var modal := ""
var save_failed := false


func _ready() -> void:
	_create_layout()
	var loaded := store.load_progress()
	if not loaded.is_empty():
		cleared = loaded.cleared
		level_index = loaded.level
		session = loaded.session
		selection = loaded.paper
		layout_reset = loaded.get("layout_reset", false)
	_show_home()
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
	var pages := Control.new()
	layout_margin.add_child(pages)
	home_page = _menu_page(pages)
	var masthead := _label("纸间折影", 38)
	masthead.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	home_page.add_child(masthead)
	home_status = _label("", 16)
	home_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	home_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	home_page.add_child(home_status)
	home_start = _button("开始游戏", home_page, _start_or_continue)
	_button("选关", home_page, _show_levels)
	levels_page = _menu_page(pages)
	var heading := _label("选关", 28)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	levels_page.add_child(heading)
	for i in levels.size():
		level_tabs.append(_button("", levels_page, _select_level.bind(i)))
	level_back = _button("返回主菜单", levels_page, _show_home)
	game_page = VBoxContainer.new()
	pages.add_child(game_page)
	game_page.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var column := game_page
	column.add_theme_constant_override("separation", 12)
	var header := HBoxContainer.new()
	column.add_child(header)
	title_label = _label("", 22)
	title_label.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(title_label)
	pause_button = _button("暂停", header, _pause)
	pause_button.size_flags_horizontal = SIZE_SHRINK_END
	pause_button.custom_minimum_size.x = 72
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
	hint_button = _button("提示", actions, _request_hint)
	_create_overlay()


func _menu_page(parent: Control) -> VBoxContainer:
	var center := CenterContainer.new()
	parent.add_child(center)
	center.mouse_filter = MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 246
	column.add_theme_constant_override("separation", 12)
	center.add_child(column)
	return column


func _create_overlay() -> void:
	overlay = ColorRect.new()
	overlay.color = Color(0.16, 0.13, 0.10, 0.63)
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var frame := PanelContainer.new()
	var style := _button_style(Color("#fff5e4"))
	for side in [SIDE_TOP, SIDE_BOTTOM, SIDE_LEFT, SIDE_RIGHT]:
		style.set_content_margin(side, 18)
	frame.add_theme_stylebox_override("panel", style)
	frame.custom_minimum_size.x = 278
	frame.size_flags_horizontal = SIZE_SHRINK_CENTER
	var center := CenterContainer.new()
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	center.add_child(frame)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	frame.add_child(content)
	overlay_title = _label("", 25)
	content.add_child(overlay_title)
	overlay_note = _label("", 16)
	overlay_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(overlay_note)
	overlay_actions = VBoxContainer.new()
	content.add_child(overlay_actions)
	overlay.hide()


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
	if animating or modal != "" or not _unlocked(index):
		return
	if session != null and index == level_index and not session.won():
		_resume_game()
	elif session != null and not session.won() and not session.history.is_empty():
		_show_dialog("switch", "切换关卡", "切换后将开始新一盘，当前一盘的折叠记录会被替换。", [
			["继续当前一盘", _resume_game],
			["切换关卡", _open_level.bind(index)],
			["取消", _show_levels],
		])
	else:
		_open_level(index)


func _unlocked(index: int) -> bool:
	return index >= 0 and index < levels.size() and index <= cleared


func _open_level(index: int) -> void:
	if not _unlocked(index):
		return
	_clear_hint()
	layout_reset = false
	level_index = index
	session = Session.new(levels[index])
	selection = Rules.AUTO
	_persist()
	_resume_game()


func _show_home() -> void:
	_close_dialog()
	_set_page(home_page)
	home_start.text = "开始游戏" if session == null else "继续游戏"
	home_status.text = "已通过 %d / %d 关" % [cleared, levels.size()] if cleared > 0 else ""
	if layout_reset:
		home_status.text += "\n第 %d 关布局更新，从该关开局继续。" % (level_index + 1)
		home_status.text = home_status.text.strip_edges()


func _show_levels() -> void:
	_close_dialog()
	_set_page(levels_page)
	for i in levels.size():
		var unavailable := not _unlocked(i)
		var mark := " · 已锁定" if unavailable else (" · 已通过" if i < cleared else "")
		level_tabs[i].text = "%d  %s%s" % [i + 1, levels[i].title, mark]
		level_tabs[i].disabled = unavailable


func _set_page(page: VBoxContainer) -> void:
	for column in [home_page, levels_page, game_page]:
		column.visible = column == page


func _start_or_continue() -> void:
	if session == null:
		_open_level(0)
	else:
		_resume_game()


func _resume_game() -> void:
	_close_dialog()
	_set_page(game_page)
	paper_tabs[selection].button_pressed = true
	_cancel()
	_refresh()
	if session.won():
		_show_result()


func _select_paper(paper: int) -> void:
	if animating or modal != "":
		return
	_cancel()
	selection = paper
	paper_tabs[paper].button_pressed = true
	_persist()
	_refresh()


func _undo() -> void:
	if not animating and modal == "":
		_cancel()
		if session.undo():
			_clear_hint()
			_persist()
		_refresh()


func _restart() -> void:
	if animating:
		return
	session.restart()
	_clear_hint()
	layout_reset = false
	selection = Rules.AUTO
	_persist()
	_resume_game()


func _next() -> void:
	if session.won() and level_index + 1 < levels.size():
		_open_level(level_index + 1)


func _pause() -> void:
	if animating or modal != "" or not game_page.visible:
		return
	_clear_hint()
	_cancel()
	_show_dialog("pause", "已暂停", "已自动记录上一折。" if not save_failed else "自动保存未完成，请重试。", [
		["继续", _resume_game],
		["保存", _manual_save.bind(false)],
		["保存并返回主菜单", _manual_save.bind(true)],
	])


func _manual_save(return_home: bool) -> void:
	if _persist():
		if return_home:
			_show_home()
		else:
			overlay_note.text = "已保存当前棋盘。"
	else:
		overlay_note.text = "保存失败，请重试。当前棋盘仍在。"


func _persist() -> bool:
	save_failed = store.save_progress(cleared, level_index, selection, session) != OK
	return not save_failed


func _show_result() -> void:
	var last := level_index == levels.size() - 1
	var note := "用了 %d 步 · 最少 %d 步" % [session.history.size(), levels[level_index].minimum]
	if save_failed:
		note += "\n进度暂未写入存档，返回前会重试。"
	var actions := []
	if not last:
		actions.append(["下一关", _next])
	actions.append(["重玩", _restart])
	actions.append(["返回选关", _leave_result])
	_show_dialog("result", "五关全部完成" if last else "关卡完成", note, actions)


func _leave_result() -> void:
	if not save_failed or _persist():
		_show_levels()
	else:
		overlay_note.text = "保存失败，请重试。当前棋盘仍在。"


func _show_dialog(kind: String, heading: String, note: String, actions: Array) -> void:
	modal = kind
	overlay_title.text = heading
	overlay_note.text = note
	for child in overlay_actions.get_children():
		overlay_actions.remove_child(child)
		child.queue_free()
	for action: Array in actions:
		_button(action[0], overlay_actions, action[1])
	overlay.show()
	for tab in level_tabs:
		tab.disabled = true
	level_back.disabled = true
	if game_page.visible:
		_refresh()
	overlay_actions.get_child(0).grab_focus()


func _close_dialog() -> void:
	modal = ""
	overlay.hide()
	level_back.disabled = false


func _refresh() -> void:
	var level := levels[level_index]
	board.state = session.state
	board.goals = session.goals
	title_label.text = "%02d  %s" % [level_index + 1, level.title]
	status_label.text = "%s  ·  %d 步" % [level.difficulty, session.history.size()]
	if save_failed:
		status_label.text += "  ·  未能自动保存"
	hint_label.text = _hint()
	var guide := PackedStringArray()
	if not level.goals[Rules.CYAN].is_empty():
		guide.append("○ 青纸目标")
	if not level.goals[Rules.ORANGE].is_empty():
		guide.append("◇ 橙纸目标")
	if level.state.cutter != Rules.NONE:
		guide.append("× 裁切")
	if level.state.entry != Rules.NONE:
		guide.append("● 棋盘入口" if level.state.portal_owner == Rules.FIXED_PORTAL else "● 随纸入口")
		guide.append("◎ 出口")
	guide_label.text = "   ".join(guide)
	paper_bar.visible = not level.goals[Rules.CYAN].is_empty() and not level.goals[Rules.ORANGE].is_empty()
	var blocked := animating or modal != ""
	for tab: Button in paper_tabs.values():
		tab.disabled = blocked
	pause_button.disabled = blocked
	undo_button.disabled = blocked or session.history.is_empty()
	restart_button.disabled = blocked or session.history.is_empty()
	_sync_hint_display()
	board.queue_redraw()


func _tutorial_cell() -> Vector2i:
	if level_index != 0:
		return Rules.NONE
	if session.history.is_empty():
		return Vector2i(2, 2)
	if session.actions.size() == 1 and session.actions[0] == [Rules.CYAN, 2, 2, 1, 0]:
		return Vector2i(4, 2)
	return Rules.NONE


func _hint() -> String:
	if session.won():
		return "纸张已盖住目标。"
	if hint_result.has("undo"):
		return "当前棋盘无法通关，撤销 %d 步可以继续。" % hint_result.undo
	if hint_result.has("paper"):
		var color := "青纸" if hint_result.paper == Rules.CYAN else "橙纸"
		var active_paper := Rules.paper_at(session.state, hint_result.cell, selection)
		var wording := "先在下方选%s，" % color if active_paper != hint_result.paper else ""
		if hint_stage == 1:
			return "%s按住标出的%s格。再点「显示方向」。" % [wording, color]
		var directions := {Vector2i.UP: "上", Vector2i.DOWN: "下", Vector2i.LEFT: "左", Vector2i.RIGHT: "右"}
		return "%s按住标出的%s格，向%s滑动。" % [wording, color, directions[hint_result.direction]]
	if layout_reset:
		return "本关布局已更新，已从开局恢复。"
	if level_index == 0 and not session.history.is_empty():
		return "再从箭头标出的格向右滑，把纸折进虚线目标。" if _tutorial_cell() != Rules.NONE else "把青纸折进右边的虚线目标。可撤销后再试。"
	return levels[level_index].hint


func _request_hint() -> void:
	if animating or modal != "" or gesture.active or session.won():
		return
	if hint_stage == 1 and hint_result.has("paper"):
		hint_stage = 2
		_show_gesture()
		return
	if not hint_result.is_empty():
		return
	hint_result = hint_table.suggest(level_index, session.state, session.history)
	hint_stage = 1 if hint_result.has("paper") else 0
	_show_gesture()


func _clear_hint() -> void:
	hint_result = {}
	hint_stage = 0


func _sync_hint_display() -> void:
	board.tutorial_cell = _tutorial_cell() if hint_result.is_empty() else Rules.NONE
	board.help_cell = hint_result.get("cell", Rules.NONE)
	board.help_paper = hint_result.get("paper", Rules.AUTO)
	board.help_direction = hint_result.direction if hint_stage == 2 else Vector2i.ZERO
	hint_button.disabled = animating or modal != "" or session.won()
	hint_button.text = "显示方向" if hint_stage == 1 else "提示"


func _input(event: InputEvent) -> void:
	if not is_node_ready():
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()
		return
	if session == null or not game_page.visible or modal != "":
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
			_drag(index, position)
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
	hint_label.text = _hint()
	if not candidate.is_empty() and not candidate.valid:
		hint_label.text = "这次翻折会出界。" if candidate.reason == "out_of_bounds" else "折痕两侧都要有这张纸。"
	_sync_hint_display()
	board.queue_redraw()


func _cancel() -> void:
	gesture.cancel()
	candidate = {}
	_show_gesture()


func _play_fold(result: Dictionary) -> void:
	var before := session.state
	if not session.commit(result):
		return
	_clear_hint()
	layout_reset = false
	if session.won():
		cleared = maxi(cleared, level_index + 1)
	_persist()
	var during := before.duplicate(true)
	for move: Dictionary in result.moves:
		during.stacks[move.from].erase(result.paper)
		if during.stacks[move.from].is_empty():
			during.stacks.erase(move.from)
		if before.portal_owner == result.paper and before.entry == move.from:
			during.entry = Rules.NONE
			result.entry_from = move.from
	animating = true
	_refresh()
	board.state = during
	board.animation = result
	_frame(0.0)
	var tween := create_tween()
	tween.tween_method(_frame, 0.0, 1.0, 0.43 if result.transfer_from != Rules.NONE else 0.28)
	await tween.finished
	board.animation = {}
	animating = false
	_refresh()
	if session.won():
		_show_result()


func _frame(fraction: float) -> void:
	board.animation_time = fraction
	board.queue_redraw()


func _notification(what: int) -> void:
	if not is_node_ready():
		return
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back(true)
	elif what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT] and game_page.visible and modal == "":
		_clear_hint()
		_cancel()


func _back(quit_from_home := false) -> void:
	if animating:
		return
	match modal:
		"result":
			_leave_result()
		"pause":
			_resume_game()
		"switch":
			_show_levels()
		_:
			if game_page.visible:
				_pause()
			elif levels_page.visible:
				_show_home()
			elif quit_from_home:
				get_tree().quit()
