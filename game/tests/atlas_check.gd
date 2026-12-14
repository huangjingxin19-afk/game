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
	game._back()
	for level in game.levels:
		game.completed_ids[level.id] = true
	book.index.restore(path,game.completed_ids,"")
	game._show_levels()
	await snap("map")
	game._open_atlas()
	expect(book.index.count(Index.SKINS.keys())==15,"old save discovery")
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
				if skin[0] in ["log","reef_wall","storm","wave","gust","wheel","crab","cliff"]:
					await snap(skin[0])
				for extra in Index.EXTRAS.get(skin[0],[]):
					click(book.examples[extra[1]])
					await process_frame
					expect(book.demo.player.guide.id==extra[1],extra[1])
	book.detail("风浪推动",Index.SKINS["风浪推动"][1],"stop")
	await snap("stop")
	book.detail("折纸",Index.SKINS["折纸"][0],"one_side")
	book.toggle()
	book.demo.player.seek(book.demo,2.6)
	expect(book.demo.preview.valid and book.demo.obstruction.hit.is_empty(),"valid crease preview")
	await snap("one_side")
	book.detail("墙壁",Index.SKINS["墙壁"][0])
	await process_frame
	click(book.variants.cliff)
	await process_frame
	expect(book.skin[0]=="cliff","theme switch")
	click(book.pause_button)
	var elapsed: float = book.demo.player.elapsed
	await process_frame
	expect(book.paused and book.demo.player.elapsed==elapsed,"pause")
	book.skip_step(1)
	expect(book.paused and book.demo.player.current_step()==1,"paused next")
	book.skip_step(-1)
	expect(book.demo.player.current_step()==0,"previous")
	book.restart()
	expect(not book.paused and book.demo.player.elapsed==0,"restart")
	book.navigate(1)
	expect(book.item=="裁剪","next")
	var reloaded := Index.new()
	reloaded.restore(path,{},"")
	expect(not reloaded.fresh() and reloaded.stamp(2),"read persistence")
	for id in book.guides:
		var player := preload("res://tutorial/tutorial_player.gd").new()
		if not player.prepare(book.guides[id]):
			expect(false,id)
			continue
		var theme := 0
		for variants in Index.SKINS.values():
			for skin in variants:
				if skin[0]==id or Index.EXTRAS.get(skin[0],[]).any(func(x):return x[1]==id):
					theme = skin[1]
		book.demo.play(player,Index.ART[theme])
		book.demo.set_process(false)
		var start := 0.0
		for clip in player.clips:
			expect(clip.fold.valid,id+" only successful actions")
			for t in [0.2,2.55-clip.skip,3.25-clip.skip,clip.landing+0.35-clip.skip,clip.length-0.1]:
				player.seek(book.demo,start+t)
				book.demo.queue_redraw()
				await process_frame
			start += clip.length
		if id=="vortex_stay":
			expect(player.clips[0].fold.has("turn") and not player.clips[1].fold.has("turn"),"vortex stays")
		if id=="split":
			book.index.focus_level(game.levels[12],player.clips[0].after)
			expect(book.index.examples.get("螃蟹剪")=="split","split discovery")
		if id=="wheel":
			expect(player.clips[1].after.turntable.phase==2,"press and release")
		if id=="crease":
			expect(player.clips[0].before==player.clips[1].before and player.clips[0].after!=player.clips[1].after,"same paper, different crease")
		player.seek(book.demo,player.duration+0.2)
		expect(book.demo.state==player.clips[0].before,id+" reset")
	var progress := Index.new()
	progress.visited["ocean_003"] = true
	progress.seen = {"crab":true,"split":true}
	expect(not progress.fresh("螃蟹剪"),"old examples viewed")
	progress.visited["ocean_004"] = true
	expect(progress.fresh("螃蟹剪"),"new example appears")
	book.index.focus_level(game.levels[27],game.levels[27].state,"turn_blocked")
	expect(book.index.examples.get("风之纸轮")=="wheel_range","turn recommendation")
	book.index.focus_level(game.levels[24],game.levels[24].state,"wave_blocked")
	expect(book.index.examples.get("风浪推动")=="incoming","wind recommendation")
	game._back()
	game._back()
	game._open_level(24)
	await process_frame
	game._pause()
	await process_frame
	await process_frame
	var before := FileAccess.get_file_as_string(path)
	click(game.overlay_actions.get_child(1))
	await process_frame
	expect(game.modal=="atlas" and book.index.preferred("风浪推动")[0]=="gust","pause context")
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
	expect(game.modal=="pause" and before==FileAccess.get_file_as_string(path),"return unchanged")
	var count: int = book.guides.size()
	game._close_dialog()
	for n in 3:
		game._open_level(n)
		await process_frame
		expect(game.modal=="" and not game.coach.visible,"completed opening level")
		game._pause()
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
		game._pause()
		game._open_atlas()
		var key: String = book.index.relevant[0]
		book.open_related(key)
		expect(book.demo.player.guide.id==guide_id,guide_id+" contextual replay")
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
