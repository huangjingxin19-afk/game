extends SceneTree
## Run with --fixed-fps 24 --resolution 430x820 --script res://tests/capture_blower.gd -- OUTPUT
## Uses an isolated session on the real board. No player save or catalog entries are edited.
const Game = preload("res://scenes/game.tscn")
const Store = preload("res://board/progress_store.gd")
const Rules = preload("res://board/fold_rules.gd")
const Lab = preload("res://tests/blower_lab.tscn")
var out: String
var path := "user://push-capture-%d.json" % Time.get_ticks_usec()


func _initialize() -> void:
	if OS.get_cmdline_user_args().is_empty():
		push_error("Supply an output directory after --")
		quit(1)
		return
	out = OS.get_cmdline_user_args()[0]
	if out.is_relative_path():
		out = ProjectSettings.globalize_path("res://").path_join(out)
	DirAccess.make_dir_recursive_absolute(out)
	run.call_deferred()


func snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	if result != OK:
		push_error("Could not capture " + name)
		quit(1)


func run() -> void:
	var game = Game.instantiate()
	game.store = Store.new(game.levels, path)
	root.add_child(game)
	game.tutorials.read_ids["fold_goal"] = true
	var board = game.board
	for i in [1, 2]:
		game.completed_ids[game.levels[i-1].id] = true
		game.levels[i].art = preload("res://themes/ocean.tres") if i==1 else preload("res://themes/sky.tres")
		game.levels[i].tutorial_ids = []
		game._open_level(i)
		board.state = Rules.new_state(Vector2i(7,6), [Vector2i(2,1),Vector2i(3,1),Vector2i(4,1)], [])
		board.goals = [[], []]
		await process_frame
		var name := "ocean" if i == 1 else "sky"
		DirAccess.make_dir_recursive_absolute(out.path_join(name))
		if not board.prepare_push(Vector2i(3,1), Vector2i.DOWN, 2):
			push_error("Could not prepare " + name)
			quit(1)
			return
		for frame in 142:
			if frame in [19,55]:
				board.push.armed = true
			elif frame == 38:
				board.push.armed = false
			elif frame == 79:
				board.push.start()
			await snap(name + "/%03d" % frame)
		if board.push.flow.travel != 2 or board.push.flow.lift != 0:
			push_error("Push did not settle")
			quit(1)
			return
		board.clear_push()
	game.queue_free()
	await process_frame
	var lab = Lab.instantiate()
	root.add_child(lab)
	for theme in 2:
		lab.theme_choice.select(theme)
		for direction in 4:
			lab.choices[0].select(direction)
			lab._reset()
			lab._toggle_cue()
			for frame in 9:
				await process_frame
			await snap("lab%d-%d" % [theme, direction])
			lab._action("吹风")
			lab.paused = true
			lab.board.sample_time(lab.board.contact() + 0.29)
			lab._show_phase()
			await snap("active%d-%d" % [theme,direction])
	lab.queue_free()
	await process_frame
	var stop := Time.get_ticks_msec()+450
	while Time.get_ticks_msec()<stop:
		await process_frame
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(path+suffix)
	quit()
