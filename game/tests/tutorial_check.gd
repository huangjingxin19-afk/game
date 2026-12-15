extends SceneTree

const Game = preload("res://scenes/game.tscn")
const Store = preload("res://board/progress_store.gd")
const Rules = preload("res://board/fold_rules.gd")
const Player = preload("res://tutorial/tutorial_player.gd")
var path := "user://guide-check-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
var capture := ""
var checks := 0
var failures := 0
var game


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			capture = arg.trim_prefix("--capture=")
			DirAccess.make_dir_recursive_absolute(capture)
	run.call_deferred()


func expect(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		push_error(note)
		failures += 1


func spawn(test_card := true) -> void:
	game = Game.instantiate()
	# Exercise the popup lifecycle in isolation without changing the campaign.
	if test_card:
		game.levels[0].tutorial_ids.assign(["fold_goal"])
	game.store = Store.new(game.levels, path)
	root.add_child(game)
	await process_frame
	await process_frame


func click(button: Button) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = button.get_global_rect().get_center()
		event.pressed = down
		root.push_input(event,true)


func touch(point: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = point
	event.index = 1
	event.pressed = down
	root.push_input(event, true)


func checkpoint(name: String) -> void:
	await process_frame
	if capture.is_empty():
		return
	await RenderingServer.frame_post_draw
	expect(root.get_texture().get_image().save_png(capture.path_join(name+".png")) == OK, name)


func record() -> void:
	game.pixel_nodes.level_map.skip_intro()
	click(game.home_start)
	await process_frame
	expect(game.modal=="" and game.coach.lesson==0,"direct entry")
	var point: Vector2 = game.board.get_global_transform_with_canvas()*game.board._center(Vector2i(1,1))
	var tip: Vector2 = game.board.get_global_transform_with_canvas()*game.board._center(Vector2i(2,1))
	if capture.is_empty():
		touch(point,true)
		await process_frame
		touch(point,false)
		await process_frame
		await process_frame
		expect(not game.coach.visible and game.session.history.is_empty(),"tap yields without a fold")
		await create_timer(1.7).timeout
		expect(game.coach.pointing,"gesture resumes after idle")
	for i in 186:
		if i==72:
			expect(game.coach.pointing and game.session.history.is_empty(),"idle demonstration never plays")
		if i==100:
			touch(point,true)
		if i==109:
			expect(game.gesture.active and not game.coach.pointing and game.coach.text.text=="向右滑动","take over")
		if i>=112 and i<=129:
			var motion := InputEventScreenDrag.new()
			motion.index = 1
			motion.position = point.lerp(tip,(i-112)/17.0)
			root.push_input(motion,true)
		if i==139:
			expect(game.coach.text.text=="松开手指，完成折叠" and game.session.history.is_empty(),"release instruction")
			touch(tip,false)
		await checkpoint("%03d" % i)
	if capture.is_empty() and game.animating:
		await create_timer(1.5).timeout
	expect(game.session.won() and game.session.history.size()==1 and game.modal=="result","real fold")
	game._restart()
	await checkpoint("replay")
	expect(game.coach.lesson==-1 and not game.coach.visible,"already completed")
	game._open_level(1)
	await checkpoint("second")
	game.coach.elapsed=5.1
	await checkpoint("idle")
	await process_frame
	expect(game.modal=="" and not game.coach.pointing and not game.coach.visible,"second puzzle stays independent")
	game.completed_ids[game.levels[1].id]=true
	game._open_level(2)
	await checkpoint("cyan")
	await process_frame
	expect(game.modal=="" and game.coach.highlight==0,"cyan pairing")
	game.coach.elapsed=2.7
	await checkpoint("orange")
	await process_frame
	expect(game.coach.highlight==1,"orange pairing")
	game._pause()
	await process_frame
	await process_frame
	expect(not game.coach.visible,"pause hides guide")


func cleanup() -> void:
	game.queue_free()
	await process_frame
	for suffix in ["",".bak",".tmp",".atlas.cfg"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(path+suffix)


func run() -> void:
	await spawn(false)
	await record()
	await cleanup()
	capture = ""
	var old_file := FileAccess.open(path, FileAccess.WRITE)
	old_file.store_string(JSON.stringify({"version":5,"completed_levels":[],"current_level_id":"level_001",
		"layout_revision":1,"paper":-1,"moves":[]}))
	old_file.close()
	await spawn()
	expect(game.session != null and game.tutorials.read_ids.is_empty(), "existing v5 without guide field")
	game.pixel_nodes.level_map.skip_intro()
	click(game.home_start)
	await process_frame
	var card = game.tutorials.card
	var demo = card.demo
	expect(game.modal == "tutorial" and card.visible, "first entry")
	expect(card.get_global_rect().encloses(card.continue_button.get_global_rect()),"visible primary button")
	expect(card.get_global_rect().encloses(card.close_button.get_global_rect()),"visible close button")
	expect(game.board.tutorial_cell == Rules.NONE, "no static arrow behind card")
	expect(game.pause_button.disabled and game.hint_button.disabled, "controls locked")
	var snapshot: Dictionary = game.session.state.duplicate(true)
	var saved := FileAccess.get_file_as_string(path)
	var point: Vector2 = game.board.get_global_transform_with_canvas() * game.board._center(Vector2i(1,1))
	touch(point,true)
	expect(not game.gesture.active,"touch isolation")
	game._restart()
	game._pause()
	game._request_hint()
	game._undo()
	expect(game.modal == "tutorial" and game.hint_result.is_empty(), "commands blocked")
	touch(point,false)
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.position = point
	mouse.pressed = true
	root.push_input(mouse,true)
	expect(not game.gesture.active,"mouse isolation")
	mouse.pressed = false
	root.push_input(mouse,true)
	var player = demo.player
	expect(is_equal_approx(player.duration,5.55),"timeline")
	demo.set_process(false)
	player.seek(demo,1.35)
	expect(demo.pointer_time >= 0 and not demo.success, "press")
	player.seek(demo,2.55)
	expect(demo.preview.valid and demo.motion.angle>0 and demo.pointer_time>0,"held preview")
	player.seek(demo,3.1)
	expect(not demo.animation.is_empty() and demo.animation_time > 0,"drag")
	player.seek(demo,3.7)
	expect(Rules.matches(demo.state,demo.goals) and card.check.visible,"real goal")
	player.seek(demo,5.7)
	expect(not demo.success and demo.state.stacks.size() == 3,"repeat")
	expect(game.session.state == snapshot and game.session.history.is_empty() and game.cleared == 0, "isolated")
	expect(saved == FileAccess.get_file_as_string(path),"automatic playback doesn't write")
	expect(game.store.load_progress().read_guides.is_empty(),"interrupted guide unread")
	game.queue_free()
	await process_frame
	await spawn()
	game._start_or_continue()
	await process_frame
	expect(game.modal == "tutorial","interrupted tutorial returns")
	click(game.tutorials.card.close_button)
	expect(game.modal == "" and not game.pause_button.disabled, "close early")
	expect(game.store.load_progress().read_guides.has("fold_goal"),"read flag saved")
	expect(game.session.state == snapshot and game.session.history.is_empty(),"unchanged board")
	game.queue_free()
	await process_frame
	await spawn()
	game._start_or_continue()
	await process_frame
	expect(game.modal == "", "reload read flag")
	var fold: Dictionary = game.session.preview(0,Vector2i(0,1),Vector2i.RIGHT)
	fold.paper = 0
	fold.direction = Vector2i.RIGHT
	await game._play_fold(fold)
	expect(game.session.history.size() == 1, "fold after close")
	var before := FileAccess.get_file_as_string(path)
	click(game.pause_button)
	await checkpoint("pause")
	expect(game.modal == "pause" and game.overlay_actions.get_child(1).text == "折纸图鉴","replay button")
	click(game.overlay_actions.get_child(1))
	await process_frame
	expect(game.modal == "atlas", "manual replay")
	click(game.atlas.entries["折纸"])
	await process_frame
	expect(game.atlas.item == "折纸", "book example")
	game._back()
	game._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(game.modal == "pause" and game.session.history.size() == 1 and before == FileAccess.get_file_as_string(path),"back to pause")
	game._back()
	game._undo()
	game._open_level(0)
	expect(game.modal == "", "reentry")
	game._restart()
	expect(game.modal == "", "restart after acknowledgement")
	var manager = game.tutorials
	var sample = manager.guides["fold_goal"]
	var second = sample.duplicate(true)
	second.id = "fixture_2"
	var third = sample.duplicate(true)
	third.id = "fixture_3"
	manager.guides[second.id] = second
	manager.guides[third.id] = third
	game.levels[0].tutorial_ids.assign(["missing", "fold_goal",second.id,second.id,third.id])
	game._open_level(0)
	expect(manager.queue.size()==2 and manager.card.continue_button.text=="下一条","queue order and filters")
	manager.advance()
	expect(manager.queue.front().guide.id == third.id and game.store.load_progress().read_guides.has(second.id),"next acknowledged")
	game._back()
	expect(manager.queue.is_empty() and game.store.load_progress().read_guides.has(third.id),"skip remaining")
	game.levels[0].tutorial_ids.assign(["missing"])
	game._open_level(0)
	expect(game.modal == "", "missing guide skipped")
	var invalid = sample.duplicate(true)
	invalid.steps[0].start = Vector2i.ZERO
	expect(not Player.new().prepare(invalid),"invalid step rejected")
	var multi = sample.duplicate(true)
	multi.example = preload("res://levels/forest/forest_002.tres")
	multi.steps[0].start = Vector2i(4,1)
	multi.steps[0].direction = Vector2i.LEFT
	var next = multi.steps[0].duplicate()
	next.start = Vector2i(0,1)
	next.direction = Vector2i.DOWN
	multi.steps.append(next)
	var finish = next.duplicate()
	finish.start = Vector2i(0,2)
	finish.direction = Vector2i.RIGHT
	multi.steps.append(finish)
	var sequence := Player.new()
	expect(sequence.prepare(multi) and sequence.clips.size()==3 and sequence.clips[2].fold.clear,"multi-step example")
	await cleanup()
	await spawn()
	game._start_or_continue()
	await process_frame
	click(game.tutorials.card.continue_button)
	expect(game.modal == "" and game.store.load_progress().read_guides.has("fold_goal"),"primary action")
	game.completed_ids[game.levels[0].id] = true
	game._open_level(1)
	expect(game.modal=="" and game.coach.lesson==1,"no second popup")
	game._pause()
	expect(game.modal == "pause" and game.overlay_actions.get_child(1).text=="折纸图鉴" and game.overlay_actions.get_child(2).text=="查看教学","atlas and lesson replay")
	for i in 12:
		game.completed_ids[game.levels[i].id] = true
	game._open_level(12)
	var lab = game.tutorials.card.demo
	expect(game.modal=="tutorial" and lab.player.guide.id=="split","crab first encounter")
	var initial = game.session.state.duplicate(true)
	lab.player.seek(lab,2.55)
	expect(lab.preview.cut_count==3 and lab.pointer_time>0 and not lab.scissors.active,"hold before cutting")
	lab.player.seek(lab,3.8)
	expect(lab.scissors.active,"crab starts after landing")
	lab.player.seek(lab,lab.player.duration-0.7)
	expect(lab.state.stacks.has(Vector2i(1,2)) and not lab.state.stacks.has(Vector2i(1,1)),"independent pieces")
	var partial := Player.new()
	expect(partial.prepare(game.tutorials.guides["crab"]),"partial demo")
	lab.play(partial,game.levels[12].art)
	lab.player.seek(lab,2.55)
	expect(lab.preview.cut_count==2 and lab.preview.steps.back().bites[0].vertex==Vector2i(2,2),"planned cut")
	lab.player.seek(lab,3.65)
	expect(lab.scissors.diving and lab.scissors.active,"dive past paper")
	lab.player.seek(lab,8.7)
	expect(Rules.Scissors.segment(lab.state,Vector2i(1,2)).colors==[0],"travel lane intact")
	expect(Rules.Scissors.segment(lab.state,Vector2i(2,2)).colors.is_empty(),"marked lane opens")
	lab.player.seek(lab,lab.player.duration+0.2)
	expect(not lab.scissors.active and lab.state==lab.player.clips[0].before,"loop resets")
	lab.player.seek(lab,4.7)
	game.tutorials.close()
	expect(game.session.state==initial and game.session.history.is_empty(),"mid-cut close isolated")
	await cleanup()
	# A fixed frame rate can run much faster than the audio thread during recording.
	var deadline := Time.get_ticks_msec() + 400
	while Time.get_ticks_msec() < deadline:
		await process_frame
	print("Tutorial checks: ",checks," failures: ",failures)
	quit(int(failures > 0))
