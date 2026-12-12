extends SceneTree

const Lab = preload("res://tests/blower_lab.tscn")
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func run() -> void:
	var lab = Lab.instantiate()
	root.add_child(lab)
	await process_frame
	var board = lab.board
	var count := 0
	for way in 4:
		for power in range(1,4):
			for variant in 3:
				for shape in 4:
					for gap in 4:
						board.setup(way, power, variant, shape, gap)
						count += 1
						var context := str([way, power, variant, shape, gap])
						check(board.travel == 0 and board.lift == 0, "reset " + context)
						check(board.state.stacks.size() == [4,1,4,2][shape], "area " + context)
						check(board.still.size() == int(shape == 3), "split " + context)
						var previous := 0.0
						for step in 31:
							board.sample_time(board.duration() * step / 30.0)
							check(board.travel >= previous and board.travel <= power, "travel " + context)
							previous = board.travel
							if board.elapsed < board.contact():
								check(board.lift == 0 and board.travel == 0, "early " + context)
						board.sample_time(board.contact()+0.10)
						check(board.lift > 0.8 and board.travel == 0, "lift " + context)
						board.sample_time(board.duration()+1)
						check(board.travel == power and board.lift == 0, "settle " + context)
						for cell: Vector2i in board.state.stacks:
							var end := cell + Vector2i(board.axis) * power
							check(Rect2i(0,0,7,6).has_point(end) and not board.still.has(end), "bounds " + context)
	for theme in 2:
		lab.theme_choice.select(theme)
		for way in 4:
			for grade in range(1,4):
				for shape in 4:
					for gap in 4:
						count += 1
						board.setup(way, grade, 1, shape, gap, theme)
						var push = board.push
						var before: Dictionary = board.state.duplicate(true)
						check(push != null and push.cells.size() == [4,1,4,2][shape], "selected piece")
						check(push.stationary.size() == int(shape==3), "independent paper")
						check(push.flow.gap == board.gap, "rim to contact")
						push.paused = false
						push.armed = true
						push.advance(0.26)
						check(push.light == 1 and push.flow.elapsed < 0, "cue only")
						push.armed = false
						push.advance(0.26)
						check(push.light == 0 and push.flow.travel == 0, "cancel cue")
						push.start()
						var previous := 0.0
						for step in 32:
							push.advance(board.duration()/31.0)
							var flow = push.flow
							if flow.elapsed < flow.contact():
								check(flow.lift == 0 and flow.travel == 0, "no early push")
							check(flow.travel >= previous and flow.travel <= grade, "continuous travel")
							previous = flow.travel
						check(push.flow.travel == grade and push.flow.lift == 0, "settled")
						check(board.state == before, "animation preserves rules and occupancy")
						for cell: Vector2i in push.cells:
							var dest: Vector2i = cell + board.DIRS[way] * grade
							check(Rect2i(Vector2i.ZERO,board.state.size).has_point(dest), "final cell in bounds")
		lab._reset()
		lab._toggle_cue()
		check(board.push.armed, "cue button arms")
		lab._toggle_cue()
		check(not board.push.armed, "cue button cancels")
		lab._action("吹风")
		lab._action("单帧")
		check(lab.paused and board.elapsed > 0, "themed single step")
		lab._action("重置")
		check(board.elapsed < 0 and not board.push.armed, "themed reset")
	board.setup(1,2,1,1,1,0)
	var hit := Vector2i(3,1)
	check(not board.prepare_push(hit, Vector2i.ZERO, 1), "invalid direction")
	check(not board.prepare_push(hit, Vector2i.DOWN, 4), "invalid power")
	board.state.holes = {Vector2i(3,2):true}
	check(not board.prepare_push(hit, Vector2i.DOWN, 2), "invalid path")
	board.state.holes.clear()
	board.state.stacks[hit] = [0,1]
	check(board.prepare_push(hit, Vector2i.DOWN, 1, 1) and board.push.stationary[hit] == [0], "orange on cyan")
	board.state = board.state.duplicate(true)
	await process_frame
	await process_frame
	check(board.push == null, "state change clears stale presentation")
	lab.theme_choice.select(2)
	lab._reset()
	lab._action("吹风")
	lab._action("单帧")
	var paused_at: float = board.elapsed
	lab._process(0.25)
	check(paused_at > 0 and board.elapsed == paused_at, "pause")
	lab._action("暂停 / 继续")
	lab.choices[5].select(2)
	lab._process(0.4)
	check(is_equal_approx(board.elapsed, paused_at + 0.1), "quarter speed")
	lab._action("重置")
	check(board.elapsed < 0 and board.lift == 0, "reset button")
	print("Blower cases: ", count, " failures: ", failures)
	quit(int(failures > 0))
