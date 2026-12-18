extends SceneTree

const Rules = preload("res://board/fold_rules.gd")
const Links = Rules.Links
const Session = preload("res://board/session.gd")
const Store = preload("res://board/progress_store.gd")
const Hint = preload("res://board/hint_table.gd")
const Motion = preload("res://presentation/scissor_motion.gd")
const Board = preload("res://presentation/board_view.gd")
var checks := 0
var failures := 0


func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _initialize() -> void:
	run.call_deferred()


func fixture(length: int, direction: Vector2i) -> Dictionary:
	var cells := []
	var vertical := direction.x == 0
	for i in length:
		for j in [2,3]:
			cells.append(Vector2i(j,i) if vertical else Vector2i(i,j))
	cells.append(Vector2i(1,1))
	cells.append(Vector2i(4,1) if vertical else Vector2i(1,4))
	var state := Rules.new_state(Vector2i(7,6),cells,[])
	var start := Vector2i(3,0) if vertical else Vector2i(0,3)
	if direction.x < 0 or direction.y < 0:
		start -= direction * length
	return {"state":Links.configure(state,start,direction), "goals":[[],[]]}


func check_rebound(steps: Array, should_split: bool) -> void:
	var m := Motion.new()
	m.ocean = true
	expect(m.start(steps), "start recoil fixture")
	var cues := []
	var seen := false
	for frame in 600:
		m.tick(1.0/60, func(sound): cues.append(sound))
		if not m.active:
			break
		if seen or m.rebound_time <= 0 or m.rebound_time > 0.21:
			continue
		seen = true
		var bond: Vector4i = steps.back().bites.back().bond
		var a := Vector2i(bond.x,bond.y)
		var b := Vector2i(bond.z,bond.w)
		var shift := m.recoil(a,54)
		expect(shift.dot(Vector2(a-b)) > 0 and shift == -m.recoil(b,54), "opposite recoil")
		for cell in Links.component(m.shown_state.links[0],a):
			expect(m.recoil(cell,54) == shift, "bank moves as one piece")
	expect(seen == should_split and not m.active, "only fully separated pieces rebound")
	expect(cues.count(&"paper_separate") == int(should_split), "one separation cue")
	expect(m.rebound_time == 0, "rebound settles before exit")


func stroke(session: Session, ocean := false) -> Array:
	var motion := Motion.new()
	motion.ocean = ocean
	var sounds := []
	if motion.start(session.take_steps()):
		motion.tick(100, func(cue): sounds.append(cue))
	return sounds


func pieces(state: Dictionary, color := 0) -> int:
	var remaining := []
	for cell in state.stacks:
		if color in state.stacks[cell]:
			remaining.append(cell)
	var count := 0
	while not remaining.is_empty():
		for cell in Links.component(state.links[color], remaining[0]):
			remaining.erase(cell)
		count += 1
	return count


func save_roundtrip(session: Session, level: Dictionary) -> void:
	var path := "user://scissor-test-%d.json" % Time.get_ticks_usec()
	var store := Store.new([{"id":"scissor_test", "layout_revision":1}.merged(level)],path)
	expect(store.save_progress({},0,-1,session) == OK,"write")
	var loaded := store.load_progress()
	expect(loaded.has("session"),"read")
	if loaded.has("session"):
		expect(loaded.session.state == session.state and loaded.session.history == session.history,"replay topology and history")
	DirAccess.remove_absolute(path)


func _branch_checks() -> void:
	var ocean: Dictionary = preload("res://levels/catalog.gd").all()[18]
	var purple := Session.new(ocean).preview(2, Vector2i(5,0), Vector2i.RIGHT)
	expect(purple.valid and purple.cut_count==0,"19 purple folds without triggering the crab")
	# A down-fold creates three new crossings and leaves the leftmost bond intact.
	var cells := [Vector2i(1,2)]
	for x in range(1,5):
		cells.append(Vector2i(x,0))
		cells.append(Vector2i(x,1))
	var start := Links.configure(Rules.new_state(Vector2i(7,5),cells,[]),Vector2i(2,3),Vector2i.RIGHT)
	start.scissors.new_crossing_only = true
	var level := {"state":start,"goals":[[Vector2i(0,0)],[]],"id":"branch_fixture","layout_revision":1,"bake_hints":false}
	var session := Session.new(level)
	var launch := session.preview(0,Vector2i(1,1),Vector2i.DOWN)
	expect(launch.valid and launch.cut_count==3 and session.commit(launch),"new crossing opens both wings")
	var slit := session.state
	var top := Vector2i(4,2)
	var bottom := Vector2i(4,3)
	for tip: Vector2i in [top,bottom]:
		var fold := session.preview(0,tip,Vector2i.LEFT)
		expect(fold.valid and fold.moves.size()==1 and fold.moves[0].from==tip, "fold only grabbed tip")
		var pair := session.preview(0,tip+Vector2i.LEFT,Vector2i.LEFT)
		expect(pair.valid and pair.moves.size()==2 and pair.moves.all(func(m):return m.from.y==tip.y),
			"fold two cells of one branch")
	var root_fold := session.preview(0,Vector2i(1,2),Vector2i.RIGHT)
	expect(root_fold.valid and root_fold.moves.size()==2, "intact root moves together")
	var middle := slit.duplicate(true)
	middle.links[0][Links.edge(top,bottom)] = true
	expect(Rules.resolve_fold(middle,0,top,Vector2i.LEFT).moves.size()==2, "internal slit joins at far end")
	var covered := slit.duplicate(true)
	covered.stacks[top].append(1)
	expect(Hint.new([level])._visible_start(covered,0,top,Vector2i.LEFT)==top, "hint cannot swap flaps")
	expect(session.legacy_fold_changed(0,top,Vector2i.LEFT), "detect old whole-column move")
	expect(session.commit(session.preview(0,top,Vector2i.LEFT)), "commit flap")
	expect(session.state.stacks.has(bottom) and not session.state.stacks.has(top) and pieces(session.state)==1,
		"lower tip stays attached to root")
	save_roundtrip(session,level)
	var path := "user://legacy-flap-%d.json" % Time.get_ticks_usec()
	var store := Store.new([level],path)
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify({"version":6,"current_level_id":level.id,"completed_levels":[level.id],
		"layout_revision":level.layout_revision,"paper":0,"moves":session.actions,"read_guides":["crab"]}))
	file.close()
	var loaded := store.load_progress()
	expect(loaded.has("session") and loaded.session.state==slit and loaded.session.history.size()==1
		and loaded.completed.has(level.id) and loaded.read_guides.has("crab"), "legacy save keeps compatible prefix")
	DirAccess.remove_absolute(path)
	expect(session.undo() and session.state==slit, "undo flap restores slit")
	session.restart()
	expect(session.state==level.state, "restart restores all bonds")


func run() -> void:
	_branch_checks()
	for direction: Vector2i in Rules.DIRECTIONS:
		for length in [3,5,6]:
			var level := fixture(length,direction)
			var session := Session.new(level)
			var turn := Vector2i.RIGHT if direction.x == 0 else Vector2i.DOWN
			var candidate := session.preview(0,Vector2i(1,1),turn)
			expect(session.commit(candidate),"valid fold")
			var landed: Dictionary = candidate.steps.front().state
			var committed := session.state.duplicate(true)
			check_rebound(candidate.steps,true)
			var sounds := stroke(session, true)
			expect(sounds.count(&"paper_separate") == 1 and not sounds.has(&"crab_block"),"split once after last bite")
			expect(sounds.count(&"scissors_snip") == length,"one snip per bond")
			expect(session.actions[0][5] == length,"actual length %s / %d" % [direction,length])
			expect(session.state == committed and session.state.stacks == landed.stacks,"area, color, layer order")
			expect(pieces(session.state) == 2,"split")
			expect(not Motion.new().start(session.take_steps()),"no repeated trigger")
			expect(session.undo() and session.state == level.state,"undo full cut")
	var level := fixture(6,Vector2i.RIGHT)
	var session := Session.new(level)
	session.cut_blocker = func(_s,v,_d): return v.x == 3
	var plan := session.preview(0,Vector2i(1,1),Vector2i.DOWN)
	var landed: Dictionary = plan.steps.front().state
	session.commit(plan)
	expect(session.actions[0][5] == 3 and session.state != landed, "cut complete without animation")
	check_rebound(plan.steps,false)
	var blocked_sounds := stroke(session, true)
	expect(blocked_sounds.count(&"crab_block") == 1 and not blocked_sounds.has(&"paper_separate"),"blocked without separation")
	var partial := session.state
	expect(partial.cut_edges[0].size()==3 and not landed.has("cut_edges"),"only completed bites leave marks")
	var unmarked := partial.duplicate()
	unmarked.erase("cut_edges")
	expect(Hint.state_key(partial)==Hint.state_key(unmarked),"visual marks do not change the solver key")
	var moved := partial.duplicate(true)
	var positions := {}
	for cell: Vector2i in partial.stacks:
		positions[cell] = cell + Vector2i(8,0)
	Links.move_cuts(moved,0,positions)
	for bond: Vector4i in partial.cut_edges[0]:
		expect(moved.cut_edges[0].has(bond+Vector4i(8,0,8,0)), "move both banks of each slit")
	expect(partial.stacks == landed.stacks and pieces(partial) == 1,"partial cut remains one sheet")
	expect(landed.links[0].size() - partial.links[0].size() == 3,"exact blocked prefix")
	expect(Hint.state_key(partial) != Hint.state_key(landed),"encode incomplete incision")
	expect(Hint.new().suggest(0,partial,[]).is_empty(),"unlisted partial cut has no suggested move")
	save_roundtrip(session,level)
	expect(session.undo() and session.state == level.state,"undo partial cut")
	session.commit(session.preview(0,Vector2i(1,1),Vector2i.DOWN))
	stroke(session)
	session.cut_blocker = Callable()
	session.commit(session.preview(0,Vector2i(1,4),Vector2i.UP))
	stroke(session)
	expect(pieces(session.state) == 2,"finish cut on later fold")
	save_roundtrip(session,level)
	var independent := session.preview(0,Vector2i(1,2),Vector2i.RIGHT)
	expect(independent.valid,"select split piece")
	for move in independent.moves:
		expect(move.from.y == 2,"stationary sibling")
	expect(session.undo() and session.state == partial,"undo continuation")
	var approach_level := fixture(3,Vector2i.LEFT)
	approach_level.state.scissors.start.x = 6
	var approach_session := Session.new(approach_level)
	approach_session.cut_blocker = func(_s,v,_d): return v.x == 5
	approach_session.commit(approach_session.preview(0,Vector2i(1,1),Vector2i.DOWN))
	expect(not Motion.new().start(approach_session.take_steps()) and approach_session.actions.back()[5] == 0,"obstructed approach avoids empty stroke")
	_sensor_checks()
	_devices()
	await _game_flow()
	if DisplayServer.get_name() != "headless":
		await _occlusion()
		await _occlusion(preload("res://themes/ocean.tres"))
	else:
		# Let the audio driver release the game's stopped background track.
		await create_timer(0.35).timeout
	print("Scissor checks: %d, failures: %d" % [checks,failures])
	quit(1 if failures else 0)


func _sensor_checks() -> void:
	var start := Vector2i(1, 3)
	var cyan := []
	for x in range(3, 6):
		cyan.append(Vector2i(x, 2))
		cyan.append(Vector2i(x, 3))
	var orange := [Vector2i(0, 0), Vector2i(1, 0)]
	var base := Rules.new_state(Vector2i(7, 6), cyan, orange)
	for direction: Vector2i in Rules.DIRECTIONS:
		var origin := Vector2i(3, 3)
		var bond := Links.crossing(origin + direction * 2, direction)
		var pair := [Vector2i(bond.x,bond.y), Vector2i(bond.z,bond.w)]
		var test_state := Rules.new_state(Vector2i(7,6), pair, [])
		expect(Links.entry(Links.configure(test_state,origin,direction,2)).is_empty(), "outside sensor " + str(direction))
		expect(not Links.entry(Links.configure(test_state,origin,direction,3)).is_empty(), "sensor endpoint " + str(direction))
		var touch := Rules.new_state(Vector2i(7,6), [pair[0]], [pair[1]])
		expect(Links.entry(Links.configure(touch,origin,direction,3)).is_empty(), "touch without bond")
	var near := Links.configure(base, start, Vector2i.RIGHT, 2)
	var exact := Links.configure(base, start, Vector2i.RIGHT, 3)
	expect(Hint.state_key(near) != Hint.state_key(exact), "range changes key")
	expect(Links.sensor_length(Links.configure(base,start,Vector2i.RIGHT)) == 6, "default reaches edge")
	expect(Links.entry(near).is_empty() and Links.entry(exact).vertex.x == 3, "empty squares count")
	var level := {"state": exact, "goals": [[], []]}
	var travel := Session.new(level)
	travel.commit(travel.preview(1, Vector2i.ZERO, Vector2i.RIGHT))
	var animation := Motion.new()
	expect(animation.start(travel.take_steps()), "start two-cell approach")
	var before := travel.state.duplicate(true)
	var start_pos := animation.position
	animation.tick(animation.duration * 0.5)
	expect(animation.aperture < 0.8 and animation.position.x > start_pos.x, "close while approaching")
	expect(travel.state == before and travel.actions[0][5] == 3 and animation.shown_state.links != before.links, "approach cannot cut")
	animation.tick(animation.duration)
	expect(animation.aperture > 0.95 and travel.state == before, "reopen in empty space")
	animation.tick(10)
	expect(not animation.active and animation.aperture == 1.0 and travel.actions[0][5] == 3, "exit open after real cuts")
	var owner := Session.new(level)
	expect(not Motion.new().start(owner.take_steps()), "no startup stroke")
	var move := owner.preview(1, Vector2i.ZERO, Vector2i.RIGHT)
	expect(not Motion.new().start(owner.take_steps()), "preview is inert")
	expect(owner.commit(move) and pieces(owner.state) == 2, "commit includes stroke")
	stroke(owner)
	expect(owner.actions[0][5] == 3 and pieces(owner.state) == 2, "other color triggers beyond sensor")
	save_roundtrip(owner, level)
	expect(owner.undo() and not Motion.new().start(owner.take_steps()), "undo is inert")
	var partial := Links.sever(exact, Links.entry(exact))
	expect(Links.entry(partial).is_empty(), "intact edge beyond old slit is out of range")
	partial.scissors.trigger_range = 4
	expect(not Links.entry(partial).is_empty(), "old slit leads to in-range cut")
	var wall := func(_s,v,_d): return v.x == 3
	expect(Links.entry(partial, wall).is_empty(), "blocked old slit")
	var outside := Session.new({"state":near,"goals":[[],[]]})
	outside.commit(outside.preview(1,Vector2i.ZERO,Vector2i.RIGHT))
	stroke(outside)
	expect(outside.actions[0][5] == 0 and pieces(outside.state) == 1, "outside stays idle")
	var old := Session.new({"state":near,"goals":[[],[]]})
	expect(old.replay(1,Vector2i.ZERO,Vector2i.RIGHT,3) and pieces(old.state) == 2, "replay ignores later sensor shortening")
	save_roundtrip(old, {"state":near,"goals":[[],[]]})
	var legacy := Session.new(level)
	expect(legacy.replay(1,Vector2i.ZERO,Vector2i.RIGHT,0) and not Motion.new().start(legacy.take_steps()), "legacy zero strokes stay zero")
	save_roundtrip(legacy, level)
	for device in ["portal","cutter"]:
		var source := base.duplicate(true)
		if device == "portal":
			source.portal_owner = Rules.FIXED_PORTAL
			source.entry = Vector2i(1,0)
			source.exit = Vector2i(3,2)
		else:
			source.cutter = Vector2i(1,0)
		var device_state := Links.configure(source, start, Vector2i.RIGHT, 3)
		var test := Session.new({"state":device_state,"goals":[[],[]]})
		test.cut_blocker = func(_s,v,_d): return v.x == 4
		test.commit(test.preview(1,Vector2i.ZERO,Vector2i.RIGHT))
		stroke(test)
		expect(test.actions[0][5] == 1 and pieces(test.state) == 1, device + " then partial cut")
		if device == "portal":
			expect(test.state.stacks[source.exit] == [0,1], "sensor uses final portal stack")


func _game_flow() -> void:
	var path := "user://scissor-flow-%d.json" % Time.get_ticks_usec()
	var game = preload("res://scenes/game.tscn").instantiate()
	var level := fixture(6,Vector2i.RIGHT)
	game.levels[0].merge(level,true)
	game.levels[0].hint = "" # This fixture has no written hint either.
	game.levels[0].tutorial_ids = []
	game.store = Store.new(game.levels,path)
	root.add_child(game)
	game._open_level(0)
	game.session.cut_blocker = func(_s,v,_d): return v.x == 3
	var fold: Dictionary = game.session.preview(0,Vector2i(1,1),Vector2i.DOWN)
	fold.paper = 0
	fold.direction = Vector2i.DOWN
	game._play_fold(fold)
	expect(game.animating and game.pause_button.disabled,"lock on release")
	var immediate: Dictionary = game.store.load_progress()
	expect(immediate.session.state == game.session.state and immediate.session.actions[0][5] == 3,
		"quitting before first animation frame restores full blocked stroke")
	var was_cutting := false
	var locked := true
	var deadline := Time.get_ticks_msec() + 10000
	while game.animating and Time.get_ticks_msec() < deadline:
		await process_frame
		if game.board.scissors.active:
			was_cutting = true
			locked = locked and game.undo_button.disabled and game.board.animation.is_empty()
	expect(was_cutting and locked and not game.animating,"cut only after landing and lock until stop")
	expect(game.session.actions[0][5] == 3 and pieces(game.session.state) == 1,"stop inside sheet")
	expect(game.board.scissors.position.x > 2 and game.board.scissors.position.x < 3,"blocked carriage stays at last snip")
	expect(game.store.load_progress().session.state == game.session.state,"autosave stopped state")
	expect(game.hint_button.disabled and game.board.tutorial_cell == Rules.NONE,"no misleading guides")
	game._undo()
	expect(game.session.state == level.state and not game.pause_button.disabled,"undo and unlock")
	# Interrupt after the blade starts, before the visual copy has finished.
	game.session.cut_blocker = Callable()
	var full: Dictionary = game.session.preview(0,Vector2i(1,1),Vector2i.DOWN)
	full.paper = 0
	full.direction = Vector2i.DOWN
	game._play_fold(full)
	for i in 240:
		await process_frame
		if game.board.scissors.active:
			break
	expect(game.board.scissors.active and game.board.state.links != game.session.state.links,
		"blade displays an intermediate copy")
	var saved: Dictionary = game.store.load_progress()
	expect(saved.session.state == full.state and saved.session.history.size() == 1, "mid-cut load is complete")
	game.playback.cancel(game.board, game.session.state)
	await process_frame
	await process_frame
	expect(not game.animating and not game.pause_button.disabled and not game.board.scissors.active
		and game.board.state == full.state and game.modal == "", "cancel leaves committed idle board")
	game._undo()
	expect(game.session.state == level.state and game.session.history.is_empty(), "undo cancelled playback")
	game.queue_free()
	await process_frame
	for suffix in ["",".bak"]:
		DirAccess.remove_absolute(path + suffix)


func _devices() -> void:
	# Overlapping an endpoint of an old partial cut cannot close that cut.
	var flap := [Vector2i(0,1), Vector2i(1,1), Vector2i(2,1), Vector2i(1,2), Vector2i(2,2)]
	var slit := Links.configure(Rules.new_state(Vector2i(4,4),flap,[]),Vector2i(2,1),Vector2i.DOWN,0)
	slit = Links.sever(slit,Links.segment(slit,Vector2i(2,1)))
	var folded := Rules.resolve_fold(slit,0,Vector2i(0,1),Vector2i.RIGHT)
	expect(folded.valid and pieces(folded.state)==1 and not folded.state.links[0].has(Vector4i(1,1,2,1)),
		"fold over existing slit keeps the missing bond")

	var a := Vector2i(1,2)
	var b := Vector2i(2,2)
	var c := Vector2i(3,2)
	var exit := Vector2i(5,4)
	var original := Rules.new_state(Vector2i(7,6),[a,b,c],[exit],Rules.NONE,Rules.FIXED_PORTAL,b,exit)
	var state := Links.configure(original,Vector2i(1,3),Vector2i.RIGHT)
	var fold := Rules.resolve_fold(state,0,a,Vector2i.RIGHT)
	expect(fold.valid and fold.state.stacks[exit] == [1,0],"portal and other-color stacking")
	expect(Links.component(fold.state.links[0],exit).has(b),"nonlocal paper identity")
	var goals := [[exit,b,c],[exit]]
	expect(Rules.matches(fold.state,goals),"color goals after transfer")
	state.cutter = b
	fold = Rules.resolve_fold(state,0,a,Vector2i.RIGHT)
	expect(fold.valid and not fold.state.stacks.has(a) and pieces(fold.state) == 1,"cutter removes only moved cell")
	# A cut sibling can overlap the moving one. Contact at the same cell
	# coalesces the two color nodes and their existing bonds.
	var overlap := Rules.new_state(Vector2i(7,6),[a,b,c,Vector2i(4,2)],[])
	overlap = Links.configure(overlap,Vector2i(3,2),Vector2i.DOWN)
	overlap = Links.sever(overlap,Links.entry(overlap))
	fold = Rules.resolve_fold(overlap,0,b,Vector2i.RIGHT)
	expect(not fold.valid,"fold must have a stationary cell on its own piece")
	# Fold the two-cell left piece right using its leftmost start; trace its neighbor.
	fold = Rules.resolve_fold(overlap,0,a,Vector2i.RIGHT)
	expect(fold.valid and pieces(fold.state) == 2 and fold.state.stacks.has(c),"same-color sibling stays at its coordinate")
	var merging_cells := [Vector2i(0,1),Vector2i(1,1),Vector2i(2,1),Vector2i(2,2),Vector2i(3,2),Vector2i(3,1)]
	overlap = Links.configure(Rules.new_state(Vector2i(7,6),merging_cells,[]),Vector2i(3,1),Vector2i.DOWN)
	for y in [1,2]:
		overlap = Links.sever(overlap,Links.segment(overlap,Vector2i(3,y)))
	fold = Rules.resolve_fold(overlap,0,Vector2i(1,1),Vector2i.RIGHT)
	expect(fold.valid and pieces(fold.steps.front().state) == 1 and fold.state.stacks[Vector2i(3,1)] == [0],"same-color overlap joins both pieces before cutting")
	expect(fold.cut_count == 2 and pieces(fold.state) == 2, "rejoined edge triggers a new cut")
	var cells := [Vector2i(0,2),Vector2i(0,3),Vector2i(2,2),Vector2i(2,3),Vector2i(1,2)]
	state = Links.configure(Rules.new_state(Vector2i(7,6),cells,[]),Vector2i(0,3),Vector2i.RIGHT)
	var first := Links.entry(state)
	var cut := Links.sever(state,first)
	expect(not Links.segment(cut,Vector2i(1,3)).covered and Links.entry(cut).is_empty(),"stop at gap")
	expect(Links.segment(cut,Vector2i(2,3)).colors == [0],"far region untouched")
	state = Links.configure(Rules.new_state(Vector2i(7,6),[a,b,c],[a,b,c]),Vector2i(2,2),Vector2i.DOWN)
	expect(Links.entry(state).colors == [0,1],"both overlapping materials")
	state = Links.sever(state,Links.entry(state))
	fold = Rules.resolve_fold(state,0,b,Vector2i.LEFT)
	expect(not fold.valid,"adjacent detached piece cannot supply stationary side")


class ProbeMotion extends Motion:
	var lower := true
	func draw_half(board: Control, above: bool) -> void:
		if above or lower:
			super.draw_half(board,above)


func _pixels(board: Control, probe: ProbeMotion) -> int:
	probe.lower = true
	board.queue_redraw()
	await RenderingServer.frame_post_draw
	var full := root.get_texture().get_image()
	probe.lower = false
	board.queue_redraw()
	await RenderingServer.frame_post_draw
	var hidden := root.get_texture().get_image()
	var count := 0
	for y in range(full.get_height()):
		for x in range(full.get_width()):
			if full.get_pixel(x,y) != hidden.get_pixel(x,y):
				count += 1
	return count


func _occlusion(theme: Resource = null) -> void:
	var board := Board.new()
	root.add_child(board)
	board.position = Vector2(60,150)
	board.size = Vector2(310,300)
	var cells := []
	for x in range(2,5):
		for y in range(1,5):
			cells.append(Vector2i(x,y))
	board.state = Links.configure(Rules.new_state(Vector2i(7,6),cells,[]),Vector2i(2,3),Vector2i.RIGHT)
	board.goals = [[],[]]
	var probe := ProbeMotion.new()
	board.scissors = probe
	if theme != null:
		board.size.y = 460
		board.apply_art(theme)
		expect(probe.ocean, "ocean crab")
	probe.park(board.state)
	if probe.ocean:
		expect(probe.position==Vector2(0,3),"crab waits on rim")
	var counts := []
	for x in [1.15,1.85,2.3,3.2,6.0]:
		probe.position = Vector2(x,3)
		counts.append(await _pixels(board,probe))
	print("Visible lower-pass pixels outside / entering / handle entering / inside / exited: ",counts)
	if probe.ocean:
		expect(counts[0] > counts[1] and counts[1] > counts[2] and counts[2]==0,"short crab shadow disappears under paper")
	else:
		expect(counts[0] > counts[1] and counts[1] > counts[2] and counts[2] > 0,"gradual lower pass occlusion")
	expect(counts[3] == 0 and absi(counts[0]-counts[4]) < 12,"blocked inside and restored exterior silhouette")
	probe.position = Vector2(6, 3)
	probe.lower = true
	board.queue_redraw()
	await RenderingServer.frame_post_draw
	var shown := root.get_texture().get_image()
	probe.active = true
	board.queue_redraw()
	await RenderingServer.frame_post_draw
	var cutting := root.get_texture().get_image()
	probe.active = false
	probe.show_range = false
	board.queue_redraw()
	await RenderingServer.frame_post_draw
	var hidden := root.get_texture().get_image()
	expect(shown.get_data() != hidden.get_data(), "range switch changes idle view")
	expect(cutting.get_data() == hidden.get_data(), "no sensor while active")
	probe.show_range = true
	board.queue_redraw()
	await RenderingServer.frame_post_draw
	expect(root.get_texture().get_image().get_data() == shown.get_data(), "restore sensor after stroke")
	# Measure the paper itself without the dashed overlay on the sampled row.
	probe.show_range = false
	# Each cut exposes the board immediately behind the settled edge.
	probe.visible = true
	probe.position = Vector2(6, 3)
	var sample := Vector2i((board.position + board._cell_rect(Vector2i(2, 3)).position
		+ Vector2(board.tile() * 0.5, 0)).round())
	for x in range(2, 5):
		var step := Links.segment(board.state, Vector2i(x, 3))
		board.state = Links.sever(board.state, step)
		board.queue_redraw()
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		for column in range(2, 5):
			var offset := roundi((column - 2) * board.tile())
			var pixel := frame.get_pixelv(sample + Vector2i(offset, 0))
			var is_open := pixel.is_equal_approx(board.cell_colors[0]) or pixel.is_equal_approx(board.cell_colors[1])
			expect(is_open == (column <= x), "Only completed cuts expose the board")
	board.queue_free()
