extends SceneTree
## Exercise actual board draws along baked routes, including compound previews.
const Catalog = preload("res://levels/catalog.gd")
const Branch = preload("res://levels/challenges/challenge_catalog.gd")
const Session = preload("res://board/session.gd")
const Table = preload("res://board/hint_table.gd")
var board := preload("res://presentation/board_view.gd").new()
var capture := "capture" in OS.get_cmdline_user_args()


func _initialize() -> void:
	run.call_deferred()


func frame(tag := "") -> void:
	board.queue_redraw()
	await process_frame
	if capture and not tag.is_empty():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[-1].path_join(tag + ".png"))


func check_trigger_cells() -> void:
	var cue = board.cues
	var none := Vector2i(-1,-1)
	var old := Vector2i(3,2)
	var entering := Vector2i(2,1)
	var button := Vector2i(0,4)
	var state := {"turntable":{"pivot":Vector2i(2,2),"button":none},
		"wave":{"cell":Vector2i(4,1)},"plates":[{"cell":button}]}
	var turn := {"kind":"turn","data":{"contact":old}}
	var fold := {"valid":true,"steps":[turn,{"kind":"wave"},{"kind":"scissors"}],
		"moves":[{"final":none},{"final":entering}]}
	# An already submerged paper can be first in the cargo iterator.
	assert(cue.trigger_cells(state,fold) == {entering:true, state.wave.cell:true})
	fold.valid = false
	assert(cue.trigger_cells(state,fold).is_empty())
	assert(cue.trigger_cells(state,{}).is_empty())
	fold.valid = true
	fold.steps = [turn]
	state.turntable.button = button
	assert(cue.trigger_cells(state,fold) == {button:true})
	fold.steps = [{"kind":"vine","indices":[0]}]
	assert(cue.trigger_cells(state,fold) == {button:true})
	var transfer := {"valid":true,"cuts":[old],"transfer_from":entering,"transfer_to":button}
	assert(cue.trigger_cells(state,transfer) == {old:true,entering:true,button:true})
	transfer.valid = false
	assert(cue.trigger_cells(state,transfer).is_empty())


func run() -> void:
	check_trigger_cells()
	root.size = Vector2i(430,820)
	root.add_child(board)
	board.size = Vector2(398,560)
	board.position = Vector2(16,130)
	var cue = board.cues
	cue.start_goals()
	cue.advance(cue.OPEN_TIME * 0.25)
	assert(cue.goal_strength(false) > cue.goal_strength(true))
	cue.advance(cue.OPEN_TIME * 0.5)
	assert(cue.goal_strength(false) > 0.9 and cue.goal_strength(true) == 0)
	cue.start_goals(true)
	cue.advance(cue.RETURN_TIME / 2)
	assert(cue.goal_strength(false) > 0 and cue.goal_strength(false) < 0.7)
	cue.advance(cue.RETURN_TIME / 2)
	assert(cue.goal_strength(false) == 0)
	const Wave = preload("res://presentation/wave_art.gd")
	for shared in [true,false]:
		assert(absf(Wave.unit_for(47,shared)-Wave.unit_for(48,shared)) < 0.1)
	var a := Vector2i.ZERO
	var b := Vector2i.RIGHT
	var c := Vector2i(3,2)
	var sample := {"stacks":{a:[0,1],b:[1],c:[0]},"helpers":{1:true}}
	cue.settled({}, sample, [{a:true},{}])
	assert(cue.extras == {c:true})
	var shared := [{a:true},{a:true,b:true}]
	assert(cue.confirm_matches({"stacks":{}},sample,shared))
	assert(cue.matched == {a:-1,b:1})
	assert(not cue.confirm_matches(sample,sample,shared))
	cue.lead({"kind":"turn"},0.30)
	assert(cue.preparing.is_empty())
	cue.lead({"kind":"turn"},0.12)
	assert(cue.preparing=="turn")
	cue.end_lead()
	sample.stacks[a] = [1]
	cue.settled({}, sample, [{a:true},{}])
	assert(cue.extras.is_empty())
	var levels := Catalog.all()
	for branch in 3:
		levels.append_array(Branch.pair(branch))
	var table := Table.new(levels)
	var folds := 0
	for i in levels.size():
		var level: Dictionary = levels[i]
		var session := Session.new(level)
		board.state = session.state
		board.goals = session.goals
		board.apply_art(level.art)
		cue.clear()
		cue.start_goals()
		cue.advance(0.26)
		var devices := board._device_cells(session.state.entry)
		if session.state.has("wave"):
			assert(devices.has(session.state.wave.cell))
		if session.state.has("turntable") and session.state.turntable.button.x >= 0:
			assert(devices.has(session.state.turntable.button))
		await frame("start%d"%[i+1])
		while not session.won():
			var h := table.suggest(i,session.state,session.history)
			if not h.has("paper") or session.history.size() > 40:
				push_error("Missing route for " + level.id)
				quit(1)
				return
			var fold := session.preview(h.paper,h.cell,h.direction)
			assert(fold.valid)
			assert(cue.piece(session.state,h.cell,h.paper).has(h.cell))
			board.selected = h.cell
			board.paper = h.paper
			board.direction = h.direction
			board.preview = fold
			var marks: Dictionary = cue.trigger_cells(session.state,fold)
			if i == 19 and session.history.size() == 2:
				assert(fold.has("wave") and fold.has("turn") and fold.cut_count > 0)
				assert(marks.size() == 2 and marks.has(session.state.wave.cell))
			if fold.has("turn") and session.state.turntable.button.x >= 0:
				assert(marks.has(session.state.turntable.button))
			if fold.transfer_from.x >= 0:
				assert(marks.has(fold.transfer_from) and marks.has(fold.transfer_to))
			for cell in fold.cuts:
				assert(marks.has(cell))
			await frame("turn%d"%[i+1] if fold.has("turn") else "")
			board.preview = {}
			board.selected = board.Rules.NONE
			var before := session.state
			if not session.commit(fold):
				quit(1)
				return
			board.state = session.state
			board.scissors.park(session.state)
			cue.settled(before,session.state,session.goals,fold.has("wave"))
			if fold.has("turn") or fold.has("wave"):
				var gained := cue.confirm_matches(before,session.state,session.goals)
				cue.advance(0.24)
				if i == 19 and session.history.size() == 3:
					assert(gained and cue.matched.size()==3)
					await frame("wave20")
				cue.advance(0.30)
				assert(cue.match_time==0.0)
			await frame("land%d"%[i+1] if session.history.size()==1 else "")
			folds += 1
	print("Board feedback: %d levels, %d folds"%[levels.size(),folds])
	board.queue_free()
	await process_frame
	quit()
