extends SceneTree

const Store = preload("res://board/progress_store.gd")
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func expect(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1


func run() -> void:
	var game = preload("res://scenes/game.tscn").instantiate()
	var path := "user://intro-hint-%d.json" % Time.get_ticks_usec()
	game.store = Store.new(game.levels,path)
	game.preferences.path = path+".cfg"
	root.add_child(game)
	var route = game.pixel_nodes.level_map
	await create_timer(1.7).timeout
	expect(route.intro.visible and route.hud.action.disabled, "locked during title flight")
	await create_timer(0.9).timeout
	expect(not route.intro.visible and not route.hud.action.disabled, "natural finish")
	for level in game.levels:
		game.completed_ids[level.id] = true
	for id in game.tutorials.guides:
		game.tutorials.read_ids[id] = true
	game._open_level(29)
	game._show_levels()
	route.camera.move_to(route.camera.bottom)
	route._place()
	route.play_intro()
	expect(route.markers[29].visible and route.chapter==2, "replay lands on current stage")
	game._back()
	expect(not route.intro.visible and not route.hud.opening, "back skips")
	game._open_level(2)
	await process_frame
	await process_frame
	var s = game.session
	expect(s.commit(s.preview(1,Vector2i(3,1),Vector2i.DOWN)), "level 3 dead end")
	game._refresh()
	game.hint_button.pressed.emit()
	expect(game.hint_result.get("undo")==1 and not game.hint_button.disabled,"advice available")
	expect(game.hint_stage==1 and not game.hint_label.text.contains("撤销 1 步"),"reason before count")
	await create_timer(3.8).timeout
	expect(not game.pixel_nodes.toast.visible and not game.hint_button.disabled,"advice after timeout")
	game.hint_button.pressed.emit()
	await process_frame
	expect(game.hint_label.text.contains("撤销 1 步"),"count on request")
	expect(game.pixel_nodes.toast.visible and game.pixel_nodes.decor.suggest_undo and s.history.size()==1, "repeat without automatic undo")
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(args[0].path_join("advice.png"))
	var continued := false
	for cell in s.state.stacks:
		for color in s.state.stacks[cell]:
			for dir in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				var fold = s.preview(color,cell,dir)
				if fold.valid:
					if s.commit(fold):
						continued = true
						break
			if continued: break
		if continued: break
	expect(continued, "still free to fold")
	game._clear_hint()
	game._refresh()
	game._request_hint()
	expect(game.hint_result.get("undo")==2, "multi-step advice")
	game._undo()
	expect(game.hint_result.get("undo")==1 and s.history.size()==1, "remaining count")
	game._undo()
	expect(game.hint_button.text=="提示" and not game.pixel_nodes.decor.suggest_undo and s.history.is_empty(),"clear advice")
	game._request_hint()
	expect(game.hint_stage==1, "normal hint restored")
	game.game_audio.set_music(false)
	await create_timer(0.6).timeout
	OS.delay_msec(350)
	game.queue_free()
	await process_frame
	for suffix in ["",".bak",".tmp",".atlas.cfg",".cfg"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(path+suffix)
	print("Intro and advice failures: ",failures)
	quit(int(failures>0))
