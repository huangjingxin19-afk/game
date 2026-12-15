extends SceneTree
const C = preload("res://levels/challenges/challenge_catalog.gd")
var failures := 0
var capture := "capture" in OS.get_cmdline_user_args()

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures+=1

func snap(label: String) -> void:
	if capture:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../.runtime/unlock/"+label+".png"))

func run() -> void:
	var game = preload("res://scenes/game.tscn").instantiate()
	var path := "user://focus-%d.json"%Time.get_ticks_usec()
	game.store = preload("res://board/progress_store.gd").new(game.levels,path)
	game.preferences.path = path+".cfg"
	root.add_child(game)
	await process_frame
	var map = game.pixel_nodes.level_map
	map.skip_intro()
	for id in game.tutorials.guides:
		game.tutorials.read_ids[id]=true
	for number in [10,18,20,27,30]:
		for i in range(number-1):
			game.completed_ids[game.levels[i].id]=true
		game._open_level(number-1)
		var s = game.session
		for i in game.levels[number-1].minimum:
			var h=game.hint_table.suggest(number-1,s.state,s.history)
			s.commit(s.preview(h.paper,h.cell,h.direction))
		check(s.won(),"win")
		game.completed_ids[game.levels[number-1].id]=true
		game.map_unlock=true
		game._persist()
		game._show_result(true)
		for i in 5:await process_frame
		await snap("result%d"%number)
		var buttons = game.overlay_actions
		check(buttons.get_child(0).text=="查看新支线","priority")
		if number<30:
			check(buttons.get_child(1).text=="下一关","preserve next")
		buttons.get_child(0).pressed.emit()
		check(map.branch_focus.visible and game.levels_page.visible,"return")
		if capture:
			for n in (82 if number==30 else 104):
				await snap("%d-%03d"%[number,n])
		else:
			map.branch_focus.advance(map,1.2)
			await process_frame
		if capture:
			check(map.branch_focus.labels_at.size()==C.ANCHORS.count(number),"labels")
		check(map.branch_focus.entries.size()==C.ANCHORS.count(number),"focus count")
		for i in map.branch_focus.entries:
			var center: Vector2 = map.points[number-1]+map.BranchArt.OFFSET[i]+map.branch_focus.scroll
			check(absf(center.y-map.stage.size.y/2)<6,"center %d"%number)
		if number==30 and capture and map.branch_focus.visible:
			var hit = map.branch_focus.labels_at[5].get_center()
			map._pointer(1,hit,true,false)
			map._pointer(1,hit,false,false)
			check(game.challenges.current.get("slot")==1,"tap label")
			game._show_levels()
		map._pointer(1,Vector2(105,135),true,false)
		map._pointer(1,Vector2(105,160),false,false)
		check(not map.branch_focus.visible,"dismiss on drag")
	game._open_level(17)
	for i in game.levels[17].minimum:
		var h=game.hint_table.suggest(17,game.session.state,game.session.history)
		game.session.commit(game.session.preview(h.paper,h.cell,h.direction))
	game.map_unlock=true
	game._show_result(true)
	game.overlay_actions.get_child(1).pressed.emit()
	check(game.level_index==18 and game.game_page.visible and not map.branch_focus.visible,"next skips focus")
	game._open_level(17)
	game._show_result(false)
	check(game.overlay_actions.get_child(0).text=="下一关","no replay prompt")
	game._show_levels()
	map.motion_enabled=false
	game.challenges.focus_unlock(game,10)
	check(map.branch_focus.elapsed>=0.9,"motion disabled")
	map.branch_focus.advance(map,4)
	check(not map.branch_focus.visible,"timeout")
	game.store.clear_progress()
	game.game_audio.set_music(false)
	await create_timer(1.2).timeout
	game.queue_free()
	await process_frame
	print("Branch focus failures: ",failures)
	quit(int(failures>0))
