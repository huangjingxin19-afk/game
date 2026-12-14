extends SceneTree
## Synthetic campaign. No test levels are registered in the shipping catalog.
const Game = preload("res://scenes/game.tscn")
const Chapter = preload("res://levels/chapter_data.gd")
const Level = preload("res://levels/level_data.gd")
const Catalog = preload("res://levels/catalog.gd")
const Rules = preload("res://board/fold_rules.gd")
const Store = preload("res://board/progress_store.gd")
const Hints = preload("res://board/hint_table.gd")
const Session = preload("res://board/session.gd")
const SIZES := [Vector2i(5,5), Vector2i(7,6), Vector2i(8,8), Vector2i(9,8), Vector2i(10,10)]
var failures := 0
var checks := 0
var capture := ""
var path := "user://campaign-check-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			capture = arg.trim_prefix("--capture=")
			DirAccess.make_dir_recursive_absolute(capture)
	run.call_deferred()


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)


func fixture() -> Array[Dictionary]:
	var chapters := []
	for section in 3:
		var chapter := Chapter.new()
		chapter.id = "test_%d" % section
		chapter.title = ["陆地", "海洋", "天空"][section]
		chapter.art = [preload("res://themes/forest.tres"), preload("res://themes/ocean.tres"),
			preload("res://themes/sky.tres")][section]
		for i in 10:
			var level := Level.new()
			level.id = "sample_%02d" % (section * 10 + i + 1)
			level.title = "棋盘测试 %02d" % (i+1)
			level.difficulty = "简单"
			level.hint = "将青纸向右折一格。"
			level.minimum = 1
			level.board_size = SIZES[i % SIZES.size()]
			if i in [1, 6]:
				level.board_size = Vector2i(5, 9)
			if i in [3, 8]:
				level.board_size = Vector2i(10, 5)
			var y := level.board_size.y - 2
			level.cyan.assign([Vector2i(1,y), Vector2i(2,y)])
			level.cyan_goal.assign([Vector2i(2,y)])
			if i >= 5:
				level.holes.assign([Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, level.board_size / 2])
			level.bake_hints = false
			chapter.levels.append(level)
		chapters.append(chapter)
	return Catalog.from_chapters(chapters)


func check_rules() -> void:
	for size in SIZES:
		var start: Vector2i = size - Vector2i(2, 1)
		var state := Rules.new_state(size, [start, start+Vector2i.RIGHT], [])
		expect(Rules.resolve_fold(state, 0, start, Vector2i.RIGHT).valid, "last row " + str(size))
		expect(not Rules.resolve_fold(state, 0, start + Vector2i.RIGHT, Vector2i.RIGHT).valid, "outer limit")
	var keys := {}
	for i in 100:
		var state := Rules.new_state(Vector2i(10,10),[Vector2i(i%10,floori(i/10.0))],[])
		keys[Hints.state_key(state)] = true
	expect(keys.size() == 100, "100 different cell positions")
	for d: Vector2i in Rules.DIRECTIONS:
		var start := Vector2i(3,3)
		var state := Rules.new_state(Vector2i(7,7),[start-2*d,start,start+d],[])
		var before := state.duplicate(true)
		state.holes = {start + 2*d: true}
		var attempted := Rules.resolve_fold(state,0,start,d)
		expect(not attempted.valid and attempted.reason == "hole" and attempted.blocked_cell == start+2*d, "cannot jump over a hole")
		expect(state.stacks == before.stacks, "blocked fold leaves paper alone")
		state.holes = {start + 3*d: true}
		expect(not Rules.resolve_fold(state,0,start,d).valid, "cannot land in hole")
		state.holes.clear()
		state.walls = {start + 2*d: true}
		expect(Rules.resolve_fold(state,0,start,d).reason == "wall", "wall hook")
		expect(Rules.resolve_fold(before,0,start,d).valid, "same fold on intact grid")
	var sample := Level.new()
	sample.holes.assign([Vector2i.ZERO, Vector2i(3,3)])
	sample.cyan.assign([Vector2i.ZERO])
	expect(sample.to_level().is_empty(), "invalid start")
	sample.cyan.clear()
	sample.entry = Vector2i.ONE
	sample.exit = Vector2i(3,3)
	expect(sample.to_level().is_empty(), "invalid exit")
	sample.entry = Rules.NONE
	sample.exit = Rules.NONE
	sample.scissors_start = Vector2i(0,3)
	sample.cyan.assign([Vector2i(4,2),Vector2i(4,3)])
	var level := sample.to_level()
	expect(level.bake_hints, "scissors support dynamic hints")
	expect(Rules.Links.entry(level.state).is_empty(), "scissors blocked before reaching paper")
	expect(Rules.Shape.get_boundary_edges(level.state).size() == 30, "inner and outer edges")
	expect(Rules.Shape.get_neighbors(level.state, Vector2i(3,2)).size() == 3, "missing neighbor")
	var partial: Dictionary = level.state.duplicate(true)
	partial.holes.erase(Vector2i(3,3))
	expect(not Rules.Links.entry(partial).is_empty(), "open sensor path")


func check_saves() -> void:
	var levels := Catalog.all()
	var store := Store.new(levels, path)
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify({"version":4,"level":0,"cleared":2,"paper":-1,"moves":[[0,2,2,1,0]]}))
	file.close()
	var loaded := store.load_progress()
	expect(loaded.completed.is_empty() and loaded.level==0 and loaded.layout_reset and loaded.session.history.is_empty(), "retired chapter cannot unlock forest")
	expect(loaded.session.commit(loaded.session.preview(0,Vector2i(1,1),Vector2i.RIGHT)), "play new layout")
	var completed := {levels[0].id:true, levels[1].id:true}
	expect(store.save_progress(completed,loaded.level,loaded.paper,loaded.session) == OK, "write progress")
	var reordered := levels.duplicate()
	reordered.reverse()
	loaded = Store.new(reordered,path).load_progress()
	expect(reordered[loaded.level].id == "forest_001" and loaded.session.history.size() == 1, "reorder by id")
	expect(loaded.completed.has("forest_002") and not loaded.completed.has("forest_005"), "completion follows id")
	var changed := levels.duplicate(true)
	changed[0].layout_revision += 1
	loaded = Store.new(changed,path).load_progress()
	expect(loaded.layout_reset and loaded.session.history.is_empty() and loaded.completed.size() == 2, "revision restart")
	expect(not Hints.new(changed).available(0), "stale hints ignored")
	var pending := Session.new(levels[0])
	pending.commit(pending.preview(0,Vector2i(2,1),Vector2i.LEFT))
	store.save_progress({},0,-1,pending)
	var extended := levels.duplicate()
	extended.push_front(fixture()[0])
	loaded = Store.new(extended,path).load_progress()
	expect(loaded.level == 0 and loaded.layout_reset and loaded.session.history.is_empty(), "inserted prerequisite")
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(path+suffix)


func snap(name: String) -> void:
	await process_frame
	await process_frame
	if not capture.is_empty():
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		expect(image.get_size() == Vector2i(430,820), "native screen resolution")
		expect(image.save_png(capture.path_join(name+".png")) == OK, "capture " + name)


func run() -> void:
	if DisplayServer.get_name()=="headless":
		root.size = Vector2i(430,820)
	check_rules()
	check_saves()
	for level in Catalog.all():
		expect(not level.state.stacks.is_empty() and level.minimum > 0, "registered level " + level.id)
		if level.bake_hints:
			var table := Hints.new([level])
			expect(table.available(0), "registered hints " + level.id)
			var session := Session.new(level)
			for step in level.minimum:
				var hint := table.suggest(0,session.state,session.history)
				if not hint.has("paper"):
					expect(false, "missing hint " + level.id)
					break
				expect(hint.remaining == level.minimum-step, "minimum " + level.id)
				expect(session.commit(session.preview(hint.paper,hint.cell,hint.direction)), "legal hint " + level.id)
			expect(session.won(), "hint route " + level.id)
	var game = Game.instantiate()
	game.levels = fixture()
	game.store = Store.new(game.levels,path)
	root.add_child(game)
	await snap("home")
	expect(game.levels.size() == 30 and game.pixel_nodes.level_map.markers.size() == 30, "30 campaign nodes")
	expect(game.levels_page.size.x <= root.size.x, "home fits")
	game._show_levels()
	await snap("list")
	expect(game.levels_page.size.x <= root.size.x and game.pixel_nodes.level_map.markers[29].disabled, "map fits and last locked")
	game._select_level(0)
	for i in 30:
		var level: Dictionary = game.levels[i]
		expect(game.level_index == i and game._unlocked(i) and not game._unlocked(i+1), "unlock %d" % i)
		expect(game.board.cell_colors[0] == level.art.light_cell and not game.hint_button.disabled, "chapter art and written hint fallback")
		var nodes := Catalog.map_nodes(game.levels, game.completed_ids, level.id)
		expect(nodes[i].current and nodes[i].chapter_number == i%10+1 and nodes[i].unlocked, "node %d" % i)
		await snap("level_%02d" % (i+1))
		var rect: Rect2 = game.board.board_rect()
		expect(Rect2(Vector2.ZERO,game.board.size).encloses(rect), "board fits")
		var screen_rect := Rect2(game.board.global_position + rect.position, rect.size)
		expect(screen_rect.position.y > game.pause_button.get_global_rect().end.y + 16
			and screen_rect.end.y + 56 < game.hint_button.global_position.y, "platform clears HUD")
		var point := Vector2i(1, level.state.size.y-2)
		var center: Vector2 = game.board.get_global_transform_with_canvas() * game.board._center(point)
		expect(Vector2i(game._board_point(center).floor()) == point, "screen and grid agree")
		var fold: Dictionary = game.session.preview(0,point,Vector2i.RIGHT)
		fold.paper = 0
		fold.direction = Vector2i.RIGHT
		await game._play_fold(fold)
		expect(game.session.won() and game.cleared == i+1, "win %d" % i)
		if i in [9,19,29]:
			var loaded: Dictionary = game.store.load_progress()
			expect(loaded.completed.size() == i+1 and loaded.level == i, "chapter progress")
		if i < 29:
			game._next()
	await snap("result")
	expect(game.modal == "result" and game.overlay_title.text.contains("全部"), "campaign clear")
	game._show_levels()
	await snap("complete")
	expect(game.pixel_nodes.level_map.progress.counts == [10, 10, 10], "progress bar")
	expect(not game.pixel_nodes.level_map.markers[29].disabled, "all unlocked")
	game.queue_free()
	await process_frame
	await create_timer(0.25).timeout
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(path+suffix)
	print("Campaign checks: ", checks, " failures: ", failures)
	quit(int(failures > 0))
