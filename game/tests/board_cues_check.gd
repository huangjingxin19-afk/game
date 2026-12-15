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


func run() -> void:
	root.size = Vector2i(430,820)
	root.add_child(board)
	board.size = Vector2(398,560)
	board.position = Vector2(16,130)
	var cue = board.cues
	var a := Vector2i.ZERO
	var b := Vector2i.RIGHT
	var c := Vector2i(3,2)
	var sample := {"stacks":{a:[0,1],b:[1],c:[0]},"helpers":{1:true}}
	cue.settled({}, sample, [{a:true},{}])
	assert(cue.extras == {c:true})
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
		cue.pulse = 0.89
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
			if i == 19 and session.history.size() == 3:
				await frame("wave20")
			await frame("land%d"%[i+1] if session.history.size()==1 else "")
			folds += 1
	print("Board feedback: %d levels, %d folds"%[levels.size(),folds])
	board.queue_free()
	await process_frame
	quit()
