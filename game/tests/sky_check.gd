extends SceneTree
const Catalog = preload("res://levels/catalog.gd")
const Session = preload("res://board/session.gd")
const Rules = preload("res://board/fold_rules.gd")
const Hints = preload("res://board/hint_table.gd")
const Store = preload("res://board/progress_store.gd")
const Solver = preload("res://tests/hint_solver.gd")
var failures := 0
var checks := 0
var levels := Catalog.all()
var table := Hints.new(levels)
var path := "user://sky-test-%d.json" % OS.get_process_id()
var output := ""


func _initialize() -> void:
	run.call_deferred()


func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func capture(label: String) -> void:
	if output.is_empty():
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output + label + ".png")


func follow(index: int) -> Session:
	var s := Session.new(levels[index])
	for j in levels[index].minimum:
		var h := table.suggest(index,s.state,s.history)
		if not h.has("cell") or not s.commit(s.preview(h.paper,h.cell,h.direction)):
			break
	return s


# Search every winning branch without the nominated event. A missing hint
# denotes an unsolvable state; the offline solver enumerates all reachable wins.
func bypass(index: int, banned: String) -> String:
	var l := levels[index]
	var pending := [l.state]
	var paths := {Hints.state_key(l.state):""}
	var pos := 0
	while pos < pending.size():
		var state: Dictionary = pending[pos]
		var source: String = paths[Hints.state_key(state)]
		pos += 1
		if Rules.matches(state,l.goals):
			return source
		for cell: Vector2i in state.stacks:
			for paper: int in state.stacks[cell]:
				for dir: Vector2i in Rules.DIRECTIONS:
					var f := Rules.resolve_fold(state,paper,cell,dir)
					if not f.valid:
						continue
					if banned=="move_gate" and state.entry!=f.landed.entry:
						continue
					if banned=="both" and f.moves.size()>=2:
						var xs := []
						for move in f.moves:
							xs.append(move.from.x)
						if xs.min()<=1 and xs.max()>=4:
							continue
					if banned=="orange_cut" and paper==1 and not f.cuts.is_empty():
						continue
					if banned=="press" and f.has("turn"):
						continue
					if banned=="mid_orange" and paper==1 and state.stacks.has(state.turntable.button):
						continue
					if banned=="mid_portal" and f.transfer_from!=Rules.NONE and state.stacks.has(state.turntable.button):
						continue
					if banned=="shared" and f.has("wave") and f.wave.groups.size()>1:
						continue
					if banned=="wind" and f.has("wave"):
						continue
					if banned=="release" and f.has("turn") and state.stacks.has(state.turntable.button):
						continue
					if banned=="portal" and f.transfer_from != Rules.NONE:
						continue
					if banned=="carry" and f.has("turn") and f.turn.carries:
						continue
					if banned=="yellow" and paper==3:
						continue
					if banned=="orange" and paper==1:
						continue
					var key := Hints.state_key(f.state)
					if paths.has(key) or not table.levels[index].has(key):
						continue
					paths[key] = source+" %d%d%d%s"%[paper,cell.x,cell.y,"UDLR"[Rules.DIRECTIONS.find(dir)]]
					pending.append(f.state)
	return ""


func check_dependencies() -> void:
	for i in range(21,30):
		var rules: Array = {21:["both","portal"],22:["move_gate","portal","orange"],23:["wind","shared","orange"],
			24:["wind","shared"],25:["orange_cut","wind","orange"],26:["press"],27:["release","mid_orange"],
			28:["carry","portal"],29:["move_gate","carry","mid_portal","release","yellow"]}[i]
		for rule in rules:
			var path_found := bypass(i,rule)
			expect(path_found.is_empty(),"%d bypass %s %s"%[i+1,rule,path_found])
	var no_wall: Dictionary = levels[24].state.duplicate(true)
	no_wall.erase("wall_edges")
	expect(not Solver.new(no_wall,levels[24].goals).solve().has(Hints.state_key(no_wall)),"25 needs cliff")


func check_wind_first() -> void:
	var session := Session.new(levels[25])
	# A second shortest route lets orange travel before the storm trims it.
	for action in [[0,4,5,Vector2i.UP],[0,4,4,Vector2i.UP],[0,2,2,Vector2i.RIGHT],
			[1,2,0,Vector2i.LEFT],[1,1,2,Vector2i.UP]]:
		var fold := session.preview(action[0],Vector2i(action[1],action[2]),action[3])
		if session.history.size()==2:
			expect(fold.has("wave") and fold.wave.groups.size()==2,"26 both papers fly before cutting")
		expect(session.commit(fold),"26 wind-first fold")
	expect(session.won() and session.history.size()==levels[25].minimum,"26 wind-first solution")


func check_layout_upgrade() -> void:
	var completed := {}
	for i in 20:
		completed[levels[i].id] = true
	for i in range(20,30):
		var changed := i in [21,22,23,24,25,26,27,29]
		var level: Dictionary = levels[i]
		expect(level.layout_revision == (4 if i in [23,25] else (2 if changed else 1)), level.id+" revision")
		var previous := levels.duplicate()
		previous[i] = level.duplicate()
		previous[i].layout_revision = maxi(1,level.layout_revision-1)
		var session := Session.new(level)
		var h := table.suggest(i,session.state,[])
		expect(session.commit(session.preview(h.paper,h.cell,h.direction)),level.id+" first move")
		var old := Store.new(previous,path)
		expect(old.save_progress(completed,i,Rules.AUTO,session,["star"]) == OK,level.id+" old save")
		var restored := Store.new(levels,path).load_progress()
		expect(restored.completed==completed and restored.read_guides.has("star") and restored.level==i,
			level.id+" keep progress and guides")
		expect(restored.get("layout_reset",false)==changed and
			restored.session.state==(level.state if changed else session.state),level.id+" restore layout")
		completed[level.id] = true


func run() -> void:
	check_layout_upgrade()
	check_wind_first()
	check_dependencies()
	root.size = Vector2i(430,820)
	if "--capture" in OS.get_cmdline_user_args():
		output = ProjectSettings.globalize_path("res://../deliverables/sky/")
		DirAccess.make_dir_recursive_absolute(output)
	var done := {}
	for i in 20:
		done[levels[i].id] = true
	var old := Store.new(levels.slice(0,20),path)
	expect(old.save_progress(done,19,Rules.AUTO,follow(19)) == OK, "20-level save")
	var game = preload("res://scenes/game.tscn").instantiate()
	game.store = Store.new(levels,path)
	root.add_child(game)
	game.pixel_nodes.level_map.skip_intro()
	expect(game.cleared == 20 and game._home_target() == 20 and game._unlocked(20), "unlock after upgrade")
	expect(game.pixel_nodes.level_map.progress.totals == [10,10,10], "map binding")
	for i in range(20,30):
		var l := levels[i]
		var baked := Solver.new(l.state,l.goals).solve()
		expect(JSON.parse_string(JSON.stringify(baked)) == table.levels[i], l.id+" solver and baked hints agree")
		expect(game._unlocked(i) and not game._unlocked(i+1) and l.art.id=="sky",l.id+" unlocked")
		if i == 20:
			await process_frame
			await capture("map")
			game._resume_game()
			expect(game.modal=="result" and game.overlay_actions.get_child_count()==3, "20 now has a next level")
			game._next()
		else:
			game._next()
		expect(game.level_index==i,"next sky level")
		await process_frame
		if i in [20,21,22,23,26,27,28]:
			expect(game.modal=="tutorial",l.id+" tutorial")
			if game.modal=="tutorial":
				var demo = game.tutorials.card.demo
				var player = demo.player
				if i==27:
					expect(player.clips.back().after.turntable.phase==2,"release demo")
				for t in [0.6,2.6,3.36,4.8,player.duration-1.4]:
					player.seek(demo,t)
					await process_frame
					if t == 3.36:
						await capture(l.id+"-tutorial")
				game.tutorials.close()
				game._open_atlas()
				game.atlas.open_related(game.atlas.index.relevant.front())
				expect(game.modal == "atlas" and game.atlas.demo.player.guide.id=={20:"star",21:"distant",22:"carrier",23:"gust",26:"wheel",27:"wheel_range",28:"ride"}[i], "level book replay")
				game.atlas.dismiss()
				game._close_dialog()
				game._refresh()
				expect(game.tutorials.available(l,false).is_empty() and game.tutorials.available(l,true).size()==1,"replay")
		await process_frame
		await capture(l.id)
		if i==24:
			var fail = Session.new(l)
			fail.commit(fail.preview(0,Vector2i(3,4),Vector2i.UP))
			var attempt = fail.preview(0,Vector2i(1,2),Vector2i.RIGHT)
			expect(attempt.valid and attempt.wave.groups.map(func(g):return g.distance)==[3,2],"orange flies one cell farther")
		var events := []
		for j in l.minimum:
			game._request_hint()
			game._request_hint()
			game._request_hint()
			var h: Dictionary = game.hint_result
			if game.hint_stage != 3 or h.remaining != l.minimum-j:
				expect(false,l.id+" hint "+str(j))
				break
			var s = game.session
			var prior: Dictionary = s.state
			var f: Dictionary = s.preview(h.paper,h.cell,h.direction)
			if not f.valid:
				expect(false,l.id+" illegal")
				break
			expect(s.commit(f) and s.undo() and s.state==prior,l.id+" undo")
			f = s.preview(h.paper,h.cell,h.direction)
			f.direction = h.direction
			f.paper = h.paper
			if f.transfer_from != Rules.NONE:
				events.append("portal")
			if f.has("wave"):
				events.append("gust")
				if i==24:
					expect(f.wave.distance < 3 and f.wave.blocked_edge != Vector4i.ZERO,"cliff stop")
			if f.has("turn"):
				events.append("carry" if f.turn.carries else "turn")
			if i==21 and j==l.minimum-1:
				expect(f.moves.size()==2,"both islands fold together")
			if not f.cuts.is_empty():
				events.append("cut")
			var start: Vector2 = game.board.get_global_transform_with_canvas()*game.board._center(h.cell)
			var end: Vector2 = start + Vector2(h.direction)*game.board.tile()*0.42
			var stack: Array = s.state.stacks[h.cell]
			for tap in stack.size():
				if (game.selection if game.selection in stack else stack.back()) == h.paper:
					break
				game._touch(1,start,true,false)
				game._touch(1,start,false,false)
			game._touch(1,start,true,false)
			game._drag(1,end)
			expect(game.candidate.get("valid",false) and game.gesture.paper==h.paper,l.id+" gesture")
			if f.has("wave"):
				await capture(l.id+"-forecast")
			game._touch(1,end,false,false)
			var captured := false
			while game.animating:
				await process_frame
				if captured or output.is_empty():
					continue
				if (game.board.push != null and game.board.push.flow.travel > 0.2) or (game.board.rotor.active and game.board.rotor.t > 0.46) or (f.transfer_from != Rules.NONE and game.board.animation_time > 0.7):
					captured = true
					await capture(l.id+"-step"+str(j))
			# The upgraded save can encounter its first paper overlap mid-level.
			if game.modal=="tutorial" and game.tutorials.queue.front().guide.id=="layers":
				expect(s.state.stacks.values().any(func(stack): return stack.size()>1), "layer lesson on overlap")
				game.tutorials.close()
			var restored: Dictionary = game.store.load_progress()
			expect(not restored.is_empty() and restored.session.state == s.state,l.id+" save")
		print(l.id," ",game.session.history.size()," ",events)
		expect(game.session.won() and game.modal=="result",l.id+" solved")
		if i == 29:
			expect(game.cleared == 30 and game.overlay_title.text == "主线全部通关！","finale")
			await create_timer(0.85).timeout
			await capture("finale")
		var reset := follow(i)
		reset.restart()
		expect(reset.history.is_empty() and reset.state==l.state,"restart")
	game._show_levels()
	expect(game.pixel_nodes.level_map.progress.counts == [10,10,10], "three chapters complete")
	game.game_audio.set_music(false)
	for effect in game.game_audio.effects:
		effect.stop()
	await create_timer(2.5).timeout
	OS.delay_msec(150)
	game.queue_free()
	await process_frame
	for suffix in ["",".tmp",".bak",".atlas.cfg"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(path+suffix)
	print("Sky checks ",checks," failures ",failures)
	quit(int(failures>0))
