extends SceneTree

const Rules = preload("res://board/fold_rules.gd")
const Session = preload("res://board/session.gd")
const Gesture = preload("res://input/fold_gesture.gd")
const Catalog = preload("res://levels/catalog.gd")
const Game = preload("res://scenes/game.tscn")
const ROUTES := [
	[[0, 2, 2, Vector2i.DOWN]],
	[[0, 2, 2, Vector2i.RIGHT], [1, 3, 5, Vector2i.UP]],
	[[0, 3, 2, Vector2i.RIGHT], [0, 4, 3, Vector2i.UP]],
	[[1, 2, 2, Vector2i.RIGHT], [1, 2, 3, Vector2i.DOWN]],
	[[0, 1, 5, Vector2i.LEFT], [1, 2, 2, Vector2i.RIGHT],
		[0, 1, 3, Vector2i.RIGHT], [1, 2, 3, Vector2i.RIGHT]],
]

var failures := 0
var assertions := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if "--demo" in OS.get_cmdline_user_args():
		await _screen_routes([0, 3, 4], true)
	else:
		_rule_edges()
		_gesture_edges()
		_level_routes()
		await _screen_routes([0, 1, 2, 3, 4], false)
		await _screen_cancel()
	print("Fold checks: %d, failures: %d" % [assertions, failures])
	quit(1 if failures else 0)


func _expect(condition: bool, message: String) -> void:
	assertions += 1
	if not condition:
		failures += 1
		push_error(message)


func _at(row: int, col: int) -> Vector2i:
	return Vector2i(col - 1, row - 1)


func _rule_edges() -> void:
	var size := Vector2i(7, 6)
	var center := _at(3, 4)
	for direction: Vector2i in Rules.DIRECTIONS:
		var state := Rules.new_state(size, [center, center - direction, center + direction], [])
		var result := Rules.resolve_fold(state, 0, center, direction)
		_expect(result.valid and result.state.stacks.keys().size() == 2
			and result.state.stacks.has(center + 2 * direction), "Mirror/merge: %s" % direction)
		_expect(state.stacks.size() == 3, "Preview may not mutate its input")
	var edge := Rules.new_state(size, [_at(2, 1), _at(2, 2), _at(2, 3)], [])
	_expect(Rules.resolve_fold(edge, 0, _at(2, 2), Vector2i.LEFT).reason == "out_of_bounds", "Reject entire out-of-bounds fold")
	var one_side := Rules.resolve_fold(edge, 0, _at(2, 3), Vector2i.DOWN)
	_expect(not one_side.valid and one_side.reason == "one_side", "Require stationary side")

	var entry := _at(2, 3)
	var outlet := _at(5, 3)
	var start := _at(2, 2)
	var orange := [start, entry, outlet]
	var cyan := [entry, _at(2, 4)]
	var state := Rules.new_state(size, cyan, orange, outlet, 0, entry, outlet)
	var moved := Rules.resolve_fold(state, 1, start, Vector2i.RIGHT)
	_expect(moved.transfer_from == entry and moved.transfer_to == outlet, "One cell transfers")
	_expect(moved.state.stacks[entry] == [0, 1], "Existing orange and its order stay at entrance")
	_expect(moved.state.stacks[outlet] == [1], "Outlet skips cutter during transfer")
	state = Rules.new_state(size, cyan, orange, entry, 0, entry, outlet)
	moved = Rules.resolve_fold(state, 1, start, Vector2i.RIGHT)
	_expect(moved.cuts.has(entry) and moved.transfer_from == Rules.NONE, "Cutter wins over portal")
	_expect(moved.state.stacks[entry] == [0, 1], "Cut spares stationary layers")
	state = Rules.new_state(size, cyan, [_at(2, 4)], Rules.NONE, 0, entry, outlet)
	moved = Rules.resolve_fold(state, 0, entry, Vector2i.RIGHT)
	_expect(moved.state.entry == _at(2, 4) and moved.transfer_from == Rules.NONE, "Portal moves without sending itself")
	_expect(moved.state.stacks[_at(2, 4)] == [1, 0], "Arriving same color merges and moves to top")
	state.cutter = _at(2, 4)
	moved = Rules.resolve_fold(state, 0, entry, Vector2i.RIGHT)
	_expect(moved.state.entry == Rules.NONE and moved.state.stacks[_at(2, 4)] == [0, 1],
		"Cut removes the moving portal but spares stationary stack")


func _gesture_edges() -> void:
	var gesture := Gesture.new()
	var state := Rules.new_state(Vector2i(7, 6), [Vector2i.ONE], [Vector2i.ONE])
	var bounds := Rect2(0, 0, 7, 6)
	var start := Vector2(1.5, 1.5)
	_expect(gesture.begin(1, start, state, Rules.AUTO) and gesture.paper == 1, "Auto picks top")
	_expect(not gesture.release(1, start, bounds), "Tap does not fold")
	_expect(gesture.begin(1, start, state, 0) and gesture.paper == 0, "Explicit picks bottom")
	_expect(not gesture.begin(2, start, state, 1), "Second finger cannot replace first")
	gesture.drag(2, start + Vector2.RIGHT, bounds)
	_expect(gesture.direction == Vector2i.ZERO and not gesture.release(2, start, bounds), "Second finger cannot drag or commit")
	gesture.drag(1, start + Vector2(0.5, 0.5), bounds)
	_expect(gesture.direction == Vector2i.ZERO, "Diagonal is ambiguous")
	gesture.drag(1, start + Vector2(0.5, 0.1), bounds)
	_expect(gesture.direction == Vector2i.RIGHT, "Horizontal threshold")
	gesture.drag(1, start + Vector2.UP, bounds)
	_expect(gesture.direction == Vector2i.RIGHT, "Direction locks until reset")
	gesture.drag(1, start + Vector2(0.1, 0.1), bounds)
	_expect(gesture.direction == Vector2i.ZERO, "Returning inside reset radius clears direction")
	gesture.drag(1, start + Vector2.UP, bounds)
	_expect(gesture.direction == Vector2i.UP, "Can choose again")
	gesture.drag(1, Vector2(-0.01, 1), bounds)
	_expect(not gesture.release(1, start + Vector2.UP, bounds), "Leaving board aborts gesture")
	gesture.begin(1, start, state, Rules.AUTO)
	gesture.drag(1, start + Vector2.RIGHT, bounds)
	gesture.cancel()
	_expect(not gesture.release(1, start + Vector2.RIGHT, bounds), "System cancellation aborts gesture")


func _level_routes() -> void:
	var levels := Catalog.all()
	for i in levels.size():
		var level := levels[i]
		var session := Session.new(level)
		var initial := _key(session.state)
		var transfers := 0
		for step: Array in ROUTES[i]:
			var cell := _at(step[1], step[2])
			_expect(Rules.paper_at(session.state, cell) == step[0], "Route is playable in auto mode")
			var preview := session.preview(step[0], cell, step[3])
			var before := _key(session.state)
			_expect(session.commit(preview), "Route commits")
			_expect(_key(session.state) == _key(preview.state), "Commit uses previewed result")
			_expect(session.undo() and _key(session.state) == before, "Undo restores all state")
			_expect(not session.commit(preview), "Stale previews cannot commit")
			session.commit(session.preview(step[0], cell, step[3]))
			if preview.transfer_from != Rules.NONE:
				transfers += 1
		_expect(session.won(), "Level %d clears" % (i + 1))
		if i == 4:
			_expect(transfers == 2, "The finale route uses two transfers")
			var without_cut := level.duplicate(true)
			without_cut.state.cutter = Rules.NONE
			_expect(_shortest(without_cut) == 5, "Finale without cutter takes five")
			_expect(_shortest(level, 1) == -1, "Finale cannot reach goal with at most one transfer")
		var shortest := _shortest(level)
		_expect(shortest == level.minimum, "Level %d minimum is %d" % [i + 1, level.minimum])
		print("Level %d minimum: %d" % [i + 1, shortest])
		session.restart()
		_expect(_key(session.state) == initial and session.history.is_empty(), "Restart resets state and step count")


func _key(state: Dictionary) -> String:
	var cells: Array = state.stacks.keys()
	cells.sort()
	var fields := PackedStringArray([str(state.entry)])
	for cell: Vector2i in cells:
		fields.append("%d,%d:%s" % [cell.x, cell.y, str(state.stacks[cell])])
	return "|".join(fields)


func _shortest(level: Dictionary, transfer_limit: int = -1) -> int:
	var frontier := [[level.state, 0]]
	var seen := {_key(level.state) + ":0": true}
	var depth := 0
	while not frontier.is_empty():
		var following := []
		for item: Array in frontier:
			var state: Dictionary = item[0]
			if Rules.matches(state, level.goals):
				return depth
			for cell: Vector2i in state.stacks:
				for paper: int in state.stacks[cell]:
					for direction: Vector2i in Rules.DIRECTIONS:
						var move := Rules.resolve_fold(state, paper, cell, direction)
						if not move.valid:
							continue
						var count: int = item[1]
						if transfer_limit >= 0 and move.transfer_from != Rules.NONE:
							count += 1
						if transfer_limit >= 0 and count > transfer_limit:
							continue
						var key := _key(move.state) + ":" + str(count)
						if not seen.has(key):
							seen[key] = true
							following.append([move.state, count])
		frontier = following
		depth += 1
	return -1


func _screen_routes(indices: Array, demo: bool) -> void:
	var game = Game.instantiate()
	root.add_child(game)
	await process_frame
	for index: int in indices:
		game._select_level(index)
		await process_frame
		if demo:
			await create_timer(0.85).timeout
		for step: Array in ROUTES[index]:
			var point: Vector2 = game.board.board_rect().position + (Vector2(_at(step[1], step[2])) + Vector2(0.5, 0.5)) * game.board.tile()
			var start: Vector2 = game.board.get_global_transform_with_canvas() * point
			var end: Vector2 = start + Vector2(step[3]) * game.board.tile() * 0.4
			_send_touch(start, true)
			await process_frame
			var motion := InputEventScreenDrag.new()
			motion.index = 1
			motion.position = end
			root.push_input(motion, true)
			await process_frame
			_expect(game.candidate.get("valid", false), "Screen gesture previews a valid fold")
			if demo:
				await create_timer(0.85).timeout
			_send_touch(end, false)
			await create_timer(0.50).timeout
		_expect(game.session.won(), "Screen route clears level %d" % (index + 1))
		if demo:
			await create_timer(1.05).timeout
	game.queue_free()
	await process_frame


func _screen_cancel() -> void:
	var game = Game.instantiate()
	root.add_child(game)
	await process_frame
	var center: Vector2 = game.board.board_rect().position + Vector2(1.5, 1.5) * game.board.tile()
	var point: Vector2 = game.board.get_global_transform_with_canvas() * center
	var end: Vector2 = point + Vector2.DOWN * game.board.tile() * 0.40
	for system_pause in [false, true]:
		_send_touch(point, true)
		var drag := InputEventScreenDrag.new()
		drag.index = 1
		drag.position = end
		root.push_input(drag, true)
		_expect(game.candidate.get("valid", false), "Cancellation starts with a visible fold")
		if system_pause:
			game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		else:
			_send_touch(end, false, true)
		_send_touch(end, false)
		_expect(game.session.history.is_empty() and game.candidate.is_empty(), "App cancellation drops preview without committing")
	game.queue_free()
	await process_frame


func _send_touch(point: Vector2, down: bool, canceled: bool = false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 1
	event.position = point
	event.pressed = down
	event.canceled = canceled
	root.push_input(event, true)
