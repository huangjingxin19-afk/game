extends SceneTree

const Index = preload("res://atlas/index.gd")
const Store = preload("res://board/progress_store.gd")
var path := "user://atlas-check-%d.json" % Time.get_ticks_usec()
var game
var book
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func expect(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func snap(id: String) -> void:
	if "--capture" in OS.get_cmdline_user_args():
		var folder := ProjectSettings.globalize_path("res://../deliverables/atlas")
		DirAccess.make_dir_recursive_absolute(folder)
		for i in 10:
			await process_frame
		await RenderingServer.frame_post_draw
		expect(root.get_texture().get_image().save_png(folder.path_join(id+".png"))==OK,id)


func click(button: Button) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = button.get_global_rect().get_center()
		event.pressed = down
		root.push_input(event,true)


func run() -> void:
	game = preload("res://scenes/game.tscn").instantiate()
	game.store = Store.new(game.levels,path)
	game.preferences.path = path+".cfg"
	root.add_child(game)
	await process_frame
	book = game.atlas
	game.pixel_nodes.level_map.skip_intro()
	await process_frame
	click(game.pixel_nodes.level_map.hud.atlas)
	await process_frame
	expect(game.modal=="atlas" and book.visible,"map button")
	await snap("new")
	expect(book.tab == 0 and not book.index.fresh(), "no discovery badge on first launch")
	expect(book.index.count(Index.MECHANISMS) == 0, "no mechanisms collected")
	var read_before: Dictionary = game.tutorials.read_ids.duplicate()
	for key in Index.ITEMS[0]:
		expect(not book.entries[key].disabled, key + " open before level 1")
		click(book.entries[key])
		await process_frame
		expect(book.item == key and book.demo.player.guide.id == Index.SKINS[key][0][0], key + " plays")
		book.back()
		await process_frame
	expect(game.tutorials.read_ids == read_before, "reading basics preserves first visit tutorials")
	for section in [1,2]:
		book.directory(section)
		for key in Index.ITEMS[section]:
			expect(book.entries[key].disabled, key + " locked before first encounter")
	expect(not book.index.stamp(0) and book.index.visited.is_empty(), "no free stamp or fake visits")
	book.index.visit("forest_004")
	expect(book.index.fresh("墙壁") and book.index.count(Index.MECHANISMS) == 1, "discover first wall")
	expect(not book.index.unlocked(Index.SKINS["墙壁"][1]), "reef still locked")
	game._back()
	var cues := []
	game.game_audio.cue_played.connect(func(cue): cues.append(cue))
	for i in 8:
		book.index.visit(game.levels[i].id)
	book.index.restore(path, {}, "")
	game._open_atlas()
	await create_timer(0.5, true, false, true).timeout
	expect(cues == [&"atlas_stamp", &"atlas_complete"], "collection chime follows the stamp")
	book.dismiss()
	book.index.restore(path, {}, "")
	cues.clear()
	game._open_atlas()
	expect(cues == [&"ui_guide_open"], "no duplicate stamp after restore")
	cues.clear()
	expect(book.tab == 1, "unread mechanisms take priority over public basics")
	book.directory(0)
	book.directory(0)
	expect(cues == [&"atlas_tab"], "one tab sound without page turn")
	cues.clear()
	book.detail("墙壁",Index.SKINS["墙壁"][0])
	book.back()
	book.detail("墙壁",Index.SKINS["墙壁"][0])
	expect(cues == [&"atlas_new", &"ui_guide_page", &"ui_guide_page"], "only first view plays discovery")
	book.dismiss()
	for level in game.levels:
		game.completed_ids[level.id] = true
	book.index.restore(path,game.completed_ids,"")
	game._show_levels()
	await snap("map")
	game._open_atlas()
	expect(book.index.count(Index.MECHANISMS)==9 and book.index.count(Index.ITEMS[0])==6,"old save discovery")
	for i in 3:
		book.directory(i,false)
		await snap("tab%d"%i)
		for key in Index.ITEMS[i]:
			for skin in Index.SKINS[key]:
				if not book.index.unlocked(skin):
					expect(skin[0]=="shell","unexpected lock")
					continue
				book.detail(key,skin)
				await process_frame
				expect(book.item==key and book.skin==skin,key)
				if key=="裁剪": expect(not book.variants.has("shell"),"unreleased")
				expect(book.demo.player.clips.size()<=2,key+" short loop")
				expect(book.demo.size.y>=240,key+" expanded board")
				expect(book.variants.is_empty()==(Index.SKINS[key].size()==1),key+" theme selector")
				expect(book.demo.player.guide.id==Index.CORE.get(skin[0],skin[0]),key+" main example")
				if skin[0]=="vine":
					expect(book.demo.player.clips.back().fold.clear,"press then pass")
					expect(book.guides.vine.steps.size()==3,"full card preserved")
					expect(book.guides.vine.steps.back().result_note!=book.demo.player.guide.steps.back().result_note,"independent caption")
				await snap("core-"+skin[0])
	book.detail("墙壁",Index.SKINS["墙壁"][0])
	await process_frame
	click(book.variants.cliff)
	await process_frame
	expect(book.skin[0]=="cliff","theme switch")
	click(book.pause_button)
	var elapsed: float = book.demo.player.elapsed
	await process_frame
	expect(book.paused and book.demo.player.elapsed==elapsed,"pause")
	expect(book.demo.playback_rate==1.0,"default speed")
	for i in [2,3,0,1,2,3]:
		var rate: float = [0.5,1.0,1.5,2.0][i]
		cues.clear()
		click(book.speed_button)
		await process_frame
		expect(cues == [&"guide_speed"], "one sound per rate change")
		expect(book.paused and book.demo.player.elapsed==elapsed,"speed preserves pause and position")
		expect(book.demo.playback_rate==rate and game.tutorials.card.demo.playback_rate==1.0,"atlas speed stays local")
		expect(book.speed_button.text.ends_with(str(rate).trim_suffix(".0")+"×"),"selection")
		var sample = book.demo.player
		sample.seek(book.demo,0.2)
		book.demo._process(0.1)
		expect(is_equal_approx(sample.elapsed,0.2+0.1*rate),"scaled timeline")
		sample.seek(book.demo,elapsed)
	var options := preload("res://level_map/home/home_settings.gd").new()
	options.path = game.preferences.path
	options.restore()
	expect(options.demo_speed==2.0,"speed saved")
	await snap("speed-paused")
	book.restart()
	expect(not book.paused and book.demo.player.elapsed==0,"restart")
	book.navigate(1)
	expect(book.item=="裁剪" and book.demo.playback_rate==2.0,"next keeps speed")
	var reloaded := Index.new()
	reloaded.restore(path,{},"")
	expect(not reloaded.fresh() and reloaded.stamp(2),"read persistence")
	book.detail("潮汐漩涡",Index.SKINS["潮汐漩涡"][0])
	cues.clear()
	book.demo.player.seek(book.demo,3.63)
	expect(cues.is_empty(),"silent seek")
	book.demo._process(0.03)
	expect(cues==[&"vortex_spin"] and not game.game_audio.demo_slots.is_empty(),"one audible vortex")
	book.toggle()
	game.game_audio.suspend_playback(true)
	game.game_audio.suspend_playback(false)
	for slot in game.game_audio.demo_slots:
		expect(slot.stream_paused,"demo remains paused on resume")
	book.restart()
	expect(game.game_audio.demo_slots.is_empty(),"restart silences previous demo")
	var expected_sounds := {"clip":&"cut_forest","storm":&"cut_sky","split":&"scissors_snip",
		"wave_vortex":&"vortex_spin","vortex":&"vortex_spin","wheel_range":&"cloud_release","star":&"portal_exit",
		"reef":&"tide_impact","gust":&"gust_push","vine":&"log_sink","layers":&"paper_layer"}
	for id in book.guides:
		var player := preload("res://tutorial/tutorial_player.gd").new()
		if not player.prepare(book.guides[id]):
			expect(false,id)
			continue
		var theme := 0
		if id in ["crab","split","cutwall","wave","wave2","wave3","reef","reef_wall","vortex","vortex_stay","vortex_stop","wave_vortex","shell"]:
			theme = 1
		elif id in ["gust","stop","incoming","star","distant","carrier","wheel","wheel_range","ride","storm","cliff"]:
			theme = 2
		book.demo.play(player,Index.ART[theme])
		book.demo.set_process(false)
		if id in expected_sounds:
			var reference := []
			for rate in [0.5,1.0,1.5,2.0]:
				player.seek(book.demo,0.0)
				book.demo.set_rate(rate)
				cues.clear()
				for frame in ceili(player.duration*12/rate):
					book.demo._process(1.0/12)
				if reference.is_empty():
					reference = cues.duplicate()
				expect(cues==reference and expected_sounds[id] in cues and &"level_clear" not in cues,id+" demo audio")
				game.game_audio.stop_demo()
		var start := 0.0
		for clip in player.clips:
			expect(clip.fold.valid,id+" only successful actions")
			for t in [0.2,2.55-clip.skip,3.25-clip.skip,clip.landing+0.35-clip.skip,clip.length-0.1]:
				player.seek(book.demo,start+t)
				book.demo.queue_redraw()
				await process_frame
			start += clip.length
		if id=="wave_vortex":
			expect(player.clips[0].fold.wave_turn.shift==Vector2i(0,2) and preload("res://board/fold_rules.gd").matches(player.clips[0].after,player.goals),"wave launch lands on goals")
			expect(cues.count(&"tide_push")==1 and cues.count(&"vortex_spin")==1 and cues.find(&"tide_push")<cues.find(&"vortex_spin"),"wave then vortex audio")
		if id=="vortex":
			expect(player.clips.size()==1 and player.clips[0].fold.turn.shift==Vector2i(0,2)
				and preload("res://board/fold_rules.gd").matches(player.clips[0].after,player.goals),"one fold teaches right entry and downward launch")
		if id=="vortex_stay":
			expect(player.clips.size()==2,"two current directions")
			for i in 2:
				var clip: Dictionary = player.clips[i]
				var sign_dir := 1 if i==0 else -1
				expect(clip.before.stacks==player.clips[0].before.stacks and clip.step.start==Vector2i(1,2)
					and clip.step.direction==Vector2i.RIGHT and clip.before.turntable.sign==sign_dir
					and clip.fold.turn.shift==Vector2i(0,2*sign_dir),"same entry, opposite launch")
		if id=="wheel_range":
			expect(player.clips.size()==3 and not player.clips[0].fold.has("turn"),"tuck before turning")
			for i in [1,2]:
				var clip: Dictionary = player.clips[i]
				var cargo: Dictionary = clip.fold.turn.cargo
				expect(clip.after.turntable.phase==i and cargo.values().has([0]) and cargo.values().has([1])
					and not cargo.values().has([2]),"press and release rotate both riders only")
				for cell in clip.fold.landed.stacks:
					if 2 in clip.fold.landed.stacks[cell]:
						expect(clip.after.stacks.get(cell)==[2],"helper stays on its landing cell")
		if id=="cutwall":
			expect(player.clips.size()==2 and player.clips[0].fold.cut_count==2
				and player.clips[1].fold.moves.size()==1 and player.clips[1].after.stacks.has(Vector2i(3,3))
				and not player.clips[1].after.stacks.has(Vector2i(3,2)), "only upper flap folds")
		if id=="split":
			book.index.focus_level(game.levels[12],player.clips[0].after)
			expect(book.index.relevant.front()=="螃蟹剪","split discovery")
		if id=="wheel":
			expect(player.clips.size()==1 and player.clips[0].after.turntable.phase==1,"first press")
		if id=="crease":
			expect(player.clips[0].before==player.clips[1].before and player.clips[0].after!=player.clips[1].after,"same paper, different crease")
		player.seek(book.demo,player.duration+0.2)
		expect(book.demo.state==player.clips[0].before,id+" reset")
	var progress := Index.new()
	progress.visited["ocean_003"] = true
	progress.seen = {"crab":true,"split":true}
	expect(not progress.fresh("螃蟹剪"),"old examples viewed")
	progress.visited["ocean_004"] = true
	expect(not progress.fresh("螃蟹剪"),"hidden examples leave no unread badge")
	book.index.focus_level(game.levels[27],game.levels[27].state,"turn_blocked")
	expect(book.index.relevant.front()=="风之纸轮","turn recommendation")
	book.index.focus_level(game.levels[24],game.levels[24].state,"wave_blocked")
	expect(book.index.relevant.front()=="风浪推动","wind recommendation")
	game._back()
	game._back()
	game._open_level(24)
	await process_frame
	var shortcut: Button = game.pixel_nodes.book_button
	var saved := FileAccess.get_file_as_string(path)
	var session = game.session
	click(shortcut)
	await process_frame
	expect(game.modal == "atlas" and book.index.preferred("风浪推动")[0] == "gust", "level shortcut")
	game._back()
	await process_frame
	expect(game.modal == "" and game.session == session and not game.overlay.visible, "direct return")
	expect(saved == FileAccess.get_file_as_string(path) and not shortcut.disabled, "unchanged progress")
	game._pause()
	await process_frame
	await process_frame
	var before := FileAccess.get_file_as_string(path)
	expect(shortcut.disabled,"pause blocks book shortcut")
	game._back()
	await process_frame
	click(shortcut)
	await process_frame
	expect(game.modal=="atlas" and book.index.preferred("风浪推动")[0]=="gust","level context after pause")
	await snap("related")
	expect("墙壁" in book.index.relevant,"related wall")
	for level in game.levels:
		book.index.focus_level(level)
		expect(book.index.relevant.size()<=6,level.id+" context capacity")
	book.index.focus_level(game.levels[24])
	click(book.entries["风浪推动"])
	await process_frame
	expect(book.item=="风浪推动","related entry")
	game._back()
	game._back()
	expect(game.modal=="" and before==FileAccess.get_file_as_string(path),"return unchanged")
	game._open_level(19)
	await process_frame
	expect(game.modal=="" and game.tutorials.available(game.levels[19],true)[0].guide.id=="wave_vortex","20 optional replay, no forced move")
	game._open_atlas()
	book.open_related("潮汐漩涡")
	expect(book.demo.player.guide.id=="wave_vortex" and book.lesson_tabs.size()==3,"wave delivery in vortex book")
	book.dismiss()
	game._close_dialog()
	var count: int = book.guides.size()
	game._close_dialog()
	for n in 3:
		game._open_level(n)
		await process_frame
		expect(game.modal=="" and not game.coach.visible,"completed opening level")
		game._open_atlas()
		book.open_related(book.index.relevant.front())
		expect(book.demo.player.guide.id==["fold_goal","crease","colors"][n],"opening replay")
		book.dismiss()
		game._close_dialog()
	for n in [3,4,5,6,7,10,12,13,15,16,20,21,22,23,26,27,28]:
		game._open_level(n)
		await process_frame
		var guide_id: String = game.levels[n].tutorial_ids[0]
		expect(game.modal=="tutorial" and game.tutorials.card.demo.player.guide.id==guide_id,guide_id+" first visit")
		expect(game.tutorials.card.demo.playback_rate==1.0 and book.demo.playback_rate==2.0,"normal popup speed with accelerated atlas")
		expect(game.tutorials.card.status.get_parent().get_index()+1==game.tutorials.card.continue_button.get_index(),"continue follows caption")
		await snap("popup-"+guide_id)
		if guide_id=="split" and "--capture" in OS.get_cmdline_user_args():
			var demo = game.tutorials.card.demo
			demo.set_process(false)
			for second in [2.6,4.55,9.45]:
				demo.player.seek(demo,second)
				await snap("cut-"+str(second))
			if "--frames" in OS.get_cmdline_user_args():
				var folder := ProjectSettings.globalize_path("res://../.runtime/book-frames")
				DirAccess.make_dir_recursive_absolute(folder)
				for i in ceili(demo.player.duration*15):
					demo.player.seek(demo,i/15.0)
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_png(folder.path_join("%03d.png"%i))
		game.tutorials.close()
		game._open_atlas()
		var key: String = book.index.relevant[0]
		book.open_related(key)
		expect(book.demo.player.guide.id==guide_id,guide_id+" contextual replay")
		if n>=20:
			expect(book.demo.player.guide.id=={20:"star",21:"distant",22:"carrier",23:"gust",26:"wheel",27:"wheel_range",28:"ride"}[n],"sky core "+guide_id)
		book.dismiss()
		game._close_dialog()
	game.game_audio.set_music(false)
	await create_timer(1.0).timeout
	OS.delay_msec(350)
	game.queue_free()
	await process_frame
	for suffix in ["",".bak",".tmp",".atlas.cfg",".cfg"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(path+suffix)
	print("Atlas guides: ",count," failures: ",failures)
	quit(int(failures>0))
