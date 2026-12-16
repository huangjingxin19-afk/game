extends SceneTree
## Exercise every hint stage without writing ordinary player progress.
const Clues = preload("res://scenes/fold_clues.gd")
const Store = preload("res://board/progress_store.gd")
var failures := 0


func _initialize() -> void:
	run.call_deferred()
	create_timer(60).timeout.connect(func(): quit(1))


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func run() -> void:
	var game = preload("res://scenes/game.tscn").instantiate()
	var path := "user://clues-%d.json" % Time.get_ticks_usec()
	game.store = Store.new(game.levels, path)
	game.preferences.path = path + ".cfg"
	root.add_child(game)
	await process_frame
	game.pixel_nodes.level_map.skip_intro()
	for level in game.levels:
		game.completed_ids[level.id] = true
	for id in game.tutorials.guides:
		game.tutorials.read_ids[id] = true
	var shortage := {"state":{"stacks":{}}, "goals":[[Vector2i.ZERO]]}
	check(Clues.dead_end(shortage).contains("青纸"), "missing paper")
	shortage.state.stacks[Vector2i.ONE] = [0]
	check(not Clues.dead_end(shortage).contains("青纸"), "no speculative cause")
	var total := 0
	for i in 36:
		if i < 30:
			game._open_level(i)
		else:
			game.challenges.show(i-30, game)
		var level: Dictionary = game.levels[game.level_index]
		var s = game.session
		check(Clues.OPENING.has(level.id), level.id)
		var depth := 1 if i == 0 else (2 if i < 3 else 3)
		for j in level.minimum:
			var before: Dictionary = s.state.duplicate(true)
			for stage in range(1, depth+1):
				game._request_hint()
				check(game.hint_stage == stage and not game._hint().is_empty(), level.id + " stage")
				if stage < depth:
					check(game.board.help_cell == game.Rules.NONE and game.board.help_direction == Vector2i.ZERO, level.id + " spoiler")
					check((game.board.cues.observation_time > 0) == (stage == depth-1), level.id + " pulse")
					if j == 0 and stage == 1:
						check(game._hint() == Clues.OPENING[level.id], level.id + " opening")
				if i == 24 and j == 0 and "capture" in OS.get_cmdline_user_args():
					await create_timer(0.48).timeout
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[-1].path_join("clue%d.png"%stage))
			var h: Dictionary = game.hint_result
			if s.state.stacks[h.cell].back() != h.paper:
				if j == 0:
					print("Initial lower layer: ", level.id)
				check(game.board.help_direction == Vector2i.ZERO and game._hint().contains("切换"), level.id + " hidden")
				game.selection = h.paper
				game._refresh()
			check(game.board.help_cell == h.cell and game.board.help_direction == h.direction, level.id + " reveal")
			game.selection = game.Rules.AUTO
			game._request_hint()
			check(game.hint_button.text == "再看" and game.hint_stage == depth, level.id + " replay")
			check(before == s.state and s.history.size() == j, level.id + " mutated")
			check(s.commit(s.preview(h.paper,h.cell,h.direction)),level.id + " invalid")
			game._clear_hint()
			game._refresh()
			total += 1
		check(s.won(), level.id + " failed route")
		if i >= 30:
			game._show_levels()
	print("Graded hints: 36 levels, %d folds, %d failures" % [total,failures])
	game.game_audio.set_music(false)
	await create_timer(2.4).timeout
	game.queue_free()
	await process_frame
	for suffix in ["",".tmp",".bak",".atlas.cfg",".cfg",".challenges.json",".challenges.json.bak"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(path+suffix)
	quit(1 if failures else 0)
