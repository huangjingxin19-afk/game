extends SceneTree

const Game = preload("res://scenes/game.tscn")
const Store = preload("res://board/progress_store.gd")
var failures := 0
var capture := ""
var path := "user://map-check-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			capture = arg.trim_prefix("--capture=")
			DirAccess.make_dir_recursive_absolute(capture)
	run.call_deferred()

func expect(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1

func click(point: Vector2) -> void:
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.position = point
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		root.push_input(e,true)

func touch(point: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.position = point
	e.pressed = down
	root.push_input(e,true)

func snap(label: String) -> void:
	await process_frame
	await process_frame
	if not capture.is_empty():
		await RenderingServer.frame_post_draw
		expect(root.get_texture().get_image().save_png(capture.path_join(label+".png")) == OK, "capture "+label)

func run() -> void:
	root.size = Vector2i(430,820)
	var game = Game.instantiate()
	game.store = Store.new(game.levels,path)
	game.preferences.path = path+".cfg"
	root.add_child(game)
	await process_frame
	var home = game.pixel_nodes.level_map
	var mix = game.game_audio.map_audio
	expect(mix.opening.playing and mix.chapter == 0 and mix.beds[0].playing, "start with opening and forest")
	for bed in mix.beds:
		expect(bed.stream.loop and bed.bus == &"Music", "ambient loop on muted music bus")
	expect(home.intro.visible and game.levels_page.visible, "cold start on map")
	click(Vector2(215,415))
	expect(not mix.opening.playing, "skip also ends opening music")
	expect(not home.intro.visible and game.session == null, "skip consumes click")
	await snap("forest")
	expect(home.hud.action.label == "开始游戏" and home.hud.action.destination == "森林 01","fresh action")
	expect(home.markers[0].get_global_rect().end.y < home.hud.action.get_global_rect().position.y,"first accessible")
	click(home.hud.sound.get_global_rect().get_center())
	for bus in ["Music","SFX"]:
		expect(AudioServer.is_bus_mute(AudioServer.get_bus_index(bus)), "mute "+bus)
	click(home.hud.gear.get_global_rect().get_center())
	game._toggle_motion()
	game._back()
	var prefs = preload("res://level_map/home/home_settings.gd").new()
	prefs.path = path+".cfg"
	prefs.restore()
	expect(prefs.muted and not prefs.motion and not home.motion_enabled,"settings saved separately")
	var frozen: float = home.clock
	await process_frame
	expect(home.clock == frozen, "decor paused")
	game._settings()
	game._replay_intro()
	expect(home.intro.visible and not home.motion_enabled,"manual replay")
	game._back()
	click(home.hud.sound.get_global_rect().get_center())
	expect(not game.preferences.muted and not home.intro.visible,"unmute after skip")
	game._show_levels()
	var route = game.pixel_nodes.level_map
	expect(route.progress.totals == [10,10,10] and route.progress.active == 0,"fresh progress")
	var map_playback = game.game_audio.music.get_stream_playback()
	var first: Vector2 = route.markers[0].get_global_rect().get_center()
	click(route.markers[1].get_global_rect().get_center())
	expect(route.message.contains("前面") and game.session == null,"locked")
	touch(first,true)
	var motion := InputEventScreenDrag.new()
	motion.position = first + Vector2(0,60)
	root.push_input(motion,true)
	touch(motion.position,false)
	expect(route.camera.offset < 156 and game.session == null, "drag from marker")
	await create_timer(0.65).timeout
	for i in [14,24]:
		route.camera.locate(route.points[i])
		route._place()
		expect(mix.chapter == i/10 and mix.beds[mix.chapter].playing, "environment follows visible chapter")
		expect(map_playback == game.game_audio.music.get_stream_playback(), "map music continues")
		expect(route.hud.action.chapter == i/10 and route.hud.action.destination == "森林 01","skin follows camera, destination stays")
		route.message = ""
		route.hud.notice = ""
		await snap("ocean" if i == 14 else "sky")
		click(route.markers[i].get_global_rect().get_center())
		expect(route.message.contains("前面") and game.session == null,"locked chapter")
	route.motion_enabled = true
	click(route.hud.locate.get_global_rect().get_center())
	expect(route.locating and route.camera.offset < 0, "animated locate starts here")
	await create_timer(0.55).timeout
	expect(route.camera.offset == route.camera.bottom and route.markers[0].flash > 0, "locate")
	expect(mix.chapter == 0 and mix.beds[0].playing, "rapid return restores forest")
	click(route.hud.gear.get_global_rect().get_center())
	expect(game.modal == "settings" and not route.is_processing(),"settings")
	game._back()
	game._show_levels()
	for side in [route.hud.atlas,route.hud.locate]:
		expect(not side.get_global_rect().intersects(route.hud.action.get_global_rect()),"separate buttons")
		var start: Vector2 = side.get_global_rect().get_center()
		touch(start,true)
		motion.position = start + Vector2(0,55)
		root.push_input(motion,true)
		await create_timer(0.17).timeout
		expect(route.hud.atlas.modulate.a < 0.01 and route.hud.locate.disabled,"hide shortcuts")
		touch(motion.position,false)
		expect(game.modal == "" and not route.locating,"drag cancels side action")
		await create_timer(0.65).timeout
	click(route.hud.atlas.get_global_rect().get_center())
	expect(game.modal == "atlas", "map shortcut opens atlas")
	game.atlas.dismiss()
	expect(game.modal == "", "return to map")
	var sign: Vector2 = route.hud.action.get_global_rect().get_center()
	touch(sign,true)
	motion.position = sign + Vector2(0,65)
	root.push_input(motion,true)
	await create_timer(0.16).timeout
	expect(route.hud.action.modulate.a < 0.01 and not route.hud.action.held,"sign fades while dragging")
	touch(motion.position,false)
	expect(game.session == null and not route.hud.action.held,"drag from action")
	await create_timer(0.65).timeout
	route._locate()
	await create_timer(0.55).timeout
	touch(first,true)
	touch(first,false)
	expect(mix.chapter == -1 and not mix.crossing.playing, "stop map when entering level")
	for bed in mix.beds:
		expect(not bed.playing, "no ambient leak")
	expect(game.game_page.visible and game.level_index == 0 and not route.is_processing(),"open by touch")
	if game.session != null:
		await process_frame
		await process_frame
		expect(game.board.board_rect().size.x <= (game.board.size.x-16)*0.801, "first board cell cap")
		if game.modal == "tutorial":
			game.tutorials.close()
		game._pause()
		game._manual_save(true)
		expect(game.levels_page.visible and not route.intro.visible and game.game_audio.music.playing and game.game_audio.music.stream == game.game_audio.MAP_MUSIC, "pause to map theme")
		click(route.hud.action.get_global_rect().get_center())
		expect(game.game_page.visible and game.level_index == 0, "resume via action")
		var hint = game.hint_table.suggest(0,game.session.state,game.session.history)
		var fold = game.session.preview(hint.paper,hint.cell,hint.direction)
		fold.paper = hint.paper
		fold.direction = hint.direction
		await game._play_fold(fold)
		game._leave_result()
		expect(route.hud.action.label == "挑战下一关" and route.hud.action.destination == "森林 02","next action")
		expect(route.progress.active == 1 and route.hero.path.point_count > 1, "advance to 2")
		await create_timer(1.0).timeout
		await snap("unlocked")
		click(route.markers[1].get_global_rect().get_center())
		expect(game.level_index == 1 and game.game_page.visible,"open by mouse")
		await process_frame
		expect(game.board.state.size.x == 5 and game.board.tile() <= (game.board.size.x-16)/5.0+0.01, "second board fits five columns")
		for i in range(1,10):
			if game.modal == "tutorial":
				game.tutorials.close()
			for step in game.levels[i].minimum:
				hint = game.hint_table.suggest(i,game.session.state,game.session.history)
				fold = game.session.preview(hint.paper,hint.cell,hint.direction)
				fold.paper = hint.paper
				fold.direction = hint.direction
				await game._play_fold(fold)
				if i == 1 and step == 0:
					game._show_levels()
					route.camera.move_to(145)
					route._place()
					click(route.markers[0].get_global_rect().get_center())
					expect(game.modal == "switch" and route.locked, "switch dialog")
					expect(game.overlay_actions.get_child_count() == 2 and game.overlay_actions.get_child(1).text == "进入第 1 关", "explicit destination")
					expect(game.overlay_note.text.contains("第 2 关本局的 1 步") and game.overlay_title.text.contains(game.levels[0].title), "current run and target")
					game.overlay_actions.get_child(0).pressed.emit()
					expect(route.camera.offset == 145 and not route.locked and game.session.history.size() == 1, "stay keeps scroll and moves")
					game._select_level(0)
					game._back()
					expect(route.camera.offset == 145 and not route.locked, "cancel keeps scroll")
					route.camera.locate(route.points[24])
					route._place()
					expect(route.hud.action.label == "继续游戏" and route.hud.action.destination == "森林 02","resume from sky")
					click(route.hud.action.get_global_rect().get_center())
					expect(game.session.history.size() == 1, "resume keeps history")
			expect(game.modal == "result" and game.cleared == i+1, "clear %d" % i)
			if i == 9:
				expect(game.overlay_title.text == "森林章节完成", "chapter clear")
				await snap("complete")
			game._leave_result()
			if i < 9:
				click(route.markers[i+1].get_global_rect().get_center())
				expect(game.level_index == i+1, "enter next map node")
		expect(route.progress.counts == [10,0,0] and not route.markers[10].disabled and route.markers[11].disabled, "unlock ocean only")
		var saved := Store.new(game.levels,path).load_progress()
		expect(saved.completed.size() == 10 and saved.level == 9, "save references real levels only")
		expect(route.hud.action.label == "挑战下一关" and route.hud.action.destination == "浅海 01","ocean target")
		root.size = Vector2i(430,960)
		await snap("tall")
		route.motion_enabled = false
		route.apply_insets(Vector4(0,42,0,20))
		expect(route.size.is_equal_approx(game.size), "insets leave full map area")
		expect(route.stage.clip_contents and route.stage.position.y >= 42, "route clipped below HUD")
		expect(route.stage.get_global_rect().end.y <= route.hud.action.get_global_rect().position.y, "route fills tall window")
		expect(route.view_height > 410 and route.hud.gear.global_position.y >= 42, "more map on tall screens")
		route.camera.move_to(10000)
		route._place()
		expect(route.markers[0].visible and route.camera.offset < 156, "dynamic bottom")
		click(route.hud.locate.get_global_rect().get_center())
		expect(not route.motion_enabled and route.markers[10].visible, "locate with inset")
		expect(root.get_visible_rect().encloses(route.markers[10].get_global_rect()), "tall window")
		click(route.hud.action.get_global_rect().get_center())
		expect(game.game_page.visible and game.level_index == 10 and not game.session.won(),"start ocean")
		if game.modal == "tutorial":
			game.tutorials.close()
		game._show_levels()
		await check_clear(game)
	game.queue_free()
	await process_frame
	await create_timer(0.45,true,false,true).timeout
	for suffix in ["",".bak",".tmp",".cfg",".atlas.cfg"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(path+suffix)
	print("Map failures: ",failures)
	quit(int(failures>0))


func check_clear(game) -> void:
	var home = game.pixel_nodes.level_map
	var actions = game.overlay_actions
	game.preferences.select_demo_speed(1.5)
	var settings := FileAccess.get_file_as_string(path+".cfg")
	var saved := FileAccess.get_file_as_string(path)
	var temporary := FileAccess.open(path+".tmp",FileAccess.WRITE)
	temporary.store_string(saved)
	temporary.close()
	expect(FileAccess.file_exists(path+".bak") and FileAccess.file_exists(path+".atlas.cfg"),"backup and book fixture")
	game._settings()
	await snap("settings")
	click(actions.get_child(2).get_global_rect().get_center())
	expect(game.modal=="clear_save" and actions.get_child(0).has_focus(),"default to cancel")
	expect(actions.get_child(1).disabled,"ignore double tap")
	game._back()
	expect(game.modal=="settings" and FileAccess.get_file_as_string(path)==saved,"back keeps progress")
	actions.get_child(2).pressed.emit()
	actions.get_child(0).pressed.emit()
	expect(game.modal=="settings" and game.cleared==10,"cancel keeps progress")
	actions.get_child(2).pressed.emit()
	await create_timer(0.8).timeout
	await snap("confirm")
	click(actions.get_child(1).get_global_rect().get_center())
	await snap("cleared")
	expect(game.modal=="" and game.session==null and game.cleared==0,"fresh session")
	expect(home.progress.active==0 and home.progress.counts==[0,0,0] and home.markers[1].disabled,"reset locks")
	expect(home.hud.action.label=="开始游戏" and home.hud.action.destination=="森林 01","reset destination")
	expect(game.atlas.index.visited.is_empty() and game.atlas.index.seen.is_empty() and game.tutorials.read_ids.is_empty(),"reset lessons and atlas")
	for suffix in ["",".tmp",".bak",".atlas.cfg"]:
		expect(not FileAccess.file_exists(path+suffix),"deleted "+suffix)
	expect(Store.new(game.levels,path).load_progress().is_empty(),"no backup resurrection")
	expect(FileAccess.get_file_as_string(path+".cfg")==settings,"keep preferences")
	game._start_or_continue()
	expect(game.level_index==0 and game.coach.lesson==0,"first tutorial available")
