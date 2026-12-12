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
