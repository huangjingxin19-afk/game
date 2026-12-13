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
	root.add_child(game)
	await process_frame
	game._show_levels()
	await snap("forest")
	var route = game.pixel_nodes.level_map
	expect(route.progress.totals == [10,0,0] and route.progress.active == 0,"fresh progress")
	var first: Vector2 = route.markers[0].get_global_rect().get_center()
	click(route.markers[1].get_global_rect().get_center())
	expect(route.message.contains("前面") and game.session == null,"locked")
	touch(first,true)
	var motion := InputEventScreenDrag.new()
	motion.position = first + Vector2(0,60)
	root.push_input(motion,true)
	touch(motion.position,false)
	expect(route.camera.offset < 110 and game.session == null, "drag from marker")
	for i in [14,24]:
		route.camera.locate(route.points[i])
		route._place()
		route.message = ""
		await snap("ocean" if i == 14 else "sky")
		click(route.markers[i].get_global_rect().get_center())
		expect(route.message.contains("敬请期待") and game.session == null,"placeholder")
	click(route.locate.get_global_rect().get_center())
	expect(route.camera.offset == 110, "locate")
	click(route.back.get_global_rect().get_center())
	expect(game.home_page.visible and not route.is_processing(),"back")
	game._show_levels()
	touch(first,true)
	touch(first,false)
	expect(game.game_page.visible and game.level_index == 0 and not route.is_processing(),"open by touch")
	if game.session != null:
		await process_frame
		await process_frame
		expect(game.board.board_rect().size.x <= (game.board.size.x-16)*0.801, "first board cell cap")
		if game.modal == "tutorial":
			game.tutorials.close()
		var hint = game.hint_table.suggest(0,game.session.state,game.session.history)
		var fold = game.session.preview(hint.paper,hint.cell,hint.direction)
		fold.paper = hint.paper
		fold.direction = hint.direction
		await game._play_fold(fold)
		game._leave_result()
		expect(route.progress.active == 1 and route.hero.path.point_count > 1, "advance to 2")
		await create_timer(1.0).timeout
		await snap("unlocked")
		click(route.markers[1].get_global_rect().get_center())
		expect(game.level_index == 1 and game.game_page.visible,"open by mouse")
		await process_frame
		expect(game.board.board_rect().size.x <= (game.board.size.x-16)*0.801, "second board cell cap")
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
					route.camera.move_to(86)
					route._place()
					click(route.markers[0].get_global_rect().get_center())
					expect(game.modal == "switch" and route.locked, "switch dialog")
					game._back()
					expect(route.camera.offset == 86 and not route.locked, "cancel keeps scroll")
					click(route.markers[1].get_global_rect().get_center())
					expect(game.session.history.size() == 1, "resume keeps history")
			expect(game.modal == "result" and game.cleared == i+1, "clear %d" % i)
			if i == 9:
				expect(game.overlay_title.text == "森林章节完成", "chapter clear")
				await snap("complete")
			game._leave_result()
			if i < 9:
				click(route.markers[i+1].get_global_rect().get_center())
				expect(game.level_index == i+1, "enter next map node")
		expect(route.progress.counts == [10,0,0] and route.markers[10].disabled, "no unlock beyond forest")
		var saved := Store.new(game.levels,path).load_progress()
		expect(saved.completed.size() == 10 and saved.level == 9, "save references real levels only")
		root.size = Vector2i(430,960)
		await snap("tall")
		route.apply_insets(Vector4(0,42,0,20))
		expect(route.size.is_equal_approx(game.size), "insets leave full map area")
		expect(route.stage.clip_contents and route.stage.position.y >= 42, "route clipped below HUD")
		expect(is_equal_approx(route.stage.get_global_rect().end.y,route.size.y), "route fills tall window")
		expect(route.view_height > 410 and route.back.global_position.y >= 42, "more map on tall screens")
		route.camera.move_to(10000)
		route._place()
		expect(route.markers[0].visible and route.camera.offset < 110, "dynamic bottom")
		click(route.locate.get_global_rect().get_center())
		expect(route.markers[9].visible, "locate with inset")
		expect(root.get_visible_rect().encloses(route.markers[9].get_global_rect()), "tall window")
	game.queue_free()
	await process_frame
	await create_timer(0.45,true,false,true).timeout
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(path+suffix)
	print("Map failures: ",failures)
	quit(int(failures>0))
