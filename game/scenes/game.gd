extends Control

const TutorialPlayer = preload("res://tutorial/tutorial_player.gd")
const Lessons = preload("res://tutorial/lesson_plan.gd")
const Rules = preload("res://board/fold_rules.gd")
const Session = preload("res://board/session.gd")
const Gesture = preload("res://input/fold_gesture.gd")
const Catalog = preload("res://levels/catalog.gd")
const BoardView = preload("res://presentation/board_view.gd")
const ProgressStore = preload("res://board/progress_store.gd")
const Clues = preload("res://scenes/fold_clues.gd")
const HintTable = preload("res://board/hint_table.gd")
const FoldRenderer = preload("res://presentation/fold_renderer.gd")
const BoardFeedback = preload("res://presentation/board_feedback.gd")
const GameAudio = preload("res://presentation/game_audio.gd")
const MOUSE := -10
const PixelUI = preload("res://ui_pixel/components/pixel_ui.gd")
const PixelLayout = preload("res://ui_pixel/components/pixel_layout.gd")

var levels := Catalog.all()
var challenges := preload("res://scenes/challenges.gd").new()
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
var last_block := ""
var obstruction_notice := -1
var lift_tween: Tween
# Only this launch, independent of completion and tutorial records.
var visited_boards := {}
var pending_goals := false
var candidate: Dictionary = {}
var playback := preload("res://presentation/mechanism_player.gd").new()
var animating := false:
	get: return animating or playback.playing
var board := BoardView.new()
var game_audio := GameAudio.new()
var hint_label: Label
var pixel_nodes: Dictionary
var map_unlock := false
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
var preferences := preload("res://level_map/home/home_settings.gd").new()
var levels_page: VBoxContainer
var home_start: Button
var overlay: ColorRect
var overlay_actions: VBoxContainer
var overlay_title: Label
var overlay_note: Label
var atlas := preload("res://atlas/book.gd").new()
var coach := preload("res://tutorial/board_coach.gd").new()
var tutorials := preload("res://tutorial/tutorial_manager.gd").new()
var modal := ""
var save_failed := false


func _ready() -> void:
	hint_table = HintTable.new(levels)
	add_child(game_audio)
	_create_layout()
	coach.attach(self)
	tutorials.attach(self)
	tutorials.acknowledged.connect(_persist)
	tutorials.finished.connect(_finish_tutorial)
	challenges.attach(self)
	var loaded := store.load_progress()
	if not loaded.is_empty():
		completed_ids = loaded.completed
		tutorials.read_ids = loaded.read_guides
		level_index = loaded.level
		session = loaded.session
		selection = loaded.paper
		layout_reset = loaded.get("layout_reset", false)
	add_child(atlas)
	atlas.guides = tutorials.guides
	atlas.index.restore(store.path,completed_ids,levels[level_index].id if session!=null else "")
	atlas.closed.connect(_close_atlas)
	atlas.sound_cue.connect(game_audio.play_cue)
	atlas.demo.sounded.connect(game_audio.play_demo)
	atlas.demo.silence.connect(game_audio.stop_demo)
	atlas.demo.paused.connect(game_audio.pause_demo)
	pixel_nodes.level_map.sound_cue.connect(game_audio.play_cue)
	pixel_nodes.level_map.intro_started.connect(game_audio.start_intro)
	pixel_nodes.level_map.intro_skipped.connect(game_audio.skip_intro)
	pixel_nodes.level_map.chapter_changed.connect(game_audio.map_audio.change_chapter)
	pixel_nodes.level_map.hud.atlas.pressed.connect(_open_atlas)
	preferences.restore()
	preferences.demo_speed_changed.connect(game_audio.play_speed)
	atlas.bind_settings(preferences)
	_apply_motion()
	pixel_nodes.level_map.hud.set_muted(preferences.muted)
	_show_levels()
	if preferences.motion:
		pixel_nodes.level_map.play_intro()
	resized.connect(_apply_safe_area)
	_apply_safe_area()


func _create_layout() -> void:
	pixel_nodes = PixelLayout.build(self, board, levels, {
		"start": _start_or_continue, "settings": _settings, "sound": _toggle_sound,
		"select_level": _select_level, "pause": _pause, "atlas": _open_atlas,
		"undo": _undo, "restart": _request_restart, "hint": _request_hint,
	})
	layout_margin = pixel_nodes.layout_margin
	levels_page = pixel_nodes.levels_page
	game_page = pixel_nodes.game_page
	home_start = pixel_nodes.level_map.hud.action
	hint_label = pixel_nodes.hint_label
	undo_button = pixel_nodes.undo_button
	restart_button = pixel_nodes.restart_button
	pause_button = pixel_nodes.pause_button
	hint_button = pixel_nodes.hint_button
	hint_button.draw.connect(_hint_dots)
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
	pixel_nodes.level_map.apply_insets(insets)
	PixelLayout.inset_dialog(pixel_nodes, insets)
	tutorials.card.apply_insets(insets)
	atlas.safe = insets
	atlas._fit()


func _select_level(index: int) -> void:
	if animating or modal != "" or not _unlocked(index):
		return
	if session != null and index == level_index and not session.won():
		_resume_game(true)
	elif session != null and not session.won() and not session.history.is_empty():
		var target := "第 %d 关" % (index + 1)
		var note := "第 %d 关本局的 %d 步将丢失。\n已通关记录会保留。" % [level_index + 1, session.history.size()]
		_show_dialog("switch", "第%d关 · %s" % [index + 1, levels[index].title], note, [
			["留在地图", _show_levels],
			["进入" + target, _open_level.bind(index, true)],
		])
	else:
		_open_level(index, true)


func _unlocked(index: int) -> bool:
	return Catalog.unlocked(levels, completed_ids, index)


func _open_level(index: int, confirm := false) -> void:
	if not _unlocked(index):
		return
	var chapter_unlock: bool = map_unlock and modal == "result" and index == level_index + 1 and levels[index].chapter_id != levels[level_index].chapter_id
	_clear_hint()
	layout_reset = false
	map_unlock = false
	level_index = index
	session = Session.new(levels[index])
	playback.cancel(board, session.state)
	selection = Rules.AUTO
	_persist()
	_resume_game(confirm, chapter_unlock, true)


func _settings() -> void:
	if modal != "settings":
		game_audio.play_cue(&"ui_dialog_click")
	_show_dialog("settings", "游戏设置", "地图与游戏进度", [
		["环境动效  " + ("开启" if preferences.motion else "关闭"), _toggle_motion],
		["重播开场", _replay_intro],
		["清除存档", _confirm_clear],
		["返回地图", _close_dialog],
	])


func _confirm_clear() -> void:
	if modal != "settings":
		return
	game_audio.play_cue(&"ui_dialog_click")
	_show_dialog("clear_save", "清除存档？",
		"将清除主线及秘境进度、当前棋盘、教学和图鉴记录。清除后无法恢复。", [
			["取消", _settings],
			["确认清除", _clear_save],
		])
	# A double tap on the settings entry must not approve the deletion.
	var confirm: Button = overlay_actions.get_child(1)
	confirm.disabled = true
	await get_tree().create_timer(0.65).timeout
	if is_instance_valid(confirm) and modal == "clear_save":
		confirm.disabled = false


func _clear_save() -> void:
	if modal != "clear_save" or overlay_actions.get_child(1).disabled:
		return
	if challenges.store.clear()!=OK or store.clear_progress() != OK:
		game_audio.play_cue(&"ui_save_fail")
		overlay_note.text = "未能清除全部存档，请重试。"
		return
	session = null
	visited_boards.clear()
	completed_ids.clear()
	level_index = 0
	selection = Rules.AUTO
	layout_reset = false
	map_unlock = false
	save_failed = false
	last_block = ""
	_clear_hint()
	tutorials.read_ids.clear()
	atlas.index.restore(store.path, completed_ids, "")
	_show_levels()
	pixel_nodes.level_map.notify("存档已清除，从第 1 关开始")


func _apply_motion() -> void:
	pixel_nodes.level_map.motion_enabled = preferences.motion
	board.wave_motion = preferences.motion
	atlas.demo.wave_motion = preferences.motion
	tutorials.card.demo.wave_motion = preferences.motion


func _toggle_motion() -> void:
	game_audio.play_cue(&"ui_toggle")
	preferences.motion = not preferences.motion
	_apply_motion()
	_settings()
	if preferences.save() != OK:
		overlay_note.text = "设置保存失败，本次仍然有效。"


func _toggle_sound() -> void:
	preferences.muted = not preferences.muted
	preferences.apply_audio()
	if not preferences.muted:
		game_audio.play_cue(&"ui_toggle")
	pixel_nodes.level_map.hud.set_muted(preferences.muted)
	if preferences.save() != OK:
		pixel_nodes.level_map.notify("设置保存失败，本次仍有效")
	else:
		pixel_nodes.level_map.notify("声音已关闭" if preferences.muted else "声音已开启")


func _replay_intro() -> void:
	_close_dialog()
	pixel_nodes.level_map.play_intro()


func _home_target() -> int:
	if session == null:
		return 0
	if session.won():
		if _unlocked(level_index+1) and not completed_ids.has(levels[level_index+1].id):
			return level_index+1
		for i in levels.size():
			if not completed_ids.has(levels[i].id) and _unlocked(i):
				return i
	return level_index


func _show_levels() -> void:
	if not challenges.current.is_empty():
		challenges.leave(self)
		return
	challenges.refresh(self)
	var preserve := modal == "switch"
	_close_dialog()
	_set_page(levels_page)
	var route = pixel_nodes.level_map
	_update_book()
	route.skip_intro()
	var focus := _home_target()
	var id: String = levels[focus].id
	var nodes := Catalog.map_nodes(levels, completed_ids, id)
	route.set_progress(nodes, id, map_unlock and focus == level_index + 1, preserve)
	game_audio.map_audio.change_chapter(route.chapter)
	var caption := "开始游戏" if session == null else "继续游戏"
	if session != null and session.won():
		caption = "重新挑战" if cleared == levels.size() else "挑战下一关"
	route.hud.action.configure(caption, route.progress.active)
	if layout_reset:
		route.notify("第 %d 关布局更新，已重置" % (level_index + 1))
	map_unlock = false


func _set_page(page: VBoxContainer) -> void:
	if page != game_page:
		pixel_nodes.background.show()
		pixel_nodes.background.stretch_mode = TextureRect.STRETCH_TILE
		pixel_nodes.background.texture = PixelUI.texture("decor/background_tile.png")
	for column in [levels_page, game_page]:
		column.visible = column == page
	game_audio.switch_music(levels[level_index].get("music", levels[level_index].art.music) if page == game_page else GameAudio.MAP_MUSIC)


func _start_or_continue() -> void:
	_select_level(_home_target())


func _resume_game(confirm := false, chapter_unlock := false, fresh := false) -> void:
	if modal == "pause":
		game_audio.play_cue(&"ui_pause_close")
	last_block = ""
	var returning := modal == "pause"
	board.cues.clear()
	_close_dialog()
	pixel_nodes.toast.hide()
	if challenges.current.is_empty():
		atlas.index.visit(levels[level_index].id)
	_update_book()
	var art = levels[level_index].art
	pixel_nodes.background.visible = not art.has_scenery()
	pixel_nodes.background.stretch_mode = TextureRect.STRETCH_TILE
	pixel_nodes.background.texture = art.background
	board.apply_art(art)
	pixel_nodes.decor.queue_redraw()
	_set_page(game_page)
	var id: String = levels[level_index].id
	pending_goals = not returning and not session.won() and (fresh or not visited_boards.has(id))
	visited_boards[id] = true
	coach.begin(id, pending_goals and session.history.is_empty())
	_cancel()
	_refresh()
	if chapter_unlock:
		game_audio.play_cue(&"chapter_unlock")
	elif confirm:
		game_audio.play_cue(&"confirm")
	if session.won():
		_show_result()
	else:
		if challenges.current.is_empty():
			_open_tutorial(false)
			if modal == "":
				_check_lessons()
		if modal == "":
			_start_goal_cue()
			if challenges.current.is_empty() and id == "ocean_005" and session.history.is_empty() \
					and not tutorials.read_ids.has("vortex_ccw"):
				tutorials.read_ids["vortex_ccw"] = true
				_notify_player("这里的漩涡逆时针转。拖动看箭头。", 3.2)
				_persist()


func _start_goal_cue() -> void:
	if not pending_goals:
		return
	pending_goals = false
	if not coach.guiding_goals:
		board.cues.start_goals(not session.history.is_empty())
	board.queue_redraw()


func _open_tutorial(replay: bool) -> void:
	_present_lessons(tutorials.available(levels[level_index], replay), replay)


func _present_lessons(players: Array[TutorialPlayer], replay: bool) -> void:
	if players.is_empty():
		return
	overlay.hide()
	_cancel()
	game_audio.play_cue(&"ui_guide_open")
	modal = "tutorial"
	_refresh()
	tutorials.begin(players, levels[level_index].art, replay)


func _finish_tutorial(replay: bool) -> void:
	game_audio.play_cue(&"ui_guide_close")
	_close_dialog()
	_refresh()
	if not replay:
		_start_goal_cue()
	if replay:
		_pause()



func _select_paper(paper: int) -> void:
	if animating or modal != "":
		return
	if paper != Rules.AUTO and selection != paper:
		game_audio.play_cue(&"paper_layer")
	selection = paper
	pixel_nodes.toast.hide()
	if lift_tween and lift_tween.is_valid():
		lift_tween.kill()
	board.layer_lift = 0.0
	if paper != Rules.AUTO:
		_notify_player("已选" + Rules.LABELS[paper])
		lift_tween = create_tween().set_trans(Tween.TRANS_SINE)
		var lift := clampf(board.tile() * 0.09, 3, 6)
		lift_tween.tween_method(_lift_marker, 0.0, lift, 0.12).set_ease(Tween.EASE_OUT)
		lift_tween.tween_method(_lift_marker, lift, 0.0, 0.20).set_ease(Tween.EASE_IN_OUT)
	_persist()
	_refresh()


func _lift_marker(amount: float) -> void:
	board.layer_lift = amount
	board.queue_redraw()


func _notify_player(message: String, duration := 2.2) -> void:
	toast_generation += 1
	var token := toast_generation
	if board.size.x <= 0:
		await board.resized
		if token != toast_generation or not game_page.visible:
			return
	var toast: Control = pixel_nodes.toast
	hint_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	hint_label.custom_minimum_size.x = 0
	hint_label.text = message
	toast.reset_size()
	if toast.size.x > board.size.x:
		var padding := toast.get_theme_stylebox("panel").get_minimum_size().x
		hint_label.custom_minimum_size.x = maxf(1, board.size.x - padding - 8)
		hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint_label.reset_size()
		toast.reset_size()
	toast.position = Vector2((board.size.x-toast.size.x)/2, minf(board.size.y-toast.size.y-6, board.board_rect().end.y+66)).round()
	toast.show()
	await get_tree().create_timer(duration).timeout
	if token == toast_generation:
		toast.hide()


func _undo() -> void:
	board.cues.clear()
	if not animating and modal == "":
		_cancel()
		var remaining := int(hint_result.get("undo", 0)) - 1
		if session.undo():
			last_block = ""
			game_audio.play_cue(&"paper_undo")
			pixel_nodes.toast.hide()
			selection = Rules.AUTO
			board.scissors.park(session.state)
			_clear_hint()
			if remaining > 0:
				hint_result = {"undo": remaining}
				hint_stage = 2
				_notify_player(_hint())
			_persist()
		_refresh()


func _request_restart() -> void:
	if modal != "" or animating or gesture.active or not game_page.visible or session.history.is_empty():
		return
	var steps := session.history.size()
	if steps == 1:
		_restart()
		return
	_show_dialog("restart", "重新开始？", "本局已折叠 %d 步。\n重来后将回到初始状态。" % steps, [
		["继续游戏", _cancel_restart],
		["确认重来", _confirm_restart],
	])
	var confirm: Button = overlay_actions.get_child(1)
	confirm.disabled = true
	await get_tree().create_timer(0.25).timeout
	if is_instance_valid(confirm) and modal == "restart":
		confirm.disabled = false


func _cancel_restart() -> void:
	if modal == "restart":
		_close_dialog()
		_refresh()


func _confirm_restart() -> void:
	if modal == "restart" and not overlay_actions.get_child(1).disabled:
		_restart()


func _restart() -> void:
	if animating or modal == "tutorial":
		return
	map_unlock = false
	last_block = ""
	game_audio.play_cue(&"ui_restart")
	session.restart()
	board.scissors.park(session.state)
	_clear_hint()
	layout_reset = false
	selection = Rules.AUTO
	_persist()
	_resume_game(false, false, true)


func _next() -> void:
	if not session.won():
		return
	if _unlocked(level_index + 1):
		_open_level(level_index + 1, true)
	else:
		var target := _home_target()
		if target != level_index:
			_open_level(target, true)


func _pause() -> void:
	if animating or modal != "" or not game_page.visible:
		return
	_clear_hint()
	_cancel()
	game_audio.play_cue(&"ui_pause_open")
	_show_pause_menu()


func _show_pause_menu() -> void:
	var actions := [["继续", _resume_game]]
	if challenges.current.is_empty() and not Lessons.review_ids(levels[level_index]).is_empty():
		actions.append(["查看教学", _open_tutorial.bind(true)])
	if save_failed:
		actions.append(["重试保存", _manual_save.bind(false)])
	actions.append(["保存并返回地图", _manual_save.bind(true)])
	_show_dialog("pause", "已暂停", "自动保存未完成，请重试。" if save_failed else "进度已自动保存", actions)


func _update_book() -> void:
	var hud = pixel_nodes.level_map.hud
	hud.unseen = atlas.index.fresh()
	hud.atlas.queue_redraw()
	pixel_nodes.book_button.queue_redraw()


func _open_atlas() -> void:
	if animating or gesture.active or modal != "": return
	var playing := game_page.visible
	overlay.hide()
	game_audio.open_book()
	if atlas.index.take_stamps():
		game_audio.play_cue(&"atlas_stamp")
	else:
		game_audio.play_cue(&"ui_guide_open")
	modal = "atlas"
	pixel_nodes.level_map.block_input(true)
	atlas.index.theme_index = pixel_nodes.level_map.hud.action.chapter
	atlas.open(levels[level_index] if playing else {},preferences.motion,session.state if playing else {},last_block if playing else "")


func _close_atlas() -> void:
	game_audio.close_book()
	game_audio.play_cue(&"ui_guide_close")
	_update_book()
	_close_dialog()
	if game_page.visible:
		_refresh()


func _manual_save(return_home: bool) -> void:
	var saved := _persist()
	game_audio.play_cue(&"ui_save_ok" if saved else &"ui_save_fail")
	if saved:
		if return_home:
			_show_levels()
		else:
			_show_pause_menu()
	else:
		_show_pause_menu()
		overlay_note.text = "保存失败，请重试。当前棋盘仍在。"
		PixelLayout.mark_dialog_warning(pixel_nodes, true)


func _persist() -> bool:
	if not challenges.current.is_empty():
		save_failed = challenges.store.save(challenges.current,session,selection)!=OK
		return not save_failed
	save_failed = store.save_progress(completed_ids, level_index, selection, session, tutorials.read_ids.keys()) != OK
	return not save_failed


func _show_result(new_completion := false) -> void:
	if not challenges.current.is_empty():
		challenges.result(self,new_completion)
		return
	var last := level_index == levels.size() - 1 and cleared == levels.size()
	var unlock := challenges.unlock_note(level_index+1) if new_completion and map_unlock and not save_failed else ""
	var actions := []
	if not unlock.is_empty():
		actions.append(["查看新挑战", _leave_result])
	if not last:
		actions.append(["下一关", _next])
	actions.append(["重玩", _restart])
	if unlock.is_empty():
		actions.append(["返回选关", _leave_result])
	var forest_clear: bool = levels[level_index].chapter_id == "forest" and (level_index + 1 == levels.size() or levels[level_index+1].chapter_id != "forest")
	_show_dialog("result", "全部关卡完成" if last else "关卡完成", "", actions)
	PixelLayout.result_stats(pixel_nodes, session.history.size(), levels[level_index].minimum,
			last, save_failed, forest_clear)
	if last and not save_failed:
		overlay_title.text = "主线全部通关！"
		overlay_note.text = "三个章节的主线已全部完成！"
	if not unlock.is_empty():
		overlay_note.text = unlock
	if new_completion:
		if map_unlock and levels[level_index].id=="forest_001" and not save_failed:
			overlay_title.text = "刚好盖满，成功啦！"
		if last and levels[level_index].chapter_id == "sky":
			overlay.add_child(preload("res://presentation/sky_finale.gd").new())
		elif forest_clear:
			overlay.add_child(preload("res://presentation/forest_leaves.gd").new())
		var chapter_end: bool = level_index + 1 == levels.size() or levels[level_index + 1].chapter_id != levels[level_index].chapter_id
		game_audio.play_result(last, chapter_end, levels[level_index].chapter_id, map_unlock)
	overlay_actions.get_child(0).grab_focus()


func _leave_result() -> void:
	game_audio.play_cue(&"ui_back")
	if not save_failed or _persist():
		var focus_branch := map_unlock and challenges.current.is_empty() and not challenges.unlock_note(level_index+1).is_empty()
		_show_levels()
		if focus_branch:
			challenges.focus_unlock(self,level_index+1)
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
	pixel_nodes.level_map.block_input(true)
	if game_page.visible:
		_refresh()
	overlay_actions.get_child(0).grab_focus()


func _close_dialog() -> void:
	modal = ""
	game_audio.duck_music(false)
	overlay.hide()
	pixel_nodes.level_map.block_input(false)


func _refresh() -> void:
	var level := levels[level_index]
	board.state = session.state
	board.goals = session.goals
	PixelLayout.update_header(pixel_nodes, level_index, levels.size(), level, session.history.size(), save_failed)
	board.chosen_layer = selection
	var blocked := animating or modal != ""
	pause_button.disabled = blocked
	pixel_nodes.book_button.disabled = blocked
	restart_button.disabled = blocked or session.history.is_empty()
	_sync_hint_display()
	board.queue_redraw()


func _hint_depth() -> int:
	return 2 if hint_result.has("undo") else Clues.depth(levels[level_index].id)


func _hint() -> String:
	if hint_result.has("undo"):
		return Clues.dead_end(session) if hint_stage == 1 else "请撤销 %d 步再试" % hint_result.undo
	if not hint_result.has("paper"):
		return levels[level_index].hint
	if hint_stage < _hint_depth():
		return hint_result.clues.idea if _hint_depth() - hint_stage == 2 else hint_result.clues.observation
	var color: String = Rules.LABELS[hint_result.paper]
	var stack: Array = session.state.stacks[hint_result.cell]
	var active: int = selection if stack.size() > 1 and selection in stack else stack.back()
	if active != hint_result.paper:
		return "轻点重叠格切换到" + color
	var directions := {Vector2i.UP:"上",Vector2i.DOWN:"下",Vector2i.LEFT:"左",Vector2i.RIGHT:"右"}
	return "按住%s，向%s滑动" % [color,directions[hint_result.direction]]


func _request_hint() -> void:
	if animating or modal != "" or gesture.active or session.won():
		return
	_clear_obstruction()
	game_audio.play_cue(&"ui_hint")
	if hint_result.is_empty():
		hint_result = hint_table.suggest(level_index, session.state, session.history)
		if hint_result.has("paper") and _hint_depth() > 1:
			hint_result.clues = Clues.describe(levels[level_index].id, session, hint_result)
	if not hint_result.is_empty():
		hint_stage = mini(_hint_depth(), hint_stage + 1)
	board.cues.stop_observation()
	if hint_result.has("paper") and hint_stage == _hint_depth() - 1:
		board.cues.observe(session.state, hint_result.paper, hint_result.clues.devices)
	_notify_player(_hint(), 3.6)
	_show_gesture()


func _clear_hint() -> void:
	hint_result = {}
	hint_stage = 0
	board.cues.stop_observation()


func _hint_dots() -> void:
	if not hint_result.has("paper") or _hint_depth() <= 1:
		return
	var count := _hint_depth()
	for i in count:
		var at := Vector2(hint_button.size.x / 2 + (i - (count-1)*0.5)*9, hint_button.size.y-11)
		hint_button.draw_rect(Rect2(at.round(), Vector2(5, 3)), Color("#705338") if i < hint_stage else Color("#bca575"))


func _sync_hint_display() -> void:
	board.tutorial_cell = Rules.NONE
	hint_button.queue_redraw()
	var depth := _hint_depth()
	var reveal := hint_result.has("paper") and hint_stage == depth
	board.help_cell = hint_result.cell if reveal else Rules.NONE
	board.help_paper = hint_result.paper if reveal else Rules.AUTO
	board.help_direction = Vector2i.ZERO
	if reveal:
		var stack: Array = session.state.stacks[hint_result.cell]
		var active: int = selection if selection in stack else stack.back()
		if active == hint_result.paper:
			board.help_direction = hint_result.direction
	PixelLayout.update_hint(pixel_nodes, hint_result, hint_stage, depth,
		animating or modal != "" or gesture.active, session.won(), not session.history.is_empty())
	if not hint_table.available(level_index) and levels[level_index].hint.strip_edges().is_empty():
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
			_touch(MOUSE, event.position, event.pressed, event.canceled)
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
			_drag(index, position, true)
			if not gesture.active:
				return
			var cell := gesture.cell
			var picked := gesture.paper
			var tap := gesture.active and tap_possible and Time.get_ticks_msec()-touch_started < 400 and Vector2i(point.floor()) == cell
			var accepted := gesture.release(index, point, _drag_bounds())
			var result := candidate
			if accepted and result.get("valid", false):
				_play_fold(result)
			elif accepted and not result.is_empty():
				if result.reason == "wall":
					match board.stage_art.id:
						"sky": game_audio.play_cue(&"sky_block")
						"ocean": game_audio.play_cue(&"reef_block")
						_: game_audio.play_cue(&"wood_block")
				else:
					game_audio.play_cue(&"fold_invalid")
				_cancel(true)
				last_block = result.get("reason","")
				if last_block=="wave_blocked" and result.has("impact_edge") and not result.get("upstream",false):
					last_block = "wind_wall"
				board.obstruction.show(result, true)
				if last_block=="hole" and not tutorials.read_ids.has("bridge"):
					_notify_player("纸不能跨过缺口，试试先把纸折窄。")
				else:
					_notify_player(board.obstruction.message(result,board.stage_art.id == "sky"))
				obstruction_notice = toast_generation
			elif tap and session.state.stacks.get(cell, []).size() > 1:
				_cancel()
				var layers: Array = session.state.stacks[cell]
				_select_paper(layers[posmod(layers.find(picked)-1,layers.size())])
				board.cues.focus = board.cues.piece(session.state, cell, selection)
				board.cues.focus_time = 0.62
			else:
				_cancel(true)
	elif pressed and not canceled and not session.won() and board.get_global_rect().has_point(position):
		var start := Gesture.pick_cell(point, session.state, minf(0.20, 12.0 / board.tile()))
		if not bounds.has_point(Vector2(start)):
			return
		get_viewport().set_input_as_handled()
		var stack: Array = session.state.stacks.get(start, [])
		if stack.is_empty():
			return
		if selection != Rules.AUTO and (stack.size() < 2 or selection not in stack):
			_select_paper(Rules.AUTO)
		tap_possible = start == Vector2i(point.floor())
		touch_started = Time.get_ticks_msec()
		if gesture.begin(index, point, session.state, selection, start, board.tile()):
			board.cues.clear()
			_clear_obstruction()
			_show_gesture()


# Once a paper is captured, track the finger across the viewport in board units.
func _drag_bounds() -> Rect2:
	var screen := get_viewport().get_visible_rect()
	var start := _board_point(screen.position)
	return Rect2(start, _board_point(screen.end) - start)


func _drag(index: int, position: Vector2, releasing := false) -> void:
	if not gesture.active or gesture.finger != index:
		return
	get_viewport().set_input_as_handled()
	var point := _board_point(position)
	if point.distance_to(gesture.origin) > gesture.reset_distance:
		tap_possible = false
	var prior := gesture.direction
	gesture.drag(index, point, _drag_bounds(), releasing)
	if not gesture.active:
		_cancel(true)
		return
	if gesture.direction != prior:
		_clear_obstruction()
		candidate = {} if gesture.direction == Vector2i.ZERO else session.preview(gesture.paper, gesture.cell, gesture.direction)
		if not candidate.is_empty():
			candidate.direction = gesture.direction
			candidate.paper = gesture.paper
			if candidate.valid or candidate.has("blocked_edge"):
				candidate.buried = FoldRenderer.buried_cells(session.state, candidate)
				_mark_moving_entry(session.state, candidate)
			if not candidate.valid:
				board.obstruction.show(candidate)
				_notify_player(board.obstruction.message(candidate,board.stage_art.id == "sky"))
				obstruction_notice = toast_generation
	if candidate.get("valid", false):
		if not releasing and not game_audio.dragging:
			var seconds := maxf(0.016, (Time.get_ticks_msec() - touch_started) / 1000.0)
			game_audio.begin_drag(point.distance_to(gesture.origin) / seconds)
	else:
		game_audio.end_drag(gesture.direction == Vector2i.ZERO)
	board.track_drag(candidate, gesture.lift_ratio(point))
	_show_gesture()


func _board_point(position: Vector2) -> Vector2:
	return (board.get_global_transform_with_canvas().affine_inverse() * position - board.board_rect().position) / board.tile()


func _show_gesture() -> void:
	board.selected = gesture.cell if gesture.active else Rules.NONE
	board.direction = gesture.direction
	board.paper = gesture.paper
	board.preview = candidate
	_sync_hint_display()
	board.queue_redraw()


func _clear_obstruction() -> void:
	if obstruction_notice == toast_generation:
		pixel_nodes.toast.hide()
		obstruction_notice = -1
	if not board.obstruction.hit.is_empty():
		board.obstruction.clear()
		board.queue_redraw()


func _cancel(animate_return := false) -> void:
	game_audio.end_drag(animate_return)
	_clear_obstruction()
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
	last_block = ""
	if animating:
		return
	var before := session.state
	var release := {"before": before, "matching": board.motion.same_fold(result),
		"angle": board.motion.angle, "velocity": board.motion.velocity, "shown": board.motion.shown}
	_cancel()
	if not session.commit(result):
		return
	var sound := BoardFeedback.fold_sound(before, result)
	game_audio.play_cue(sound.lift)
	selection = Rules.AUTO
	pixel_nodes.toast.hide()
	_clear_hint()
	layout_reset = false
	var completed := session.won()
	if completed and not challenges.current.is_empty():
		challenges.previous = challenges.store.record(challenges.current).duplicate()
	result.clear = completed
	if completed and challenges.current.is_empty():
		map_unlock = not completed_ids.has(levels[level_index].id)
		completed_ids[levels[level_index].id] = true
	_persist()
	result.buried = FoldRenderer.buried_cells(before, result)
	var steps := session.take_steps()
	result = result.duplicate()
	result.state = result.landed
	result.landing_cue = sound.landing
	# A relay can move several colors off the initial landing cells.
	var relay := result.has("turn") or result.has("wave")
	result.new_matches = [] if relay else BoardFeedback.new_matches(before, result, session.goals)
	_mark_moving_entry(before, result)
	var during := before.duplicate()
	during.stacks = FoldRenderer.lift_stacks(before.stacks, result)
	if result.has("entry_from"):
		during.entry = Rules.NONE
	if not await playback.play(board, steps, during, result, _frame, release, _refresh, game_audio.play_cue):
		if not playback.playing and is_inside_tree():
			_refresh()
		return
	_refresh()
	if completed:
		_show_result(true)
	else:
		board.cues.settled(before, session.state, session.goals, result.has("wave"))
		if relay and board.cues.confirm_matches(before, session.state, session.goals):
			game_audio.play_cue(&"goal")
		var notice := preload("res://presentation/scissor_motion.gd").cut_notice(steps)
		if not notice.is_empty():
			_notify_player(notice)
		_check_lessons()


func _check_lessons() -> void:
	if not challenges.current.is_empty():
		return
	var state := session.state
	if session.history.is_empty() or tutorials.read_ids.has("layers"):
		return
	var overlap := Rules.NONE
	for cell in state.stacks:
		if state.stacks[cell].size() > 1:
			overlap = cell
			break
	if overlap == Rules.NONE:
		return
	var hint := hint_table.suggest(level_index,state,session.history)
	var buried := Lessons.hidden_start(state,hint)
	if not tutorials.read_ids.has("overlap"):
		tutorials.read_ids.overlap = true
		_persist()
		board.tutorial_cell = overlap
		board.tutorial_direction = Vector2i.ZERO
		board.queue_redraw()
		_notify_player("两种颜色的纸可以叠在一起。")
		var token := toast_generation
		var current := session
		var revision := session.revision
		await get_tree().create_timer(1.8).timeout
		if current != session or session.revision != revision or token != toast_generation:
			return
		board.tutorial_cell = Rules.NONE
		board.queue_redraw()
	if buried and selection != hint.paper and not gesture.active and not animating \
			and modal == "" and game_page.visible and hint_result.is_empty():
		pixel_nodes.toast.hide()
		_present_lessons(tutorials.prepare_ids(["layers"]), false)
		tutorials.card.continue_button.text = "继续折纸"


func _frame(fraction: float) -> void:
	if not board.animation.is_empty() and fraction > 0.0:
		BoardFeedback.play_feedback(game_audio, board.animation, board.animation_time, fraction, board.animation_landing,
			str(board.stage_art.id) if board.stage_art != null else "")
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
		"atlas":
			atlas.back()
		"tutorial":
			tutorials.close()
		"result":
			_leave_result()
		"pause":
			_resume_game()
		"settings":
			_close_dialog()
		"clear_save":
			_settings()
		"restart":
			_cancel_restart()
		"switch":
			_show_levels()
		_:
			if game_page.visible:
				_pause()
			elif pixel_nodes.level_map.intro.visible:
				pixel_nodes.level_map.skip_intro()
			elif quit_from_home:
				get_tree().quit()
