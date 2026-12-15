extends SceneTree
## Exercise cold restoration through the real main and challenge save readers.
const Store = preload("res://board/progress_store.gd")
const BranchStore = preload("res://board/challenge_store.gd")
const Catalog = preload("res://levels/challenges/challenge_catalog.gd")
const Session = preload("res://board/session.gd")
const Table = preload("res://board/hint_table.gd")
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func one_move(level: Dictionary):
	var session := Session.new(level)
	var h := Table.new([level]).suggest(0, session.state, [])
	check(session.commit(session.preview(h.paper,h.cell,h.direction)), "fixture fold")
	return session


func run() -> void:
	root.size = Vector2i(430,820)
	var game = preload("res://scenes/game.tscn").instantiate()
	var path := "user://entry-%d.json"%OS.get_process_id()
	game.store = Store.new(game.levels,path)
	game.preferences.path = path+".cfg"
	var done := {}
	for i in 10:
		done[game.levels[i].id] = true
	var main = one_move(game.levels[1])
	check(game.store.save_progress(done,1,-1,main)==OK,"write main")
	var branch := BranchStore.new()
	branch.path = path+".challenges.json"
	var level: Dictionary = Catalog.pair(0)[1]
	check(branch.save(level,one_move(level),-1)==OK,"write branch")
	root.add_child(game)
	await process_frame
	game.pixel_nodes.level_map.skip_intro()
	var cue = game.board.cues
	for challenge in [false,true]:
		for first in [true,false]:
			if challenge:
				game.challenges.enter(level.id,game)
			else:
				game._select_level(1)
			check(game.session.history.size()==1,"restored move")
			check(cue.reminder==first and (cue.pulse>0)==first,"only on cold entry")
			game._pause()
			game._resume_game()
			check(cue.pulse==0,"pause is silent")
			if not first:
				game._restart()
				check(cue.pulse==cue.OPEN_TIME and not cue.reminder,"restart highlights")
			game._show_levels()
	game.completed_ids.clear()
	for i in 3:
		game._open_level(i)
		check(game.coach.guiding_goals and cue.pulse==0,"coach alone controls opening")
		game.completed_ids[game.levels[i].id]=true
	game._open_level(3)
	check(game.modal=="tutorial" and cue.pulse==0,"wait for lesson")
	game.tutorials.close()
	check(cue.pulse==cue.OPEN_TIME,"show goals after lesson")
	game.game_audio.set_music(false)
	await create_timer(2.5).timeout
	branch.clear()
	game.store.clear_progress()
	game.queue_free()
	await process_frame
	print("Goal entry failures: ",failures)
	quit(int(failures>0))
