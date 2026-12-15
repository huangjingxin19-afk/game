extends SceneTree

const Lab = preload("res://tests/blower_lab.tscn")
const Rules = preload("res://board/fold_rules.gd")
const Wave = preload("res://board/mechanisms/wave.gd")


func sweep(stacks: Dictionary, hit: Vector2i, grade: int, holes := {}, walls := {}, sever := false) -> Dictionary:
	var state := Rules.new_state(Vector2i(8,4),[],[])
	state.stacks = stacks
	state.holes = holes
	state.wall_edges = walls
	state.links = Rules.Paper.initial_links(stacks)
	if sever:
		state.links[0].clear()
	state.wave = {"cell":hit,"direction":Vector2i.RIGHT,"grade":grade}
	var original := state.duplicate(true)
	var result := Wave.resolve({"stacks":{}},state)
	check(state==original and Wave.resolve(state,state).is_empty(),"preview isolation and no repeat")
	return result


func check_path() -> void:
	var a := Vector2i(0,1)
	var b := Vector2i(2,1)
	var c := Vector2i(4,1)
	var row := sweep({a:[2],b:[1,0],c:[3]},b,2)
	check(row.state.stacks=={b:[2],c:[1,0],Vector2i(6,1):[3]},"both sides, all layers, stable stack")
	var front := Vector2i(6,1)
	var stopped := sweep({a:[1],b:[0],front:[2]},b,3,{}, {Vector4i(4,1,4,2):true})
	check(stopped.state.stacks=={b:[1],Vector2i(3,1):[0],front:[2]},"reef shields far paper and stops queue")
	var edge := sweep({a:[1],front:[0]},a,3)
	check(edge.state.stacks=={Vector2i(3,1):[1],Vector2i(7,1):[0]},"independent rim stop")
	var side := b+Vector2i.DOWN
	var relay := sweep({b:[0],side:[0],side+2*Vector2i.RIGHT:[1]},b,3)
	check(relay.data.groups[1].start==1 and relay.data.groups[1].distance==2,"transfer remaining ticks")
	check(relay.state.stacks.has(Vector2i(6,2)) and relay.state.links[0].size()==1,"relay keeps shape")
	var slit := sweep({b:[0],side:[0]},b,2,{},{},true)
	check(slit.state.stacks=={c:[0],side:[0]} and slit.state.links[0].is_empty(),"cut piece out of lane stays put")
	var hole := sweep({a:[0],a+Vector2i.DOWN:[0],c:[1]},c,3,{side:true})
	check(hole.state.stacks.has(Vector2i(1,1)) and hole.state.stacks.has(Vector2i(7,1)),"hole stops whole piece only")
	var joined := sweep({a:[0],a+Vector2i.RIGHT:[0],b:[0]},b,2)
	check(joined.data.groups.size()==1 and joined.state.stacks.size()==3 and joined.state.links[0].size()==2,"one impulse per sheet")


var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func run() -> void:
	check_path()
	var lab = Lab.instantiate()
	root.add_child(lab)
	await process_frame
	var board = lab.board
	var count := 0
	for theme in 2:
		lab.theme_choice.select(theme)
		for way in 4:
			for grade in range(1,4):
				for shape in 4:
					for gap in 4:
						count += 1
						board.setup(way, grade, shape, gap, theme)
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
	board.setup(1,2,1,1,0)
	var hit := Vector2i(3,1)
	check(not board.prepare_push(hit, Vector2i.ZERO, 1), "invalid direction")
	check(not board.prepare_push(hit, Vector2i.DOWN, 4), "invalid power")
	board.state.holes = {Vector2i(3,2):true}
	check(board.prepare_push(hit, Vector2i.DOWN, 2) and board.push.distance==0, "stop before hole")
	board.state.holes.clear()
	board.state.stacks[hit] = [0,1]
	check(board.prepare_push(hit, Vector2i.DOWN, 1, 1) and board.push.groups.size()==2 and board.push.stationary.is_empty(), "both stacked layers")
	board.state = board.state.duplicate(true)
	await process_frame
	await process_frame
	check(board.push == null, "state change clears stale presentation")
	lab.theme_choice.select(1)
	lab._reset()
	lab._action("吹风")
	lab._action("单帧")
	var paused_at: float = board.elapsed
	lab._process(0.25)
	check(paused_at > 0 and board.elapsed == paused_at, "pause")
	lab._action("暂停 / 继续")
	lab.choices[4].select(2)
	lab._process(0.4)
	check(is_equal_approx(board.elapsed, paused_at + 0.1), "quarter speed")
	lab._action("重置")
	check(board.elapsed < 0 and board.lift == 0, "reset button")
	print("Blower cases: ", count, " failures: ", failures)
	quit(int(failures > 0))
