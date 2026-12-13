extends Control

const Rules = preload("res://board/fold_rules.gd")
const Session = preload("res://board/session.gd")
const Gesture = preload("res://input/fold_gesture.gd")
const Catalog = preload("res://levels/catalog.gd")
const BoardView = preload("res://presentation/board_view.gd")
const ProgressStore = preload("res://board/progress_store.gd")
const HintTable = preload("res://board/hint_table.gd")
const FoldRenderer = preload("res://presentation/fold_renderer.gd")
const BoardFeedback = preload("res://presentation/board_feedback.gd")
const GameAudio = preload("res://presentation/game_audio.gd")
const MOUSE := -10
const PixelUI = preload("res://ui_pixel/components/pixel_ui.gd")
const PixelLayout = preload("res://ui_pixel/components/pixel_layout.gd")

var levels := Catalog.all()
var store := ProgressStore.new(levels)
var completed_ids := {}
var cleared: int:
	get:
		return completed_ids.size()
var level_index := 0
var session: Session
var gesture := Gesture.new()
var selection := Rules.AUTO
var tap_possible := false
var touch_started := 0
var toast_generation := 0
var lift_tween: Tween
var candidate: Dictionary = {}
var animating := false
var board := BoardView.new()
var game_audio := GameAudio.new()
var hint_label: Label
var pixel_nodes: Dictionary
var level_tabs: Array[Button] = []
var undo_button: Button
var restart_button: Button
var pause_button: Button
var hint_button: Button
var hint_table: HintTable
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
var tutorials := preload("res://tutorial/tutorial_manager.gd").new()
var modal := ""
var save_failed := false


func _ready() -> void:
	hint_table = HintTable.new(levels)
	add_child(game_audio)
	_create_layout()
	tutorials.attach(self)
	tutorials.acknowledged.connect(_persist)
	tutorials.finished.connect(_finish_tutorial)
	var loaded := store.load_progress()
	if not loaded.is_empty():
		completed_ids = loaded.completed
		tutorials.read_ids = loaded.read_guides
		level_index = loaded.level
		session = loaded.session
		selection = loaded.paper
		layout_reset = loaded.get("layout_reset", false)
	_show_home()
	resized.connect(_apply_safe_area)
	_apply_safe_area()


func _create_layout() -> void:
	pixel_nodes = PixelLayout.build(self, board, levels, {
		"start": _start_or_continue, "levels": _show_levels, "home": _show_home,
		"select_level": _select_level, "pause": _pause,
		"undo": _undo, "restart": _restart, "hint": _request_hint,
	})
	layout_margin = pixel_nodes.layout_margin
	home_page = pixel_nodes.home_page
	levels_page = pixel_nodes.levels_page
	game_page = pixel_nodes.game_page
	home_start = pixel_nodes.home_start
	home_status = pixel_nodes.home_status
	level_back = pixel_nodes.level_back
	level_tabs = pixel_nodes.level_tabs
	hint_label = pixel_nodes.hint_label
	undo_button = pixel_nodes.undo_button
	restart_button = pixel_nodes.restart_button
	pause_button = pixel_nodes.pause_button
	hint_button = pixel_nodes.hint_button
	overlay = pixel_nodes.overlay
	overlay_actions = pixel_nodes.overlay_actions
	overlay_title = pixel_nodes.overlay_title
	overlay_note = pixel_nodes.overlay_note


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
	PixelLayout.inset_dialog(pixel_nodes, insets)
	tutorials.card.apply_insets(insets)


func _select_level(index: int) -> void:
	if animating or modal != "" or not _unlocked(index):
		return
	if session != null and index == level_index and not session.won():
		_resume_game(true)
	elif session != null and not session.won() and not session.history.is_empty():
		_show_dialog("switch", "切换关卡", "切换后将开始新一盘，当前一盘的折叠记录会被替换。", [
			["继续当前一盘", _resume_game.bind(true)],
			["切换关卡", _open_level.bind(index, true)],
			["取消", _show_levels],
		])
	else:
		_open_level(index, true)


func _unlocked(index: int) -> bool:
	return Catalog.unlocked(levels, completed_ids, index)


func _open_level(index: int, confirm := false) -> void:
	if not _unlocked(index):
		return
	_clear_hint()
	layout_reset = false
	level_index = index
	session = Session.new(levels[index])
	board.scissors.park(session.state)
	selection = Rules.AUTO
	_persist()
	_resume_game(confirm)


func _show_home() -> void:
	_close_dialog()
	_set_page(home_page)
	home_start.text = "开始游戏" if session == null else "继续游戏"
	home_status.text = "已完成 %d / %d 关" % [cleared, levels.size()]
	if layout_reset:
		home_status.text += "\n第 %d 关布局更新，从该关开局继续。" % (level_index + 1)
		home_status.text = home_status.text.strip_edges()
	PixelLayout.update_home(pixel_nodes, cleared)


func _show_levels() -> void:
	_close_dialog()
	_set_page(levels_page)
	PixelLayout.update_levels(pixel_nodes, Catalog.map_nodes(levels, completed_ids,
		levels[level_index].id if session != null else ""), cleared)


func _set_page(page: VBoxContainer) -> void:
	if page != game_page:
		pixel_nodes.background.show()
		pixel_nodes.background.stretch_mode = TextureRect.STRETCH_TILE
		pixel_nodes.background.texture = PixelUI.texture("decor/background_tile.png")
	for column in [home_page, levels_page, game_page]:
		column.visible = column == page
	game_audio.set_music(page == game_page)


func _start_or_continue() -> void:
	if session == null:
		_open_level(0, true)
	else:
		_resume_game(true)


func _resume_game(confirm := false) -> void:
	_close_dialog()
	pixel_nodes.toast.hide()
	var art = levels[level_index].art
	pixel_nodes.background.visible = not art.has_scenery()
	pixel_nodes.background.stretch_mode = TextureRect.STRETCH_TILE
	pixel_nodes.background.texture = art.background
	board.apply_art(art)
	pixel_nodes.decor.queue_redraw()
	if game_audio.music.stream != art.music:
		game_audio.music.stream = art.music
	_set_page(game_page)
	_cancel()
	_refresh()
	if confirm:
		game_audio.play_cue(&"confirm")
	if session.won():
		_show_result()
	else:
		_open_tutorial(false)


func _open_tutorial(replay: bool) -> void:
	var players := tutorials.available(levels[level_index], replay)
	if players.is_empty():
		return
	overlay.hide()
	_cancel()
	modal = "tutorial"
	_refresh()
	tutorials.begin(players, levels[level_index].art, replay)


func _finish_tutorial(replay: bool) -> void:
	_close_dialog()
	_refresh()
	if replay:
		_pause()


func _select_paper(paper: int) -> void:
	if animating or modal != "":
		return
	selection = paper
	pixel_nodes.toast.hide()
	if lift_tween and lift_tween.is_valid():
		lift_tween.kill()
	board.layer_lift = 0.0
	if paper != Rules.AUTO:
		_notify_player("已选青纸" if paper == Rules.CYAN else "已选橙纸")
		lift_tween = create_tween()
		lift_tween.tween_method(_lift_marker, 0.0, 4.0, 0.10)
		lift_tween.tween_method(_lift_marker, 4.0, 0.0, 0.16)
	_persist()
	_refresh()


func _lift_marker(amount: float) -> void:
	board.layer_lift = amount
	board.queue_redraw()


func _notify_player(message: String) -> void:
	toast_generation += 1
	var token := toast_generation
	var toast: Control = pixel_nodes.toast
	hint_label.text = message
	toast.reset_size()
	toast.position = Vector2((board.size.x-toast.size.x)/2, minf(board.size.y-toast.size.y-6, board.board_rect().end.y+66)).round()
	toast.show()
	await get_tree().create_timer(2.2).timeout
	if token == toast_generation:
		toast.hide()


func _undo() -> void:
	if not animating and modal == "":
		_cancel()
		if session.undo():
			pixel_nodes.toast.hide()
			selection = Rules.AUTO
			board.scissors.park(session.state)
			_clear_hint()
			_persist()
		_refresh()


func _restart() -> void:
	if animating or modal == "tutorial":
		return
	session.restart()
	board.scissors.park(session.state)
	_clear_hint()
	layout_reset = false
	selection = Rules.AUTO
	_persist()
	_resume_game()


func _next() -> void:
	if not session.won():
		return
	if _unlocked(level_index + 1):
		_open_level(level_index + 1, true)
	else:
		for i in levels.size():
			if not completed_ids.has(levels[i].id):
				_open_level(i, true)
				return


func _pause() -> void:
	if animating or modal != "" or not game_page.visible:
		return
	_clear_hint()
	_cancel()
	var actions := [
		["继续", _resume_game.bind(true)],
		["保存", _manual_save.bind(false)],
		["保存并返回主菜单", _manual_save.bind(true)],
	]
	if not tutorials.available(levels[level_index], true).is_empty():
		actions.insert(1, ["查看教学", _open_tutorial.bind(true)])
	_show_dialog("pause", "已暂停", "已自动记录上一折。" if not save_failed else "自动保存未完成，请重试。", actions)


func _manual_save(return_home: bool) -> void:
	if _persist():
		if return_home:
			_show_home()
		else:
			overlay_note.text = "已保存当前棋盘。"
			PixelLayout.mark_dialog_warning(pixel_nodes, false)
	else:
		overlay_note.text = "保存失败，请重试。当前棋盘仍在。"
		PixelLayout.mark_dialog_warning(pixel_nodes, true)


func _persist() -> bool:
	save_failed = store.save_progress(completed_ids, level_index, selection, session, tutorials.read_ids.keys()) != OK
	return not save_failed


func _show_result(new_completion := false) -> void:
	var last := level_index == levels.size() - 1 and cleared == levels.size()
	var actions := []
	if not last:
		actions.append(["下一关", _next])
	actions.append(["重玩", _restart])
	actions.append(["返回选关", _leave_result])
	_show_dialog("result", "全部关卡完成" if last else "关卡完成", "", actions)
	PixelLayout.result_stats(pixel_nodes, session.history.size(), levels[level_index].minimum, last, save_failed)
	if new_completion:
		game_audio.play_cue(&"all_clear" if last else &"level_clear")
	overlay_actions.get_child(0).grab_focus()


func _leave_result() -> void:
	if not save_failed or _persist():
		_show_levels()
	else:
		overlay_note.text = "保存失败，请重试。当前棋盘仍在。"
		PixelLayout.mark_dialog_warning(pixel_nodes, true)


func _show_dialog(kind: String, heading: String, note: String, actions: Array) -> void:
	modal = kind
	game_audio.duck_music(kind == "result")
	overlay_title.text = heading
	overlay_note.text = note
	for child in overlay_actions.get_children():
		overlay_actions.remove_child(child)
		child.queue_free()
	for action: Array in actions:
		PixelUI.button(overlay_actions, action[0], action[1])
	PixelLayout.decorate_dialog(pixel_nodes, kind)
	PixelLayout.mark_dialog_warning(pixel_nodes, save_failed and kind != "switch")
	overlay.show()
	for tab in level_tabs:
		tab.disabled = true
	level_back.disabled = true
	if game_page.visible:
		_refresh()
	overlay_actions.get_child(0).grab_focus()


func _close_dialog() -> void:
	modal = ""
	game_audio.duck_music(false)
	overlay.hide()
	level_back.disabled = false


func _refresh() -> void:
	var level := levels[level_index]
	board.state = session.state
	board.goals = session.goals
	PixelLayout.update_header(pixel_nodes, level_index, levels.size(), level, session.history.size(), save_failed)
	board.chosen_layer = selection
	var blocked := animating or modal != ""
	pause_button.disabled = blocked
	restart_button.disabled = blocked or session.history.is_empty()
	_sync_hint_display()
	board.queue_redraw()


func _tutorial_cell() -> Vector2i:
	if levels[level_index].id != "level_001" or levels[level_index].layout_revision != 2 or session.state.has("scissors"):
		return Rules.NONE
	if session.history.is_empty():
		board.tutorial_direction = Vector2i.RIGHT
		return Vector2i(2, 2)
	if session.actions.size() == 1 and session.actions[0][1] == 2 and session.actions[0][3] == 1:
		board.tutorial_direction = Vector2i.UP
		return Vector2i(3, 3)
	return Rules.NONE


func _hint() -> String:
	if hint_result.has("undo"):
		return "请撤销 %d 步再试" % hint_result.undo
	if hint_result.has("paper"):
		var color := "青纸" if hint_result.paper == Rules.CYAN else "橙纸"
		var stack: Array = session.state.stacks[hint_result.cell]
		var active: int = selection if stack.size() > 1 and selection != Rules.AUTO else stack.back()
		if active != hint_result.paper:
			return "轻点重叠格切换到" + color
		if hint_stage == 1:
			return "按住标出的%s格，可再点「方向」" % color
		var directions := {Vector2i.UP:"上",Vector2i.DOWN:"下",Vector2i.LEFT:"左",Vector2i.RIGHT:"右"}
		return "按住%s，向%s滑动" % [color,directions[hint_result.direction]]
	return levels[level_index].hint


func _request_hint() -> void:
	if animating or modal != "" or gesture.active or session.won():
		return
	if hint_stage == 1 and hint_result.has("paper"):
		hint_stage = 2
		_notify_player(_hint())
		_show_gesture()
		return
	if not hint_result.is_empty():
		return
	hint_result = hint_table.suggest(level_index, session.state, session.history)
	hint_stage = 1 if hint_result.has("paper") else 0
	_notify_player(_hint())
	_show_gesture()


func _clear_hint() -> void:
	hint_result = {}
	hint_stage = 0


func _sync_hint_display() -> void:
	board.tutorial_cell = _tutorial_cell() if hint_result.is_empty() else Rules.NONE
	board.help_cell = hint_result.get("cell", Rules.NONE)
	board.help_paper = hint_result.get("paper", Rules.AUTO)
	board.help_direction = hint_result.direction if hint_stage == 2 else Vector2i.ZERO
	PixelLayout.update_hint(pixel_nodes, hint_result, hint_stage,
		animating or modal != "" or gesture.active, session.won(), not session.history.is_empty())
	if session.state.has("scissors") or not hint_table.available(level_index):
		hint_button.disabled = true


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
			_cancel(true)
		elif not pressed:
			_drag(index, position)
			var cell := gesture.cell
			var picked := gesture.paper
			var tap := gesture.active and tap_possible and Time.get_ticks_msec()-touch_started < 400 and Vector2i(point.floor()) == cell
			var accepted := gesture.release(index, point, bounds)
			var result := candidate
			if accepted and result.get("valid", false):
				_play_fold(result)
			elif tap and session.state.stacks.get(cell, []).size() > 1:
				_cancel()
				_select_paper(Rules.ORANGE if picked == Rules.CYAN else Rules.CYAN)
			else:
				_cancel(true)
	elif pressed and not canceled and not session.won() and bounds.has_point(point):
		get_viewport().set_input_as_handled()
		var stack: Array = session.state.stacks.get(Vector2i(point.floor()), [])
		if stack.size() < 2 and selection != Rules.AUTO:
			_select_paper(Rules.AUTO)
		tap_possible = true
		touch_started = Time.get_ticks_msec()
		if gesture.begin(index, point, session.state, selection):
			_show_gesture()


func _drag(index: int, position: Vector2) -> void:
	if not gesture.active or gesture.finger != index:
		return
	get_viewport().set_input_as_handled()
	var point := _board_point(position)
	if point.distance_to(gesture.origin) > Gesture.RESET_DISTANCE:
		tap_possible = false
	var prior := gesture.direction
	gesture.drag(index, point, Rect2(Vector2.ZERO, Vector2(session.state.size)))
	if not gesture.active:
		_cancel(true)
		return
	if gesture.direction != prior:
		candidate = {} if gesture.direction == Vector2i.ZERO else session.preview(gesture.paper, gesture.cell, gesture.direction)
		if not candidate.is_empty():
			candidate.direction = gesture.direction
			candidate.paper = gesture.paper
			if candidate.valid or candidate.has("blocked_edge"):
				candidate.buried = FoldRenderer.buried_cells(session.state, candidate)
				_mark_moving_entry(session.state, candidate)
	board.track_drag(candidate, gesture.lift_ratio(point))
	_show_gesture()


func _board_point(position: Vector2) -> Vector2:
	return (board.get_global_transform_with_canvas().affine_inverse() * position - board.board_rect().position) / board.tile()


func _show_gesture() -> void:
	board.selected = gesture.cell if gesture.active else Rules.NONE
	board.direction = gesture.direction
	board.paper = gesture.paper
	board.preview = candidate
	if not candidate.is_empty() and not candidate.valid:
		_notify_player({
			"out_of_bounds": "这次翻折会出界。",
			"hole": "纸张不能落在空洞上，也不能跨过空洞。",
			"turn_blocked": "转盘没有足够空间，请换个方向试试。",
			"wall": "这次翻折会被墙挡住。",
			"invalid_exit": "传送出口不可用。"
		}.get(candidate.reason, "折痕两侧都要有这张纸。"))
	_sync_hint_display()
	board.queue_redraw()


func _cancel(animate_return := false) -> void:
	if animate_return:
		board.motion.request({})
	else:
		board.motion.reset()
	gesture.cancel()
	candidate = {}
	board.drag_lift = 0.0
	_show_gesture()


func _mark_moving_entry(before: Dictionary, result: Dictionary) -> void:
	if before.portal_owner != result.paper:
		return
	for move: Dictionary in result.moves:
		if before.entry == move.from:
			result.entry_from = move.from
			break


func _play_fold(result: Dictionary) -> void:
	var before := session.state
	var matching: bool = board.motion.same_fold(result)
	var old_angle: float = board.motion.angle
	var old_velocity: float = board.motion.velocity
	var old_fold: Dictionary = board.motion.shown
	_cancel()
	if not session.commit(result):
		return
	selection = Rules.AUTO
	pixel_nodes.toast.hide()
	_clear_hint()
	layout_reset = false
	var completed := session.won()
	result.clear = completed
	if completed:
		completed_ids[levels[level_index].id] = true
	_persist()
	result.buried = FoldRenderer.buried_cells(before, result)
	var turn: Dictionary = result.get("turn", {})
	if not turn.is_empty():
		# Commit the final grid only once. The fold still lands before rotation.
		result = result.duplicate()
		result.state = turn.landed
	result.new_matches = BoardFeedback.new_matches(before, result, session.goals) if turn.is_empty() else []
	_mark_moving_entry(before, result)
	var during := before.duplicate()
	during.stacks = FoldRenderer.lift_stacks(before.stacks, result)
	if result.has("entry_from"):
		during.entry = Rules.NONE
	animating = true
	_refresh()
	board.animation_start_angle = old_angle if matching else 0.0
	board.animation_start_velocity = old_velocity if matching else 0.0
	if not matching and old_angle > 0.0:
		# The release commits once, while the renderer finishes putting down the old flap.
		board.state = before
		board.pending_fold = result
		board.motion.shown = old_fold
		board.motion.angle = old_angle
		var settle_time: float = old_angle / FoldRenderer.DRAG_ANGLE * board.motion.TURN_TIME
		var settle := create_tween()
		settle.tween_interval(settle_time)
		# Advance and finish the visual return at the same rate as a held turn.
		board.motion.period_override = board.motion.TURN_TIME
		await settle.finished
		board.pending_fold = {}
		board.motion.reset()
	board.state = during
	board.animation = result
	board.configure_fold_timing(result)
	_frame(0.0)
	var tween := create_tween()
	tween.tween_method(_frame, 0.0, 1.0, board.animation_duration)
	await tween.finished
	board.animation = {}
	if not turn.is_empty():
		board.state = turn.landed
		board.rotor.start(turn)
		while board.rotor.t < board.rotor.duration():
			await get_tree().process_frame
		board.rotor.finish()
		board.state = session.state
		board.queue_redraw()
	if session.state.has("scissors"):
		board.state = session.state
		if board.scissors.start(session):
			while board.scissors.active:
				await get_tree().process_frame
				var prior_revision := session.revision
				board.scissors.tick(get_process_delta_time())
				if session.revision != prior_revision:
					_persist()
				board.state = session.state
				board.queue_redraw()
	animating = false
	_refresh()
	if completed:
		_show_result(true)
	else:
		for cell in session.state.stacks:
			if session.state.stacks[cell].size() > 1 and before.stacks.get(cell, []).size() < 2:
				_notify_player("轻点重叠格可切换纸层")
				break


func _frame(fraction: float) -> void:
	if not board.animation.is_empty() and fraction > 0.0:
		BoardFeedback.play_feedback(game_audio, board.animation, board.animation_time, fraction, board.animation_landing)
	board.animation_time = fraction
	board.queue_redraw()


func _notification(what: int) -> void:
	if not is_node_ready():
		return
	if what == NOTIFICATION_APPLICATION_PAUSED:
		game_audio.suspend_playback(true)
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		game_audio.suspend_playback(false)
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back(true)
	elif what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT] and game_page.visible and modal == "":
		_clear_hint()
		_cancel()


func _back(quit_from_home := false) -> void:
	if animating:
		return
	match modal:
		"tutorial":
			tutorials.close()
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
