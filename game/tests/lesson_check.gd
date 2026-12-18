extends SceneTree
const Store = preload("res://board/progress_store.gd")
const Rules = preload("res://board/fold_rules.gd")
var game
var failures := 0
var checks := 0


func _initialize() -> void:
	run.call_deferred()
	create_timer(40).timeout.connect(func(): quit(1))


func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func snap(id: String) -> void:
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		var path := ProjectSettings.globalize_path("res://../deliverables/lessons/")
		DirAccess.make_dir_recursive_absolute(path)
		root.get_texture().get_image().save_png(path+id+".png")


func point(cell: Vector2i) -> Vector2:
	return game.board.get_global_transform_with_canvas() * game.board._center(cell)


func fold(cell: Vector2i, direction: Vector2i) -> void:
	var start := point(cell)
	var end: Vector2 = start + Vector2(direction)*game.board.tile()*0.42
	game._touch(1,start,true,false)
	game._drag(1,end)
	expect(game.candidate.get("valid",false),"valid swipe "+str(cell))
	game._touch(1,end,false,false)
	while game.animating:
		await process_frame


func run() -> void:
	root.size = Vector2i(430,820)
	var path := "user://lesson-check-%d.json" % OS.get_process_id()
	game = preload("res://scenes/game.tscn").instantiate()
	game.store = Store.new(game.levels,path)
	game.preferences.path = path+".cfg"
	root.add_child(game)
	game.pixel_nodes.level_map.skip_intro()
	var book = game.atlas
	var manager = game.tutorials
	for i in 2:
		game.completed_ids[game.levels[i].id] = true
	game._open_level(2)
	await process_frame
	await process_frame
	expect(game.modal=="" and game.coach.lesson==2,"start with color coach only")
	await fold(Vector2i(1,0),Vector2i.DOWN)
	await fold(Vector2i(4,1),Vector2i.LEFT)
	expect(game.modal=="tutorial" and manager.card.demo.player.guide.id=="layers","first overlap teaches layers immediately")
	expect(not game.pixel_nodes.toast.visible and "重叠" in manager.card.note.text,"one combined lesson")
	if game.modal=="tutorial":
		manager.card.demo.player.seek(manager.card.demo,1.4)
		await snap("layers")
		game._back()
		expect(game.board.help_cell==Rules.NONE and game.board.help_direction==Vector2i.ZERO,"teach layer control without revealing solution")
		await snap("switch")
	expect(game.store.load_progress().read_guides.has("layers"),"save acknowledgement")
	expect(game.session.history.size()==2 and game.modal=="","resume at first overlap")
	await fold(Vector2i(1,1),Vector2i.RIGHT)
	expect(game.session.history.size()==3 and game.modal=="","no duplicate when next fold is buried")
	var tap := point(Vector2i(2,1))
	game._touch(1,tap,true,false)
	game._touch(1,tap,false,false)
	expect(game.selection==Rules.ORANGE,"select lower paper")
	await fold(Vector2i(2,1),Vector2i.RIGHT)
	expect(game.session.won(),"finish with buried orange")
	game._open_level(2)
	game._pause()
	await process_frame
	await process_frame
	await snap("pause")
	var snapshot := FileAccess.get_file_as_string(path)
	game.overlay_actions.get_child(1).pressed.emit()
	for id in ["colors","overlap","layers"]:
		expect(game.modal=="tutorial" and manager.card.demo.player.guide.id==id,"replay "+id)
		manager.advance()
	expect(game.modal=="pause" and snapshot==FileAccess.get_file_as_string(path),"review preserves save")
	game._close_dialog()
	for i in 6:
		game.completed_ids[game.levels[i].id] = true
	game._open_level(6)
	expect(game.modal=="","no duplicate lesson in 7")
	manager.read_ids.erase("layers")
	manager.read_ids["overlap"] = true # Old saves may have seen just the toast.
	game._open_level(2)
	await process_frame
	await process_frame
	await fold(Vector2i(1,0),Vector2i.DOWN)
	await fold(Vector2i(1,1),Vector2i.RIGHT)
	expect(game.modal=="tutorial" and manager.card.demo.player.guide.id=="layers","teach even when the next fold is visible")
	manager.close()
	game._undo()
	await fold(Vector2i(1,1),Vector2i.RIGHT)
	expect(game.modal=="" and manager.read_ids.has("layers"),"undo and repeat overlap stays quiet")
	manager.read_ids.erase("layers")
	game._open_level(3)
	manager.close()
	await process_frame
	await process_frame
	var start := point(Vector2i(0,2))
	var end: Vector2 = start + Vector2.DOWN*game.board.tile()*0.42
	game._touch(1,start,true,false)
	game._drag(1,end)
	game._touch(1,end,false,false)
	expect(game.hint_label.text.contains("折窄") and game.session.history.is_empty(),"gap advice before bridge")
	game._open_level(6)
	expect(game.modal=="tutorial" and manager.card.demo.player.guide.id=="layers","fallback at 7")
	manager.close()
	game.completed_ids[game.levels[6].id] = true
	game._open_level(7)
	expect(game.modal=="tutorial" and manager.queue.size()==1 and manager.card.demo.player.guide.id=="vine","one plate lesson")
	expect(manager.card.note.text.contains("没有目标格") and not manager.card.note.text.contains("黄纸"),"explain optional targets without naming a color")
	await snap("helper-intro")
	manager.close()
	await process_frame
	await snap("helper-board")
	expect(book.index.advanced("wheel").is_empty(),"unseen technique stays locked")
	for l in game.levels:
		book.index.visit(l.id)
		if not l.state.get("helpers",{}).is_empty():
			book.index.focus_level(l,l.state)
			expect("辅助纸" not in book.index.relevant,l.id+" no automatic helper hint")
		game.completed_ids[l.id] = true
		expect(not manager.available(l,true).is_empty(),l.id+" review")
	game._open_level(14)
	expect(game.modal=="" and game.pixel_nodes.toast.visible and "逆时针" in game.hint_label.text,
		"15 introduces the reverse current without a modal")
	game._open_level(14)
	expect(not game.pixel_nodes.toast.visible,"15 does not repeat the notice")
	for i in [15,16,23]:
		game._open_level(i)
		var board = manager.card.demo
		var player = board.player
		expect(game.modal=="tutorial" and manager.queue.size()==1,"one wind or wave card")
		board.set_process(false)
		if i==23:
			expect(player.clips.size()==1 and manager.card.note.text.contains("重叠"),"gust reminder")
			await snap("gust-reminder")
		else:
			expect(player.clips.size()==2,"two wave examples")
			if i==15:
				player.seek(board,0.6)
				await snap("wave-first")
			var second: Dictionary = player.clips[1]
			player.seek(board,second.start_time+second.length-0.15)
			expect(board.goals==second.goals and board.state==second.after,"follow-up board")
			expect(manager.card.stamp.grade==second.before.wave.grade,"follow-up grade")
			if i==15:
				expect(board.state.stacks.get(Vector2i(4,1))==[0] and board.state.stacks.get(Vector2i(5,1))==[1],"push without stacking")
			else:
				expect(board.state.stacks.get(Vector2i(3,1))==[0] and board.state.stacks.get(Vector2i(4,1))==[1],"pinned orange stops cyan")
			await snap("wave-relay" if i==15 else "reef-stop")
			player.seek(board,player.duration+0.4)
			expect(board.state==player.clips[0].before and board.goals==player.goals and manager.card.stamp.grade==player.clips[0].before.wave.grade,"loop restores first demo")
			player.seek(board,second.start_time+second.landing+0.1)
		manager.close()
		expect(board.player==null and game.session.history.is_empty(),"close during demo")
	expect(not manager.read_ids.has("incoming"),"relay review stays independent")
	for i in [13,16,18,24,25,27,28]:
		game._open_level(i)
		if game.modal=="tutorial":
			manager.close()
		if i in [24,25]:
			expect(not game.pixel_nodes.toast.visible,"no unsolicited sky clue")
			game._request_hint()
			expect(game.hint_label.text.contains("断崖" if i==24 else "雷云"),"sky clue on demand")
			if i==25:
				continue
		game._open_atlas()
		book.open_related(book.index.relevant.front())
		var expected: String = {13:"cutwall",16:"reef",18:"incoming",24:"stop",27:"wheel_range",28:"ride"}[i]
		expect(book.demo.player!=null and book.demo.player.guide.id==expected,"advanced "+expected)
		await process_frame
		await create_timer(0.35).timeout
		await snap(expected)
		if book.lesson_tabs.size()==(3 if i in [16,18,24] else 2):
			if i in [16,18,24]:
				book.lesson_tabs[2].pressed.emit()
				var relay = book.demo.player
				expect(relay.guide.id=="incoming" and relay.clips[0].fold.wave.groups.map(func(g):return g.distance)==[2,1],"relay page")
			book.lesson_tabs[0].pressed.emit()
			expect(book.demo.player.guide.id!=expected,"basic page")
			if i==16:
				var basic = book.demo.player
				expect(basic.clips.size()==2,"wave relay in atlas")
				basic.seek(book.demo,basic.duration-0.9)
				await snap("wave-atlas")
			book.lesson_tabs[2 if i==18 else 1].pressed.emit()
			expect(book.demo.player.guide.id==expected,"return to advanced")
		else:
			expect(false,"missing tabs")
		book.dismiss()
	game.game_audio.set_music(false)
	for effect in game.game_audio.effects:
		effect.stop()
	await create_timer(2.5).timeout
	OS.delay_msec(200)
	game.queue_free()
	await process_frame
	for suffix in ["",".tmp",".bak",".atlas.cfg",".cfg"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(path+suffix)
	print("Lesson checks ",checks," failures ",failures)
	quit(int(failures>0))
