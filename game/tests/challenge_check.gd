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
	const Challenges = preload("res://scenes/challenges.gd")
	check(Challenges.award({"won":true,"best":9},8)=="刷新纪录！","improved best")
	for prior in [{"won":true},{"won":true,"best":8},{"won":true,"best":7}]:
		check(Challenges.award(prior,8).is_empty(),"no false record")
	if DisplayServer.get_name() == "headless":
		root.size = Vector2i(430,820)
	game = preload("res://scenes/game.tscn").instantiate()
	game.store = preload("res://board/progress_store.gd").new(game.levels,path)
	game.preferences.path = path+".cfg"
	root.add_child(game)
	await process_frame
	var map = game.pixel_nodes.level_map
	map.skip_intro()
	check(map.branches==[-1,-1,-1,-1,-1,-1],"locked")
	for n in game.levels.size():
		game.completed_ids[game.levels[n].id]=true
		game.challenges.refresh(game)
		for k in 6:
			check((map.branches[k]>=0)==(n+1>=[10,10,18,20,27,30][k]),"unlock %d %d"%[n,k])
		check(game.challenges.unlock_note(n+1).is_empty() == (n+1 not in [10,18,20,27,30]),"unlock note")
		if n in [17,26]:
			game.challenges.enter(game.challenges.pairs[n/10][1].id,game)
			check(game.challenges.current.is_empty(),"second challenge remains locked")
	for id in game.tutorials.guides:
		game.tutorials.read_ids[id]=true
	game._open_level(1)
	var main = game.session
	var h = game.hint_table.suggest(1,main.state,[])
	main.commit(main.preview(h.paper,h.cell,h.direction))
	game._persist()
	game._show_levels()
	check(map.branches==[0,0,0,0,0,0] and map.progress.counts==[10,10,10],"old profile")
	check(map.branch_cues.is_empty(),"old profile does not replay arrow animation")
	await process_frame
	map.camera.locate(map.points[9])
	map._place()
	map.announce_branches(10)
	map.announce_branches(20)
	map.motion_enabled=false
	map._advance_branch_cues(1.0)
	check(map.branch_cues=={0:2.0,1:2.0,3:3.0},"only visible cues advance with motion off")
	map._advance_branch_cues(2.1)
	check(map.branch_cues=={3:3.0},"both forest cues expire")
	map.motion_enabled=true
	for branch in [1,0,2]:
		for level in C.pair(branch):
			var k: int = 2*branch+level.slot
			var anchor: int = C.ANCHORS[k]-1
			map.camera.locate(map.points[anchor])
			map._place()
			for n in 4: await process_frame
			await shot("branch%d"%k)
			var pos: Vector2 = map.markers[anchor].position+Vector2(15,15)+map.BranchArt.OFFSET[k]
			pos += Vector2(-8,-16)
			map._pointer(7,pos,true,false)
			map._pointer(7,pos+Vector2.DOWN*10,false,false)
			check(game.challenges.current.is_empty(),"drag over challenge icon scrolls")
			map.camera.locate(map.points[anchor])
			map._place()
			map._pointer(7,pos,true,false)
			map._pointer(7,pos,false,false)
			check(game.challenges.current.get("id")==level.id,"direct branch tap %d"%k)
			check(not map.branch_cues.has(k),"opening a challenge dismisses its cue")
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
			check(game.modal=="" and game.levels.size()==30 and game.session==main and game.level_index==1,"restore")
			check(game.store.load_progress().session.actions==main.actions,"main untouched")
		game._close_dialog()
		if failures:
			break
		check(map.branches[branch*2]==2 and map.branches[branch*2+1]==2,"badge")
		await shot("won%d"%branch)
	if failures==0 and not capture:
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
	var hint: Dictionary = game.hint_result
	check(game.hint_stage==3 and game.board.help_cell==hint.cell,"reveal")
	if s.state.stacks[hint.cell].back()!=hint.paper:
		check(game.board.help_direction==Vector2i.ZERO and game._hint().contains("切换"),"select layer before arrow")
	else:
		check(game.board.help_direction==hint.direction,"visible arrow")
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
	var sounds := []
	var listen := func(cue): sounds.append(cue)
	game.game_audio.cue_played.connect(listen)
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
		sounds.clear()
		game._touch(1,end,false,false)
		var push_drawn := false
		while game.animating:
			await frame(id)
			var push = game.board.push
			# The flow clock also advances when a static layer masks the push.
			if push != null and push.flow.travel > 0 and push.frame != Transform2D.IDENTITY:
				push_drawn = true
		if f.has("wave") and DisplayServer.get_name() != "headless":
			check(push_drawn,id+" push must render during playback")
		await process_frame
		if f.has("wave") or f.has("turn"):
			var gained := false
			for p in s.goals.size():
				for cell in s.goals[p]:
					if p in s.state.stacks.get(cell,[]) and p not in s.history.back().stacks.get(cell,[]):
						gained = true
			check(sounds.count(&"goal")==int(gained and not s.won()),id+" relay goal cue")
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
				check(game.modal=="" and game.levels.size()==30,"pause exit")
				game.challenges.enter(level.id,game)
				check(s.state==game.session.state,"pause resume")
				s=game.session
	game.game_audio.cue_played.disconnect(listen)
	print(id," ",events," folded=",papers," cuts=",cuts," transfers=",transfers," taps=",buried)
	check(s.won() and game.modal=="result" and game.completed_ids.size()==30,"result")
	check(papers.size()==level.state.paper_ids.size(),id+" uses every sheet")
	check(game.overlay_title.text=="首次挑战成功！", "first win "+id)
	match id:
		"ocean_challenge_01":
			check(buried>0 and events.count("turn")==2 and events.has("wave") and events.has("scissors"),"two launches and buried crease")
		"ocean_challenge_02":
			check(",".join(events).contains("turn,wave,turn,scissors"),"storm: spin, wave, second spin and snip")
		"forest_challenge_01":
			check(events.count("vine")>=2 and cuts.has(0),"tree gates")
		"forest_challenge_02":
			check(cuts.has(0) and cuts.has(1),"shared cutter")
		"sky_challenge_01":
			check(middle and events.count("turn")==2 and cuts.has(0) and events.has("wave"),"hold and release")
		"sky_challenge_02":
			check(transfers.size()>=2 and transfers[0]!=transfers[1],"different entries")
	await shot(id+"-done")
