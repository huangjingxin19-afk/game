extends SceneTree
## Run with --fixed-fps 30 --resolution 430x820. All boards and progress are disposable.
const Game = preload("res://scenes/game.tscn")
const Store = preload("res://board/progress_store.gd")
const Level = preload("res://levels/level_data.gd")
const Blade = preload("res://levels/devices/scissors.gd")
const Gate = preload("res://levels/devices/portal.gd")
const Wall = preload("res://levels/devices/wall.gd")
const Wheel = preload("res://levels/devices/turntable.gd")
const Rules = preload("res://board/fold_rules.gd")
const OCEAN = preload("res://themes/ocean.tres")
const SKY = preload("res://themes/sky.tres")
const FOREST = preload("res://themes/forest.tres")
const OUT := "res://../.runtime/device-capture/"
var game
var board
var path := "user://device-capture-%d.json" % Time.get_ticks_usec()
var checks := 0
var failures := 0
var tag := ""
var heading := ""


func _initialize() -> void:
	run.call_deferred()


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(tag + ": " + what)


func show_board(level: Level, theme: Resource, name_tag: String, title: String, note: String) -> void:
	tag = name_tag
	heading = theme.display_name + "  ·  " + note
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT + tag))
	level.bake_hints = false
	level.id = "device_" + tag
	level.title = title
	var data := level.to_level()
	expect(not data.is_empty(), level.device_error)
	data.art = theme
	data.chapter_id = theme.id
	data.chapter_title = theme.display_name
	game.levels[0] = data
	game._open_level(0)
	await process_frame
	await process_frame
	expect(board.scissors.ocean == (theme == OCEAN) and board.portal.sky == (theme == SKY), "theme selection")


func frame(i: int) -> void:
	game.pixel_nodes.level_number.text = heading
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.save_png(OUT + tag + "/%03d.png" % i) != OK:
		push_error("Cannot save frame")
		quit(1)


func gesture(i: int, cell: Vector2i, d: Vector2i) -> void:
	var start: Vector2 = board.get_global_transform_with_canvas() * board._center(cell)
	if i == 0:
		game._touch(0, start, true, false)
	var point: Vector2 = start + Vector2(d) * board.tile() * lerpf(0.21, 0.77, smoothstep(0, 8, i))
	if i >= 0 and i <= 8:
		game._drag(0, point)
	elif i == 16:
		expect(board.preview.get("valid", false), "gesture preview")
		game._touch(0, point, false, false)


# Mirror the same fixture about the travel axis to exercise all four directions.
func orient(cell: Vector2i, d: Vector2i) -> Vector2i:
	match d:
		Vector2i.LEFT: return Vector2i(6 - cell.x, cell.y)
		Vector2i.DOWN: return Vector2i(cell.y, cell.x)
		Vector2i.UP: return Vector2i(cell.y, 5 - cell.x)
	return cell


func scissors(d: Vector2i, name_tag: String, blocked := false) -> void:
	var level := Level.new()
	var blade := Blade.new()
	blade.id = &"buoy"
	blade.direction = d
	blade.start = Vector2i(2, 3)
	var grip := Vector2i(2, 1)
	var fold := d
	level.devices.append(blade)
	if blocked:
		var wall := Wall.new()
		wall.id = &"reef"
		wall.start = Vector2i(5, 3)
		wall.end = Vector2i(5, 4)
		level.devices.append(wall)
		for x in range(2, 7):
			for y in range(2, 5):
				if Vector2i(x,y) != wall.start:
					level.cyan.append(Vector2i(x,y))
		grip = Vector2i(6, 3)
		fold = Vector2i.LEFT
	else:
		blade.start = orient(blade.start, d) + Vector2i(maxi(-d.x, 0), maxi(-d.y, 0))
		blade.trigger_range = 2
		for x in range(3, 6):
			for y in range(1, 5):
				if x < 5 or y in [1,4]:
					level.cyan.append(orient(Vector2i(x,y), d))
		grip = orient(grip, d)
		level.cyan.append(grip)
	await show_board(level, OCEAN, name_tag, "螃蟹剪", "礁石阻挡" if blocked else "沿线剪开")
	var jaws = board.scissors
	var saw_approach := false
	var saw_close := false
	var saw_exit := false
	for i in 245:
		gesture(i - 21, grip, fold)
		await frame(i)
		if jaws.active:
			saw_approach = saw_approach or (jaws.phase == "approach" and jaws.aperture < 0.5)
			saw_close = saw_close or (jaws.phase == "close" and jaws.aperture < 0.25)
			saw_exit = saw_exit or jaws.phase == "exit"
	expect(not game.animating and saw_close and jaws.visible, "cut settles")
	expect(game.session.actions.size() == 1 and game.session.actions[0][5] == (3 if blocked else 2), "actual cuts")
	if blocked:
		expect(jaws.blocked_edge != Vector4i.ZERO and saw_exit, "stop at wall and return")
	else:
		expect(saw_approach and saw_exit and jaws.aperture == 1.0, "cycle before paper and reopen after")


func portal(carried: bool, rotate := false) -> void:
	var level := Level.new()
	var gate := Gate.new()
	gate.id = &"cloud"
	gate.exit = Vector2i(5, 1)
	level.devices.append(gate)
	var title := "固定入口"
	var key := "fixed"
	if not carried:
		gate.entry = Vector2i(3,3)
		level.cyan.assign([Vector2i(1,3),Vector2i(2,3),Vector2i(1,4),Vector2i(2,4),Vector2i(3,4)])
	else:
		title = "随纸入口"
		key = "moving"
		gate.owner = Rules.CYAN
		gate.entry = Vector2i(3,2)
		level.cyan.assign([gate.entry,Vector2i(4,2),Vector2i(4,3)])
		level.orange.assign([Vector2i(2,3),Vector2i(2,4),Vector2i(3,4)])
		if rotate:
			title = "纸轮联动"
			key = "wheel"
			level.cyan[2] = Vector2i(3,3)
			level.orange.assign([Vector2i(0,3),Vector2i(0,4),Vector2i(1,4)])
			var wheel := Wheel.new()
			wheel.id = &"wheel"
			wheel.pivot = Vector2i(4,3)
			wheel.button = Vector2i(1,3)
			level.devices.append(wheel)
	await show_board(level, SKY, key, "云隙星门", title)
	var lifted := false
	var flight := false
	var rotated := false
	for i in (181 if carried else 112):
		if rotate:
			gesture(i - 18, Vector2i(0,3), Vector2i.RIGHT)
			gesture(i - 101, Vector2i(1,3), Vector2i.DOWN)
			if board.rotor.active and board.rotor.turn.carries:
				rotated = true
		else:
			if carried:
				gesture(i - 29, gate.entry, Vector2i.DOWN)
			gesture(i - (104 if carried else 29), Vector2i(2,3), Vector2i.RIGHT)
			if not board.animation.is_empty() and board.animation.transfer_from != Rules.NONE:
				var phase := inverse_lerp(board.animation_landing, 1.0, board.animation_time)
				flight = flight or (phase >= 0.33 and phase < 0.65)
		await frame(i)
		lifted = lifted or board.moving_decal_bounds.has_area()
	expect(not game.animating and game.session.history.size() == (2 if carried else 1), "settled")
	if rotate:
		expect(rotated and board.state.entry == Vector2i(5,4), "two turns carry the entrance")
	else:
		expect(flight and board.state.stacks.get(gate.exit,[]) == [int(carried)], "one cell through gate")
		expect(board.state.entry == Vector2i(3,3) and (not carried or lifted), "decal follows fold")


func run() -> void:
	game = Game.instantiate()
	game.store = Store.new(game.levels, path)
	game.preferences.path = path + ".cfg"
	root.add_child(game)
	game._show_levels()
	board = game.board
	await process_frame
	await scissors(Vector2i.RIGHT, "right")
	await scissors(Vector2i.LEFT, "left")
	await scissors(Vector2i.UP, "up")
	await scissors(Vector2i.DOWN, "down")
	await scissors(Vector2i.RIGHT, "blocked", true)
	await portal(false)
	await portal(true)
	await portal(true, true)
	board.apply_art(FOREST)
	expect(not board.scissors.ocean and board.portal.moving == board.portal.CLASSIC_MOVING, "reset to forest")
	game.game_audio.set_music(false)
	game.queue_free()
	board = null
	game = null
	await process_frame
	for suffix in ["", ".bak", ".tmp", ".cfg"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)
	# Fixed FPS can run much faster than the audio thread.
	var finish := Time.get_ticks_msec() + 500
	while Time.get_ticks_msec() < finish:
		await process_frame
	print("Device render checks: %d, failures: %d" % [checks, failures])
	quit(int(failures != 0))
