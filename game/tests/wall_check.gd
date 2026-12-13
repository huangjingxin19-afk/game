extends SceneTree
## Targeted edge-wall checks. No catalog, player save or formal puzzle changes.
const Rules = preload("res://board/fold_rules.gd")
const Level = preload("res://levels/level_data.gd")
const Session = preload("res://board/session.gd")
const Store = preload("res://board/progress_store.gd")
const Hint = preload("res://board/hint_table.gd")
const Push = preload("res://presentation/blower/push_motion.gd")
const Motion = preload("res://presentation/scissor_motion.gd")
const SIZE := Vector2i(7, 6)
const START := Vector2i(1, 1)
const LINE := [Vector2i(0, 1), START, Vector2i(2, 1)]
var checks := 0
var failures := 0


func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _initialize() -> void:
	configuration()
	folds()
	scissors()
	for theme in ["ocean", "sky"]:
		wind(theme)
	print("Wall checks: %d, failures: %d" % [checks, failures])
	quit(int(failures > 0))


func configuration() -> void:
	var level := Level.new()
	level.wall_segments = [Vector4i(3,4,3,1), Vector4i(3,1,3,2), Vector4i(1,2,4,2)]
	var edges: Dictionary = level.to_level().state.wall_edges
	expect(edges.size() == 6 and edges.has(Vector4i(3,1,3,2)), "normalize reversed and overlapping runs")
	for bad in [Vector4i(1,1,2,2), Vector4i.ZERO, Vector4i(1,1,8,1), Vector4i(0,0,0,1)]:
		level.wall_segments = [bad]
		expect(level.to_level().is_empty(), "invalid segment " + str(bad))
	level.wall_segments = [Vector4i(1,1,1,2)]
	level.holes = [START]
	expect(level.to_level().is_empty(), "hole does not supply a second cell")
	level.holes.clear()
	level.cyan.assign(LINE)
	expect(level.to_level().is_empty(), "initial bond cannot straddle wall")


func fold(state: Dictionary) -> Dictionary:
	return Rules.resolve_fold(state, Rules.CYAN, START, Vector2i.RIGHT)


func folds() -> void:
	var stop := Vector4i(3,1,3,2)
	var target := Vector2i(3,1)
	var blocked := Rules.new_state(SIZE, LINE, [], target)
	Rules.Walls.configure(blocked, [stop])
	var session := Session.new({"state":blocked, "goals":[[],[]]})
	var attempt := session.preview(0, START, Vector2i.RIGHT)
	expect(attempt.reason == "wall" and attempt.blocked_edge == stop and attempt.cuts.is_empty()
			and not session.commit(attempt) and session.history.is_empty(), "wall before cutter, no move")
	var along := Rules.new_state(SIZE, LINE, [], target)
	Rules.Walls.configure(along, [Vector4i(0,2,4,2)])
	expect(fold(along).cuts == [target], "sliding alongside wall allows cutter")
	var portal := Rules.new_state(SIZE, LINE, [], Rules.NONE, Rules.FIXED_PORTAL, target, Vector2i(5,1))
	Rules.Walls.configure(portal, [Vector4i(4,1,4,2)])
	expect(fold(portal).transfer_to == portal.exit, "teleport skips intermediate walls")
	portal = Rules.new_state(SIZE, LINE, [], Rules.NONE, Rules.FIXED_PORTAL, target, Vector2i(5,1))
	Rules.Walls.configure(portal, [stop])
	expect(fold(portal).reason == "wall", "wall before portal blocks entry")

	# The two lanes never cross a wall individually. Their shared bond does.
	var parallel := Vector4i(2,2,3,2)
	var wide := Rules.new_state(SIZE, [START, Vector2i(1,2), Vector2i(2,1)], [])
	Rules.Walls.configure(wide, [parallel])
	expect(fold(wide).get("blocked_edge") == parallel, "bond would land astride wall")
	var swept := Rules.new_state(SIZE, LINE + [Vector2i(0,2)], [])
	Rules.Walls.configure(swept, [parallel])
	expect(fold(swept).get("blocked_edge") == parallel, "bond sweeps tip before landing beyond it")
	var slit := swept.duplicate(true)
	slit.links[0].erase(Rules.Links.edge(Vector2i(0,1), Vector2i(0,2)))
	expect(fold(slit).valid and Hint.state_key(slit) != Hint.state_key(swept), "slit changes fold and hint key")


func scissors() -> void:
	var level := Level.new()
	level.id = "wall_test"
	level.scissors_start = Vector2i(0,3)
	level.wall_segments = [Vector4i(2,3,2,4)]
	for x in 4:
		for y in range(2, 5):
			if Vector2i(x,y) != Vector2i(2,3):
				level.cyan.append(Vector2i(x,y))
	var layout := level.to_level()
	var session := Session.new(layout)
	var motion := Motion.new()
	if not session.commit(session.preview(0, Vector2i(3,3), Vector2i.LEFT)) or not motion.start(session.take_steps()):
		expect(false, "scissors start after legal fold")
		return
	motion.tick(100)
	var state := session.state
	expect(session.actions[0][5] == 2 and state.stacks.size() == 9
			and Rules.Links.segment(state, Vector2i(2,3)).colors == [0], "stop on tip with remaining bond")
	expect(Rules.Links.entry(state).is_empty(), "sensor cannot see beyond tip through old slit")
	var path := "user://wall-test-%d.json" % Time.get_ticks_usec()
	var store := Store.new([layout], path)
	var saved := store.save_progress({}, 0, Rules.AUTO, session)
	var loaded := store.load_progress()
	expect(saved == OK and loaded.has("session") and loaded.session.state == state
			and loaded.session.undo() and loaded.session.state == layout.state, "reload and undo stopped cut")
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


func wind(theme: String) -> void:
	var paper := Vector2i(2,2)
	for x in [4,3,1]:
		var state := Rules.new_state(SIZE, [paper], [])
		var wall := Vector4i(x,2,x,3)
		Rules.Walls.configure(state, [wall])
		var push := Push.new()
		var ready := push.prepare(state, theme, paper, Vector2i.RIGHT, 3, Rules.AUTO)
		if x == 1:
			expect(not ready, theme + " upstream blocked")
			continue
		if ready:
			push.flow.sample_time(push.flow.duration())
		expect(ready and push.distance == x-3 and push.blocked_edge == wall and push.flow.power == 3
				and push.flow.travel == x-3 and state.stacks.has(paper), "%s travel %d" % [theme, x-3])
