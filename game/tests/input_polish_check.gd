extends SceneTree

const Rules = preload("res://board/fold_rules.gd")
const Table = preload("res://board/hint_table.gd")
const Store = preload("res://board/progress_store.gd")
var game
var failed := 0
var moves := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
		push_error(label)

func touch(at: Vector2, down: bool, id := 0, interrupted := false) -> void:
	var e := InputEventScreenTouch.new()
	e.position = at
	e.pressed = down
	e.index = id
	e.canceled = interrupted
	root.push_input(e,true)

func drag(at: Vector2, id := 0) -> void:
	var e := InputEventScreenDrag.new()
	e.index = id
	e.position = at
	root.push_input(e,true)

func center(cell: Vector2i) -> Vector2:
	var b = game.board
	return b.get_global_transform_with_canvas() * (b.board_rect().position + (Vector2(cell)+Vector2.ONE*0.5)*b.tile())

func controls() -> void:
	var p := center(Vector2i(1,1))
	var right := p + Vector2(40,0)
	touch(p,true)
	drag(p+Vector2(19,0))
	check(game.gesture.direction==Vector2i.RIGHT,"short slide")
	drag(right)
	drag(p+Vector2(30,39))
	check(game.gesture.direction==Vector2i.RIGHT,"axis hysteresis")
	drag(p+Vector2(0,40))
	check(game.gesture.direction==Vector2i.DOWN,"intentional turn")
	touch(right,false)
	check(game.session.history.is_empty(),"release cannot substitute unseen fold")
	if game.animating: return
	var mouse := InputEventMouseButton.new()
	mouse.device = InputEvent.DEVICE_ID_EMULATION
	mouse.position = p
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	root.push_input(mouse,true)
	check(not game.gesture.active,"ignore emulated mouse")
	for cause in ["background","pause","interrupted","return","outside"]:
		touch(p,true)
		drag(right)
		check(game.candidate.get("valid",false),cause+" preview")
		touch(p,true,1)
		drag(p+Vector2.UP*60,1)
		touch(p,false,1)
		check(game.gesture.active and game.gesture.direction==Vector2i.RIGHT,"second finger")
		match cause:
			"background":
				game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
				game.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
			"pause":
				game._pause()
				touch(p,true)
				check(not game.gesture.active,"modal captures input")
				game._resume_game()
			"interrupted": touch(right,false,0,true)
			"return": touch(p,false)
			"outside": drag(Vector2(-2,-2))
		touch(right,false)
		check(not game.gesture.active and game.candidate.is_empty() and game.session.history.is_empty(),cause)
	var empty := center(Vector2i(1,0))
	# Synthetic stacks exercise all cycle lengths without changing a level resource.
	var layers: Array = game.session.state.stacks[Vector2i(1,1)]
	var saved := layers.duplicate()
	for count in [2,3,4]:
		layers.assign(range(count))
		for n in count:
			touch(p,true)
			touch(p+Vector2(4,2),false)
			var expected := posmod(count-2-n,count)
			check(game.selection==expected,"tap cycle")
			touch(empty,true)
			touch(empty,false)
			check(game.selection==expected,"empty tap retains layer")
			touch(p,true)
			check(game.gesture.paper==expected,"immediate drag")
			drag(right)
			touch(p,false)
			check(game.selection==expected,"cancel retains selection")
		game.selection = Rules.AUTO
	layers.assign(saved)

func edges_and_release() -> void:
	game._open_level(4)
	await process_frame
	await process_frame
	var edge: Vector2 = center(Vector2i(3,2)) - Vector2.DOWN * game.board.tile() * 0.5
	touch(edge - Vector2.DOWN * 3, true)
	check(not game.gesture.active, "bridge hole cannot capture adjacent paper")
	touch(edge, false, 0, true)
	touch(edge + Vector2.DOWN * 3, true)
	check(game.gesture.active and game.gesture.cell == Vector2i(3,2), "bridge paper edge")
	touch(edge, false, 0, true)

	game._open_level(0)
	await process_frame
	await process_frame
	var p := center(Vector2i(1,1))
	var end := p + Vector2.RIGHT * 40
	touch(p, true)
	drag(end)
	check(game.candidate.get("valid",false), "preview before return")
	drag(p)
	check(game.candidate.is_empty(), "return clears preview")
	touch(end, false)
	check(game.session.history.is_empty() and not game.gesture.active, "release cannot revive canceled preview")
	if failed: return
	touch(p, true)
	drag(end)
	drag(p)
	drag(end)
	check(game.candidate.get("valid",false), "new drag after return restores preview")
	touch(p, false)

func run() -> void:
	root.size = Vector2i(430,820)
	game = preload("res://scenes/game.tscn").instantiate()
	var path := "user://input-%d.json"%OS.get_process_id()
	game.store = Store.new(game.levels,path)
	root.add_child(game)
	game.pixel_nodes.level_map.skip_intro()
	for id in game.tutorials.guides: game.tutorials.read_ids[id]=true
	for level in game.levels: game.completed_ids[level.id]=true
	game._open_level(0)
	await process_frame
	await process_frame
	controls()
	await edges_and_release()
	if failed:
		quit(1)
		return
	game._open_atlas()
	check(game.modal=="atlas","open atlas")
	game.atlas.back()
	check(game.modal=="","return from atlas")
	game._open_tutorial(true)
	check(game.modal=="tutorial","open lesson")
	game.tutorials.close()
	if game.modal=="pause": game._resume_game()
	check(game.modal=="","return from lesson")
	touch(center(Vector2i(1,1)),true)
	check(game.gesture.active,"capture after lesson")
	game._open_level(1)
	check(not game.gesture.active,"switch level")
	for i in 36:
		if i < 30:
			game._open_level(i)
		else:
			game.challenges.show(i-30,game)
		await process_frame
		await process_frame
		await route(i)
		if failed: break
		game._leave_result()
	print("Input routes: ",moves," folds, failures ",failed)
	for player in game.find_children("*","AudioStreamPlayer",true,false):
		player.stop()
	await process_frame
	game.challenges.store.clear()
	game.queue_free()
	await process_frame
	# The mixer runs on wall time, even when --fixed-fps accelerates the test.
	var release_until := Time.get_ticks_msec() + 300
	while Time.get_ticks_msec() < release_until:
		OS.delay_msec(5)
		await process_frame
	Store.new([],path).clear_progress()
	quit(int(failed>0))

func route(index: int) -> void:
	var s = game.session
	var title: String = game.levels[game.level_index].title
	check(not s.won() and game.modal=="",title+" playable")
	while not s.won() and failed==0:
		var h: Dictionary = game.hint_table.suggest(game.level_index,s.state,s.history)
		check(h.has("paper"),title+" missing hint")
		if failed: return
		var p := center(h.cell)
		for tap in 4:
			if Rules.paper_at(s.state,h.cell,game.selection)==h.paper: break
			touch(p,true)
			touch(p,false)
		var end := p + Vector2(h.direction)*20.0
		var before: int = s.history.size()
		var expected := Table.state_key(s.preview(h.paper,h.cell,h.direction).state)
		touch(p,true)
		check(game.gesture.active and game.gesture.paper==h.paper,title+" capture")
		if moves%2==0:
			drag(p+Vector2(h.direction)*5.0)
			check(game.candidate.is_empty(),title+" jitter")
			drag(end)
			check(game.candidate.get("valid",false) and Table.state_key(game.candidate.state)==expected,title+" preview")
		touch(end,false)
		# A second swipe during playback must never queue a fold.
		touch(p,true)
		drag(end)
		touch(end,false)
		# Match animation time even when headless rendering runs above 60 FPS.
		var remaining := 10.0
		while game.animating and remaining > 0.0:
			await process_frame
			remaining -= game.get_process_delta_time()
		check(not game.animating and not game.gesture.active and game.selection==Rules.AUTO,title+" unlock")
		check(s.history.size()==before+1 and Table.state_key(s.state)==expected,title+" single commit")
		if index==1 and before==0 and moves==1:
			game._undo()
			game._undo()
			game._restart()
			check(s.history.is_empty() and game.selection==Rules.AUTO and not game.gesture.active,"undo/restart")
		moves+=1
