extends SceneTree
## Run with --fixed-fps 24 --resolution 430x820 --script res://tests/capture_home.gd -- OUTPUT_DIR
const Game = preload("res://scenes/game.tscn")
const Store = preload("res://board/progress_store.gd")
var out: String

func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	run.call_deferred()

func shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	assert(image.save_png(out.path_join(tag+".png")) == OK)

func run() -> void:
	var game = Game.instantiate()
	var path := "user://home-camera-%d.json" % OS.get_process_id()
	game.store = Store.new(game.levels,path)
	game.preferences.path = path+".cfg"
	root.add_child(game)
	await process_frame
	for i in 3:
		game.completed_ids[game.levels[i].id] = true
	game._open_level(3)
	if game.modal == "tutorial":
		game.tutorials.close()
	game._show_levels()
	var route = game.pixel_nodes.level_map
	route.play_intro()
	for i in 72:
		await shot("intro%03d"%i)
	await shot("forest")
	for index in 29:
		game.completed_ids[game.levels[index].id] = true
	game._show_levels()
	for i in 2:
		var start: float = route.camera.offset
		var end: float = [-762.0,-1240.0][i]
		for j in 68:
			if j < 42:
				route.hud.delay = 0.35
				route.camera.move_to(lerpf(start,end,smoothstep(0,41,j)))
				route._place()
			await shot("scroll%03d"%(i*68+j))
		await shot("ocean" if i == 0 else "sky")
	root.size = Vector2i(430,960)
	await process_frame
	await process_frame
	route.apply_insets(Vector4(0,42,0,20))
	route._locate()
	await create_timer(0.55).timeout
	await shot("tall")
	game._settings()
	await shot("settings")
	game.game_audio.set_music(false)
	await create_timer(0.7).timeout
	OS.delay_msec(350)
	game.queue_free()
	await process_frame
	await create_timer(0.4).timeout
	for suffix in ["",".bak",".tmp",".cfg"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(path+suffix)
	quit()
