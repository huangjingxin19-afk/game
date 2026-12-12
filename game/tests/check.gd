extends SceneTree

const Rules = preload("res://board/fold_rules.gd")
const Session = preload("res://board/session.gd")
const Gesture = preload("res://input/fold_gesture.gd")
const Catalog = preload("res://levels/catalog.gd")
const Store = preload("res://board/progress_store.gd")
const HintTable = preload("res://board/hint_table.gd")
const HintSolver = preload("res://tests/hint_solver.gd")
const FoldRenderer = preload("res://presentation/fold_renderer.gd")
const BoardFeedback = preload("res://presentation/board_feedback.gd")
const Game = preload("res://scenes/game.tscn")
const ROUTES := [
	[[0, 3, 3, Vector2i.RIGHT], [0, 4, 4, Vector2i.UP]],
	[[0, 2, 2, Vector2i.RIGHT], [1, 4, 5, Vector2i.LEFT]],
	[[0, 2, 3, Vector2i.RIGHT], [0, 3, 4, Vector2i.DOWN], [0, 4, 4, Vector2i.RIGHT]],
	[[1, 2, 4, Vector2i.LEFT], [1, 3, 3, Vector2i.DOWN], [1, 6, 4, Vector2i.UP]],
	[[0, 1, 5, Vector2i.LEFT], [1, 2, 2, Vector2i.RIGHT],
		[0, 1, 3, Vector2i.RIGHT], [1, 2, 3, Vector2i.RIGHT]],
]
const ALTERNATIVES := [
	[[0, 4, 2, Vector2i.UP], [0, 3, 3, Vector2i.RIGHT]],
	[[1, 4, 5, Vector2i.LEFT], [0, 2, 2, Vector2i.RIGHT]],
	[[0, 3, 2, Vector2i.DOWN], [0, 4, 3, Vector2i.RIGHT], [0, 4, 4, Vector2i.RIGHT]],
	[[1, 2, 4, Vector2i.LEFT], [1, 1, 4, Vector2i.DOWN], [1, 3, 3, Vector2i.DOWN]],
	[[0, 1, 5, Vector2i.LEFT], [1, 2, 2, Vector2i.RIGHT], [1, 4, 3, Vector2i.UP],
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
		_animation_geometry()
		_book_landing_geometry()
		_animation_turns()
		_level_routes()
		await _screen_routes([0, 1, 2, 3, 4], false)
		await _layer_selection()
		await _screen_turn()
		await _screen_cancel()
		await _audio_feedback()
		await _save_resume()
		await _check_hints()
		await _check_migration()
	# Allow the audio driver to release stopped streams after the final node leaves the tree.
	await process_frame
	await create_timer(0.35).timeout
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
	_expect(gesture.direction == Vector2i.UP, "A live drag can turn without returning to the start")
	gesture.drag(1, start + Vector2.DOWN, bounds)
	_expect(gesture.direction == Vector2i.DOWN, "A live drag can reverse")
	gesture.drag(1, start + Vector2(0.5, 0.5), bounds)
	_expect(gesture.direction == Vector2i.DOWN, "Small changes around a diagonal keep the current direction")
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


func _animation_geometry() -> void:
	for direction: Vector2i in Rules.DIRECTIONS:
		var vector := Vector2(direction)
		var axis := Vector2(104, 132)
		var from := axis - vector * 78
		var to := axis + vector * 78
		var height := vector.orthogonal() * 0.32
		var opening := FoldRenderer.local_surface(54.0, 3, 0.0)
		var middle := FoldRenderer.local_surface(54.0, 3, PI / 3.0)
		var settled := FoldRenderer.local_surface(54.0, 3, PI)
		_expect(FoldRenderer._project(from, axis, vector, height, opening.sample).is_equal_approx(from),
			"Local curl begins exactly at the source")
		_expect(FoldRenderer._project(from, axis, vector, height, settled.sample).is_equal_approx(to),
			"Local curl lands exactly at the mirror cell")
		_expect(FoldRenderer._project(axis, axis, vector, height, middle.sample).is_equal_approx(axis),
			"The hinge stays fixed throughout the curl")
		_expect(middle.cuts.size() == 10 and middle.bend_depth < 54.0,
			"Six arc segments are confined to the hinge cell")
		var arc_end: Vector2 = middle.sample.call(middle.bend_depth)
		var far: Vector2 = middle.sample.call(54.0)
		var farther: Vector2 = middle.sample.call(108.0)
		var tangent := Vector2(cos(PI / 3.0), sin(PI / 3.0))
		_expect((far - arc_end).normalized().is_equal_approx(tangent) \
			and (farther - far).is_equal_approx(tangent * 54.0),
			"Far paper is flat and continuous with the arc tangent")
		var side := vector.orthogonal() * 54.0
		var a := FoldRenderer._project(from, axis, vector, height, middle.sample)
		var b := FoldRenderer._project(from + side, axis, vector, height, middle.sample)
		_expect((b - a).is_equal_approx(side), "Neighbouring cells share the same cross-section")
		var badge := Rect2(from - Vector2.ONE * 16.2, Vector2.ONE * 32.4)
		var decal: PackedVector2Array = FoldRenderer._pieces(badge, axis, vector, middle.cuts)[0]
		var projected := FoldRenderer._project_quad(decal, axis, vector, height, middle.sample)
		_expect(((projected[0] + projected[2]) * 0.5).is_equal_approx(a),
			"Portal tracks the paper center at intermediate angles")
		projected = FoldRenderer._project_quad(decal, axis, vector, height, settled.sample)
		_expect(((projected[0] + projected[2]) * 0.5).is_equal_approx(to),
			"Portal lands at the exact mirrored cell center")
	var cell := Vector2i(2, 1)
	var other := Vector2i(1, 1)
	var state := Rules.new_state(Vector2i(7, 6), [other, cell + Vector2i.RIGHT], [other, cell])
	var fold := Rules.resolve_fold(state, Rules.CYAN, other, Vector2i.RIGHT)
	fold.paper = Rules.CYAN
	var lifted := FoldRenderer.lift_stacks(state.stacks, fold)
	_expect(lifted[other] == [Rules.ORANGE] and state.stacks[other] == [Rules.CYAN, Rules.ORANGE],
		"Lifting a lower layer leaves the upper layer and does not mutate the board")
	_expect(FoldRenderer.buried_cells(state, fold).has(other), "Buried paper is identified for clipping")

	state = Rules.new_state(Vector2i(7, 6), [other, Vector2i(2, 1)], [cell])
	fold = Rules.resolve_fold(state, Rules.CYAN, other, Vector2i.RIGHT)
	fold.paper = Rules.CYAN
	var matching := BoardFeedback.new_matches(state, fold, [[cell], [cell]])
	_expect(matching.is_empty(), "Already matched color does not flash again")
	fold = {"paper": Rules.CYAN, "state": state}
	var orange_only := Rules.new_state(Vector2i(7, 6), [], [cell])
	_expect(BoardFeedback.new_matches(orange_only, fold, [[cell], [cell]]) == [cell],
		"Dual goal flashes only the newly matching paper")


func _book_landing_geometry() -> void:
	var hinge := Vector2(216, 184)
	const TILE := 48.0
	var vertical := FoldRenderer.book_surface(TILE, 3, PI / 2.0)
	_expect(vertical.bend_depth > TILE and vertical.bend_depth < TILE * 2.0,
		"The default book curl grows with the moving sheet")
	var contact := FoldRenderer.book_surface(TILE, 3, deg_to_rad(167.0))
	var settle := FoldRenderer.book_surface(TILE, 3, PI)
	_expect(contact.sample.call(TILE).is_equal_approx(Vector2(-TILE, 0.0)) \
		and contact.sample.call(TILE * 3.0).y > 0.0,
		"The hinge side sits on the board while the tip still arches")
	for direction: Vector2i in Rules.DIRECTIONS:
		var turn := Vector2(direction)
		var source := hinge - turn * TILE * 3.0
		var point := FoldRenderer._project(source, hinge, turn, Vector2(0.0, -0.22), settle.sample)
		_expect(point.is_equal_approx(hinge + turn * TILE * 3.0),
			"Book landing ends at the exact fourth-direction reflection")


func _animation_turns() -> void:
	var motion = preload("res://presentation/fold_motion.gd").new()
	var right := {"action": [Rules.CYAN, 2, 2, 1, 0]}
	var up := {"action": [Rules.CYAN, 2, 2, 0, -1]}
	var left := {"action": [Rules.CYAN, 2, 2, -1, 0]}
	motion.request(right, 1.0)
	motion.advance(0.050)
	var raised: float = motion.angle
	motion.request(up, 0.8)
	motion.advance(0.016)
	_expect(motion.same_fold(right) and motion.angle < raised and motion.angle > 0.0,
		"The old hinge lowers while the latest intent waits")
	motion.request(left, 0.7)
	motion.advance(0.075)
	_expect(motion.same_fold(right) and motion.angle == 0.0, "The old flap reaches the flat board")
	motion.advance(0.016)
	_expect(motion.same_fold(left) and motion.angle > 0.0, "Only the most recent direction raises")
	raised = motion.angle
	motion.request({})
	motion.advance(0.016)
	_expect(motion.same_fold(left) and motion.angle < raised and motion.angle > 0.0,
		"Cancellation lowers the flap without switching hinges")
	motion.advance(0.120)
	motion.advance(0.016)
	_expect(motion.angle == 0.0 and motion.shown.is_empty(), "Cancellation returns to the untouched board")


func _level_routes() -> void:
	var levels := Catalog.all()
	for i in ROUTES.size():
		var index := Catalog.index_of(levels, Store.LEGACY_IDS[i])
		_expect(index >= 0, "Original fixture exists")
		if index < 0:
			continue
		var level := levels[index]
		var session := Session.new(level)
		var initial := _key(session.state)
		var transfers := 0
		var outlet_shifted := false
		_check_opening(level, i)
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
			elif transfers == 1 and i == 3:
				for move: Dictionary in preview.moves:
					outlet_shifted = outlet_shifted or move.from == level.state.exit
		_expect(session.won(), "Level %d clears" % (i + 1))
		if i == 2:
			var legacy: Dictionary = load("res://tests/fixtures/cutter.tres").to_level()
			_expect(_shortest(legacy) == 2, "Legacy cutter puzzle still clears")
			legacy.state.cutter = Rules.NONE
			_expect(_shortest(legacy) == -1, "Legacy puzzle requires cutter")
		if i == 3:
			_expect(transfers == 1 and session.state.entry == level.state.entry
				and session.state.portal_owner == Rules.FIXED_PORTAL, "Fixed portal transfers without moving")
			_expect(outlet_shifted, "The fourth level folds the transported cell away from the outlet")
			_expect(_shortest(level, 0) == -1, "Level 4 requires its portal")
		if i in [2, 3]:
			_expect(_shortest(level, -1, [Vector2i.LEFT, Vector2i.RIGHT]) == -1
				and _shortest(level, -1, [Vector2i.UP, Vector2i.DOWN]) == -1,
				"Level %d requires switching fold axes" % (i + 1))
		if i == 4:
			_expect(transfers == 2, "The finale route uses two transfers")
			var without_cut := level.duplicate(true)
			without_cut.state.cutter = Rules.NONE
			_expect(_shortest(without_cut) == 5, "Finale without cutter takes five")
			_expect(_shortest(level, 1) == -1, "Finale cannot reach goal with at most one transfer")
		var shortest := _shortest(level)
		_expect(shortest == level.minimum, "Level %d minimum is %d" % [i + 1, level.minimum])
		_check_alternative(level, i)
		print("Level %d minimum: %d" % [i + 1, shortest])
		session.restart()
		_expect(_key(session.state) == initial and session.history.is_empty(), "Restart resets state and step count")


func _check_alternative(level: Dictionary, index: int) -> void:
	var alternative: Array = ALTERNATIVES[index]
	var session := Session.new(level)
	var visited := {HintTable.state_key(session.state): true}
	for step: Array in alternative:
		var result := session.preview(step[0], _at(step[1], step[2]), step[3])
		_expect(session.commit(result), "Alternative fold is legal")
		var key := HintTable.state_key(session.state)
		_expect(not visited.has(key), "Alternative does not revisit a board")
		visited[key] = true
	_expect(session.won() and alternative.size() <= level.minimum + 2, "Alternative clears within two extra folds")
	_expect(_creases(alternative) != _creases(ROUTES[index]), "Alternative changes crease sequence")
	var table := HintTable.new([level])
	var expected := HintSolver.new(level.state, level.goals).solve()
	_expect(table.available(0)
		and table.levels[0] == JSON.parse_string(JSON.stringify(expected)),
		"Packaged hints for level %d match the current rules and layout" % (index + 1))
	session.restart()
	for remaining in range(level.minimum, 0, -1):
		var suggestion := table.suggest(0, session.state, session.history)
		_expect(suggestion.get("remaining") == remaining, "Hints report the shortest remaining route")
		if not suggestion.has("paper"):
			break
		_expect(session.commit(session.preview(suggestion.paper, suggestion.cell, suggestion.direction)),
			"Hint is an executable fold from the current board")
	_expect(session.won(), "Following hints reaches the goal")


func _creases(route: Array) -> Array[String]:
	var creases: Array[String] = []
	for step: Array in route:
		var direction: Vector2i = step[3]
		creases.append("%s:%s:%s" % [step[0], direction, step[2] if direction.x != 0 else step[1]])
	return creases


func _check_opening(level: Dictionary, index: int) -> void:
	var clean_targets := true
	var exposed := false
	for targets in level.goals:
		for cell in targets:
			exposed = exposed or not level.state.stacks.has(cell)
	var separate := true
	for cell: Vector2i in level.state.stacks:
		var stack: Array = level.state.stacks[cell]
		separate = separate and stack.size() == 1
		if index != 1 and stack.has(Rules.CYAN):
			for direction: Vector2i in Rules.DIRECTIONS:
				separate = separate and Rules.paper_at(level.state, cell + direction, Rules.ORANGE) == Rules.AUTO
		if level.goals[Rules.CYAN].has(cell) or level.goals[Rules.ORANGE].has(cell):
			clean_targets = false
	_expect(separate, "Opening paper is unstacked and separated outside the tidal puzzle")
	if index in [0, 2]:
		_expect(exposed, "Single sheet opens with a visible empty target")
	if index == 3:
		_expect(clean_targets, "Opening leaves every target clear")


func _key(state: Dictionary) -> String:
	var cells: Array = state.stacks.keys()
	cells.sort()
	var fields := PackedStringArray([str(state.entry)])
	for cell: Vector2i in cells:
		fields.append("%d,%d:%s" % [cell.x, cell.y, str(state.stacks[cell])])
	return "|".join(fields)


func _shortest(level: Dictionary, transfer_limit: int = -1, directions := Rules.DIRECTIONS) -> int:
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
					for direction: Vector2i in directions:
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
	var path := _test_save_path()
	var game = _test_game(path)
	var cues: Array[StringName] = []
	game.game_audio.cue_played.connect(func(cue: StringName) -> void: cues.append(cue))
	await process_frame
	_expect(not game.game_audio.music.playing, "Home is silent")
	_expect(game.home_page.visible and game.session == null, "Fresh launch starts at the main menu")
	game._show_levels()
	_expect(not game.level_tabs[0].disabled and game.level_tabs[1].disabled and game.level_tabs[4].disabled, "Fresh save only unlocks level 1")
	game._select_level(4)
	_expect(game.session == null and cues.is_empty(), "Locked level is rejected silently")
	game._show_home()
	_click_button(game.home_start)
	_expect(cues == [&"confirm"] and game.game_audio.music.playing and game.game_audio.music.stream.loop,
		"Starting plays one confirmation and starts looping music")
	var music_playback: AudioStreamPlayback = game.game_audio.music.get_stream_playback()
	for index: int in indices:
		if index != game.level_index:
			if demo:
				_clear_first(game, index)
				game._open_level(index)
			else:
				cues.clear()
				_click_button(game.overlay_actions.get_child(0))
				_expect(cues == [&"confirm"] and game.game_audio.music.get_stream_playback() == music_playback,
					"Next-level confirmation preserves the active music stream")
		await process_frame
		_expect(game.level_index == index and game.game_page.visible, "Next unlocked level opens")
		_expect(game.board.uses_scenery() == (index < 3)
			and game.pixel_nodes.background.visible == (index >= 3), "Scene and default background switch together")
		_expect((game.hint_button.get_theme_stylebox("normal") is StyleBoxEmpty) == (index < 3),
			"Scene plaques reset when returning to a default chapter")
		if index == 3:
			_expect(not game.pixel_nodes.has("paper_bar") and not game.pixel_nodes.has("guide_label"), "Orange-only level hides the paper selector")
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
			var fold: Dictionary = game.candidate
			cues.clear()
			_send_touch(end, false)
			if fold.transfer_from == Rules.NONE and fold.cuts.is_empty():
				_expect(is_equal_approx(game.board.animation_duration, 0.329)
					and is_equal_approx(game.board.animation_duration * game.board.animation_landing, 0.245),
					"Ordinary fold uses the book timing in the game scene")
			else:
				_expect(is_equal_approx(game.board.animation_duration, FoldRenderer.duration(fold))
					and game.board.animation_landing == FoldRenderer.FOLD_END,
					"Device fold keeps its original timing")
			await create_timer(0.50).timeout
			if game.session.won():
				var reward := &"all_clear" if index == game.levels.size() - 1 else &"level_clear"
				_expect(cues.count(reward) == 1 and cues.count(&"goal") == 0 and cues.back() == reward,
					"A winning fold plays its fanfare once, after the landing effects")
		_expect(game.session.won(), "Screen route clears level %d" % (index + 1))
		_expect(game.modal == "result" and game.cleared >= index + 1, "Clear shows results and unlocks the next level")
		if demo:
			await create_timer(1.05).timeout
	game._show_home()
	_expect(not game.game_audio.music.playing, "Leaving gameplay stops music")
	game.queue_free()
	await process_frame
	if not demo:
		game = _test_game(path)
		await process_frame
		cues.clear()
		game.game_audio.cue_played.connect(func(cue: StringName) -> void: cues.append(cue))
		game._start_or_continue()
		_expect(game.modal == "result" and game.game_audio.ducked and cues == [&"confirm"],
			"Loading a completed save opens the result without replaying its fanfare")
		game.queue_free()
		await process_frame
	_remove_save(path)


func _layer_selection() -> void:
	var path := _test_save_path()
	var game = _test_game(path)
	_clear_first(game, 1)
	game._open_level(1)
	await process_frame
	_expect(game.session.commit(game.session.preview(0, Vector2i(1, 1), Vector2i.RIGHT)), "Create tidal overlap")
	game._refresh()
	var point: Vector2 = game.board.get_global_transform_with_canvas() * game.board._center(Vector2i(3, 2))
	var before := _key(game.session.state)
	_send_touch(point, true)
	_expect(game.gesture.paper == Rules.CYAN, "Top sheet starts the drag")
	_send_touch(point, false)
	_expect(game.selection == Rules.ORANGE and game.store.load_progress().paper == Rules.ORANGE, "Tap selects and saves lower sheet")
	_send_touch(point, true)
	_expect(game.gesture.paper == Rules.ORANGE, "Next drag uses lower sheet")
	_send_touch(point, false, true)
	_expect(game.selection == Rules.ORANGE, "Cancel does not toggle")
	_send_touch(point, true)
	_send_touch(point, false)
	_expect(game.selection == Rules.CYAN and before == _key(game.session.state) and game.session.history.size() == 1, "Tap again without changing board or moves")
	point = game.board.get_global_transform_with_canvas() * game.board._center(Vector2i(5, 3))
	_send_touch(point, true)
	_expect(game.selection == Rules.AUTO and game.gesture.paper == Rules.ORANGE, "Single sheet resets selection")
	_send_touch(point, false)
	game._undo()
	_expect(game.session.history.is_empty(), "One undo restores the opening")
	game.queue_free()
	await process_frame
	_remove_save(path)


func _screen_turn() -> void:
	var path := _test_save_path()
	var game = _test_game(path)
	_clear_first(game, 2)
	game._open_level(2)
	await process_frame
	var center: Vector2 = game.board.board_rect().position + Vector2(1.5, 1.5) * game.board.tile()
	var point: Vector2 = game.board.get_global_transform_with_canvas() * center
	var offset: float = game.board.tile() * 0.45
	var drag := InputEventScreenDrag.new()
	drag.index = 1
	_send_touch(point, true)
	drag.position = point + Vector2.RIGHT * offset
	root.push_input(drag, true)
	_expect(game.candidate.get("valid", false) and game.board.direction == Vector2i.RIGHT,
		"Screen shows the first valid direction")
	var lift: float = game.board.drag_lift
	drag.position = point + Vector2.RIGHT * offset * 1.6
	root.push_input(drag, true)
	_expect(lift > 0.0 and game.board.drag_lift > lift and game.session.history.is_empty(),
		"More drag raises the preview without committing")
	drag.position = point + Vector2.LEFT * offset
	root.push_input(drag, true)
	_expect(not game.candidate.get("valid", true) and game.board.direction == Vector2i.LEFT,
		"An invalid turn replaces the earlier valid preview")
	_send_touch(drag.position, false)
	_expect(game.session.history.is_empty() and game.board.drag_lift == 0.0,
		"Releasing an invalid turn clears lift without committing the old preview")
	_send_touch(point, true)
	drag.position = point + Vector2.RIGHT * offset
	root.push_input(drag, true)
	game.board.motion.advance(0.02)
	drag.position = point + Vector2.DOWN * offset
	root.push_input(drag, true)
	_expect(game.candidate.get("valid", false) and game.board.direction == Vector2i.DOWN,
		"Turning while still pressed immediately changes the preview")
	var expected := _key(game.candidate.state)
	_expect(game.board.motion.shown.direction == Vector2i.RIGHT and game.board.motion.angle > 0.0,
		"The previous hinge remains visible at the start of a turn")
	_send_touch(drag.position, false)
	_expect(game.session.history.size() == 1 and _key(game.session.state) == expected,
		"Release commits the turned direction while the old flap is still raised")
	_expect(game.board.animation_start_angle == 0.0 and game.board.motion.shown.direction == Vector2i.RIGHT,
		"The new release animation starts flat after the previous fold returns")
	await create_timer(0.4).timeout
	game._undo()
	_send_touch(point, true)
	drag.position = point + Vector2.RIGHT * offset
	root.push_input(drag, true)
	_send_touch(point + Vector2.DOWN * offset, false)
	_expect(game.session.history.size() == 1 and _key(game.session.state) == expected,
		"Release accounts for a final turn without a preceding drag event")
	game.queue_free()
	await process_frame
	_remove_save(path)


func _screen_cancel() -> void:
	var path := _test_save_path()
	var game = _test_game(path)
	game._start_or_continue()
	await process_frame
	var center: Vector2 = game.board.board_rect().position + Vector2(2.5, 2.5) * game.board.tile()
	var point: Vector2 = game.board.get_global_transform_with_canvas() * center
	var end: Vector2 = point + Vector2.RIGHT * game.board.tile() * 0.40
	for cancellation in ["touch", "background", "back"]:
		_send_touch(point, true)
		var drag := InputEventScreenDrag.new()
		drag.index = 1
		drag.position = end
		root.push_input(drag, true)
		_expect(game.candidate.get("valid", false), "Cancellation starts with a visible fold")
		match cancellation:
			"touch":
				_send_touch(end, false, true)
			"background":
				game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
			"back":
				game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
				_expect(game.modal == "pause", "System Back opens pause")
				_send_touch(point, true)
		_send_touch(end, false)
		_expect(game.session.history.is_empty() and game.candidate.is_empty(), "App cancellation drops preview without committing")
	game.queue_free()
	await process_frame
	_remove_save(path)


func _audio_feedback() -> void:
	var path := _test_save_path()
	var game = _test_game(path)
	var cues: Array[StringName] = []
	game.game_audio.cue_played.connect(func(cue: StringName) -> void: cues.append(cue))
	_expect(AudioServer.get_bus_index(&"Music") >= 0 and AudioServer.get_bus_index(&"SFX") >= 0,
		"Separate music and effect buses load")
	var fold := {"cuts": [], "transfer_from": Rules.NONE,
		"new_matches": [Vector2i(2, 1), Vector2i(3, 1)]}
	BoardFeedback.play_feedback(game.game_audio, fold, 0.0, 0.70, 0.70)
	BoardFeedback.play_feedback(game.game_audio, fold, 0.70, 1.0, 0.70)
	_expect(cues == [&"settle", &"goal"], "Multiple same-color matches sound once")
	cues.clear()
	fold.cuts = [Vector2i(4, 4)]
	fold.transfer_from = Vector2i(3, 1)
	fold.transfer_to = Vector2i(2, 1)
	BoardFeedback.play_feedback(game.game_audio, fold, 0.0, 0.90, 0.70)
	_expect(cues == [&"cut", &"portal"], "Portal goal stays quiet until the exit arrival")
	BoardFeedback.play_feedback(game.game_audio, fold, 0.90, 1.0, 0.70)
	_expect(cues == [&"cut", &"portal", &"goal"], "Mixed matches sound once at the portal arrival")
	_expect(game.game_audio.effects.size() == 4, "SFX player pool stays bounded")
	game.game_audio.suspend_playback(true)
	_expect(game.game_audio.effects[0].stream_paused, "Playback pauses when the app suspends")
	game.game_audio.suspend_playback(false)
	game.queue_free()
	await process_frame
	_remove_save(path)


func _save_resume() -> void:
	var path := _test_save_path()
	var game = _test_game(path)
	_clear_first(game, 4)
	game._open_level(4)
	for step: Array in ROUTES[4].slice(0, 2):
		game.session.commit(game.session.preview(step[0], _at(step[1], step[2]), step[3]))
	var state := _key(game.session.state)
	var prior := _key(game.session.history.back())
	game._select_paper(Rules.ORANGE)
	game._pause()
	game._manual_save(true)
	_expect(game.home_page.visible, "Save and return takes the player home")
	game._show_levels()
	game._select_level(0)
	_expect(game.modal == "switch" and _key(game.session.state) == state, "Changing level asks before overwriting a run")
	game.queue_free()
	await process_frame

	var corrupt := FileAccess.open(path, FileAccess.WRITE)
	corrupt.store_string("{")
	corrupt.close()
	game = _test_game(path)
	game._start_or_continue()
	_expect(game.level_index == 4 and game.cleared == 4 and game.selection == Rules.ORANGE,
		"Reload restores unlock progress and selection from backup")
	_expect(_key(game.session.state) == state and game.session.history.size() == 2,
		"Backup restores layer order, portal, and move history")
	game._undo()
	_expect(_key(game.session.state) == prior, "Undo still works after reopening")
	game.store.path = path + "/missing/invalid"
	game._pause()
	game._manual_save(true)
	_expect(game.modal == "pause" and game.overlay_note.text.contains("保存失败"), "Write failure leaves the player on the current board")
	game.queue_free()
	await process_frame
	_remove_save(path)


func _test_save_path() -> String:
	return "user://test-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]


func _check_hints() -> void:
	var path := _test_save_path()
	var game = _test_game(path)
	game._start_or_continue()
	await process_frame
	var saved := FileAccess.get_file_as_string(path)
	var opening := _key(game.session.state)
	_click_button(game.hint_button)
	_expect(game.hint_stage == 1 and game.board.help_cell != Rules.NONE
		and game.board.help_direction == Vector2i.ZERO and game.board.tutorial_cell == Rules.NONE,
		"First tap immediately marks the paper and cell, with no direction")
	_click_button(game.hint_button)
	_expect(game.hint_stage == 2 and game.board.help_direction == game.hint_result.direction and game.board.help_direction != Vector2i.ZERO,
		"Second tap reveals direction")
	_expect(FileAccess.get_file_as_string(path) == saved and _key(game.session.state) == opening
		and game.session.history.is_empty(), "Hints do not move the board, count steps, or save")

	var step: Array = ALTERNATIVES[0][0]
	var fold: Dictionary = game.session.preview(step[0], _at(step[1], step[2]), step[3])
	fold.paper = step[0]
	fold.direction = step[3]
	game._play_fold(fold)
	await create_timer(0.35).timeout
	_expect(game.hint_result.is_empty(), "A fold clears the previous hint")
	_click_button(game.hint_button)
	_expect(game.hint_result.get("remaining") == 1 and game.hint_stage == 1
		and game.session.preview(game.hint_result.paper, game.hint_result.cell, game.hint_result.direction).valid,
		"Hint follows the player's alternative board")
	game._pause()
	_expect(game.hint_result.is_empty(), "Pausing clears the hint")
	game._resume_game()
	game._undo()
	var dead := {}
	for cell: Vector2i in game.session.state.stacks:
		for direction: Vector2i in Rules.DIRECTIONS:
			var result: Dictionary = game.session.preview(Rules.CYAN, cell, direction)
			if result.valid and not game.hint_table.levels[0].has(HintTable.state_key(result.state)):
				dead = result
				break
		if not dead.is_empty():
			break
	_expect(not dead.is_empty(), "Level one has an unreachable-goal example")
	if not dead.is_empty():
		game.session.commit(dead)
		game._refresh()
		game._request_hint()
		_expect(game.hint_result.get("undo") == 1 and game.session.history.size() == 1, "Dead end suggests one undo and leaves it to the player")
	_clear_first(game, 4)
	for index in [1, 4]:
		game._open_level(index)
		await process_frame
		_click_button(game.hint_button)
		_expect(game.hint_stage == 1 and game.board.help_cell != Rules.NONE,
			"Level %d shows its first hint within the button event" % (index + 1))
	game.queue_free()
	await process_frame
	_remove_save(path)


func _check_migration() -> void:
	var path := _test_save_path()
	_write_legacy(path, 0, 3, [[0, 2, 2, 1, 0]])
	var game = _test_game(path)
	_expect(game.cleared == 3 and game.level_index == 0 and game.session.history.is_empty()
		and game.home_status.text.contains("布局更新"), "Legacy saves on changed boards retain progress and show the reset notice")
	game.queue_free()
	await process_frame
	_write_legacy(path, 1, 4, [[0, 1, 1, 1, 0]], 2)
	game = _test_game(path)
	_expect(game.cleared == 4 and game.level_index == 1 and game.session.history.is_empty()
		and game.home_status.text.contains("布局更新"), "Version 2 saves on redesigned boards reset only the board")
	game.queue_free()
	await process_frame
	_write_legacy(path, 0, 4, [[0, 2, 2, 1, 0]], 2)
	game = _test_game(path)
	_expect(game.cleared == 4 and game.level_index == 0 and game.session.history.is_empty() and game.home_status.text.contains("布局更新"),
		"Version 2 first-level progress survives the layout reset")
	game.queue_free()
	await process_frame
	_write_legacy(path, 4, 4, [[0, 4, 0, -1, 0], [1, 1, 1, 1, 0]])
	game = _test_game(path)
	_expect(game.cleared == 4 and game.level_index == 4 and game.session.history.size() == 2
		and game.session.state.entry == _at(2, 3), "Fifth level restores the legacy board and history")
	game._start_or_continue()
	game._undo()
	_expect(game.session.history.size() == 1, "Legacy fifth-level undo remains usable")
	game.queue_free()
	await process_frame
	_remove_save(path)


func _write_legacy(path: String, level: int, cleared: int, moves: Array, version := 1) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": version, "cleared": cleared, "level": level,
		"paper": Rules.AUTO, "moves": moves}))
	file.close()


func _clear_first(game, count: int) -> void:
	for i in count:
		game.completed_ids[game.levels[i].id] = true


func _test_game(path: String) -> Control:
	var game = Game.instantiate()
	var original: Array[Dictionary] = []
	for id in Store.LEGACY_IDS:
		original.append(game.levels[Catalog.index_of(game.levels, id)])
	game.levels = original
	game.store = Store.new(original, path)
	root.add_child(game)
	# The route suite exercises returning players. tutorial_check.gd covers first launch.
	game.tutorials.read_ids["fold_goal"] = true
	return game


func _remove_save(path: String) -> void:
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)


func _send_touch(point: Vector2, down: bool, canceled: bool = false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 1
	event.position = point
	event.pressed = down
	event.canceled = canceled
	root.push_input(event, true)


func _click_button(button: Button) -> void:
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = button.get_global_rect().get_center()
		click.pressed = down
		root.push_input(click, true)
