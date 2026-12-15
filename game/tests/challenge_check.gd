extends SceneTree
## Run headless for gameplay checks, or pass -- capture to save real pointer playback.
const C = preload("res://levels/challenges/challenge_catalog.gd")
const R = preload("res://board/fold_rules.gd")
const Storage = preload("res://board/challenge_store.gd")
var capture := "capture" in OS.get_cmdline_user_args()
var failures := 0
var game
var path := "user://branch-%d.json"%Time.get_ticks_usec()
var frames := 0

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> void:
	if not value:
		failures += 1
		push_error(label)

func shot(label: String) -> void:
	if not capture:
		return
	await RenderingServer.frame_post_draw
	var dest := ProjectSettings.globalize_path("res://../.runtime/branches-tall/" if "tall" in OS.get_cmdline_user_args() else "res://../.runtime/branches-release/")
	DirAccess.make_dir_recursive_absolute(dest)
	root.get_texture().get_image().save_png(dest+label+".png")

func frame(id: String) -> void:
	if capture and not "tall" in OS.get_cmdline_user_args():
		await shot("%s-%04d"%[id,frames])
		frames += 1
	else:
		await process_frame

func run() -> void:
	game = preload("res://scenes/game.tscn").instantiate()
	game.store = preload("res://board/progress_store.gd").new(game.levels,path)
	game.preferences.path = path+".cfg"
	root.add_child(game)
	await process_frame
	var map = game.pixel_nodes.level_map
	map.skip_intro()
	check(map.branches==[-1,-1,-1],"locked")
	for l in game.levels:
		game.completed_ids[l.id]=true
	for id in game.tutorials.guides:
		game.tutorials.read_ids[id]=true
	game._open_level(1)
	var main = game.session
	var h = game.hint_table.suggest(1,main.state,[])
	main.commit(main.preview(h.paper,h.cell,h.direction))
	game._persist()
	game._show_levels()
	check(map.branches==[0,0,0] and map.progress.counts==[10,10,10],"old profile")
	for branch in [1,0,2]:
		map.camera.locate(map.points[branch*10+9])
		map._place()
		for n in 4: await process_frame
		await shot("branch%d"%branch)
		var pos: Vector2 = map.markers[10*branch+9].position+Vector2(15,15)+map.BranchArt.OFFSET[branch]
		map._pointer(7,pos,true,false)
		map._pointer(7,pos,false,false)
		check(game.modal=="branch","branch hit %s"%branch)
		await process_frame
		await shot("list%d"%branch)
		for level in C.pair(branch):
			if game.modal!="branch":
				game.challenges.show(branch,game)
			game.overlay_actions.get_child(level.slot).pressed.emit()
			for n in 4: await process_frame
			await play(level)
			if failures:
				break
			if not capture and level.slot==0:
				game.overlay_actions.get_child(0).pressed.emit()
				check(game.challenges.current.slot==1,"sibling")
				game._pause()
				game._manual_save(true)
			else:
				game._leave_result()
			check(game.modal=="branch" and game.levels.size()==30 and game.session==main and game.level_index==1,"restore")
			check(game.store.load_progress().session.actions==main.actions,"main untouched")
		game._close_dialog()
		if failures:
			break
		check(map.branches[branch]==2,"badge")
		await shot("won%d"%branch)
	if failures==0 and not capture:
		game.challenges.show(0,game)
		game.challenges.enter("forest_challenge_01",game)
		check(game.session.actions.is_empty(),"clean replay")
		game._restart()
		game._pause()
		game._manual_save(true)
		game._close_dialog()
	var fresh := Storage.new()
	fresh.path = game.challenges.store.path
	fresh.restore()
	check(fresh.records.size()==6,"six records")
	for branch in 3:
		for l in C.pair(branch):
			check(fresh.record(l).get("best",0)==l.minimum,l.id+" best")
			l.layout_revision+=1
			check(fresh.record(l)=={"won":true},"retain badge")
	check(fresh.clear()==OK and not FileAccess.file_exists(fresh.path+".bak"),"clear")
	game.store.clear_progress()
	game.game_audio.set_music(false)
	await create_timer(1.5).timeout
	game.queue_free()
	await process_frame
	print("Challenge failures: ",failures)
	quit(int(failures>0))

func play(level: Dictionary) -> void:
	var id: String = level.id
	var s = game.session
	print("Playing ",id)
	check(game.challenges.current.get("id")==id,"open")
	game._request_hint()
	check(game.hint_stage==1 and game.board.help_cell==R.NONE,"idea")
	game._request_hint()
	check(game.hint_stage==2 and game.board.help_cell==R.NONE,"purpose")
	game._request_hint()
	check(game.hint_stage==3 and game.board.help_direction!=Vector2i.ZERO,"reveal")
	game._restart()
	frames=0
	await process_frame
	await shot(id)
	var middle := false
	var events := []
	var transfers := []
	var cuts := {}
	var papers := {}
	var buried := 0
	for j in level.minimum:
		var h = game.hint_table.suggest(0,s.state,s.history)
		if h.get("remaining",-1)!=level.minimum-j:
			check(false,id+" bad hint "+str(j))
			return
		var f = s.preview(h.paper,h.cell,h.direction)
		check(f.valid,"valid")
		papers[h.paper]=true
		if f.transfer_from!=R.NONE:
			transfers.append(f.transfer_from)
		if not f.cuts.is_empty():
			cuts[h.paper]=true
		if not f.has("turn") and s.state.has("turntable") and s.state.turntable.button in s.state.stacks:
			middle=true
		for step in f.steps:
			events.append(step.kind)
		var start: Vector2=game.board.get_global_transform_with_canvas()*game.board._center(h.cell)
		var end: Vector2=start+Vector2(h.direction)*game.board.tile()*0.45
		var stack: Array=s.state.stacks[h.cell]
		for tap in stack.size():
			if (game.selection if game.selection in stack else stack.back())==h.paper:
				break
			buried+=1
			game._touch(1,start,true,false)
			game._touch(1,start,false,false)
		game._touch(1,start,true,false)
		game._drag(1,end)
		if capture:
			for z in 6: await frame(id)
		game._touch(1,end,false,false)
		while game.animating:
			await frame(id)
		await process_frame
		if s.actions.size()!=j+1 or s.state!=f.state:
			check(false,id+" pointer "+str(j))
			return
		if capture:
			for z in 6: await frame(id)
		if not s.won():
			var saved := Storage.new()
			saved.path=game.challenges.store.path
			saved.restore()
			var copy = saved.resume(level).session
			check(copy.state==s.state and copy.undo() and copy.state==s.history.back(),"restore undo")
			if j==0 and not capture:
				game._pause()
				game._manual_save(true)
				check(game.modal=="branch" and game.levels.size()==30,"pause exit")
				game.challenges.enter(level.id,game)
				check(s.state==game.session.state,"pause resume")
				s=game.session
	print(id," ",events," folded=",papers," cuts=",cuts," transfers=",transfers," taps=",buried)
	check(s.won() and game.modal=="result" and game.completed_ids.size()==30,"result")
	check(papers.size()==level.state.paper_ids.size(),id+" uses every sheet")
	match id:
		"ocean_challenge_01":
			check(buried>0 and events.has("turn") and events.has("scissors"),"buried crease")
		"ocean_challenge_02":
			check(",".join(events).contains("turn,wave,scissors"),"relay")
		"forest_challenge_01":
			check(events.count("vine")>=2 and cuts.has(0),"tree gates")
		"forest_challenge_02":
			check(cuts.has(0) and cuts.has(1),"shared cutter")
		"sky_challenge_01":
			check(middle and events.count("turn")==2 and cuts.has(0) and events.has("wave"),"hold and release")
		"sky_challenge_02":
			check(transfers.size()>=2 and transfers[0]!=transfers[1],"different entries")
	await shot(id+"-done")
