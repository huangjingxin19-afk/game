extends SceneTree

## Run with --path game --resolution 430x820 --script res://tests/fold_comparison.gd.
## Add -- <absolute output folder> to record the two landing profiles.
const Game = preload("res://scenes/game.tscn")
const Catalog = preload("res://levels/catalog.gd")
const Store = preload("res://board/progress_store.gd")
const Renderer = preload("res://presentation/fold_renderer.gd")
const SAMPLE_LEVELS := [5, 6]
const START_CELLS := [Vector2i(0, 1), Vector2i(3, 1)]
const DIRECTIONS := [Vector2.RIGHT, Vector2.LEFT]
const MODES := ["1.0.11", "Slower", "Book page", "Size-aware"]
const FPS := 60.0
const Rules = preload("res://board/fold_rules.gd")

var game: Control
var status: Label
var sample := 0
var mode := 3
var arc_light := true
var tip_lands_last := true
var arched_landing := true
var arch_toggle: CheckButton
var busy := false
var save_path := "user://fold-comparison-%d.json" % OS.get_process_id()


func _initialize() -> void:
	call_deferred("_run")


func _finalize() -> void:
	for suffix in ["", ".tmp", ".bak"]:
		if FileAccess.file_exists(save_path + suffix):
			DirAccess.remove_absolute(save_path + suffix)


func _run() -> void:
	game = Game.instantiate()
	game.store = Store.new(Catalog.all(), save_path)
	root.add_child(game)
	for id in game.tutorials.guides:
		game.tutorials.read_ids[id] = true
	for i in 6:
		game.completed_ids[game.levels[i].id] = true
	var overlay := CanvasLayer.new()
	root.add_child(overlay)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	overlay.add_child(panel)
	var controls := VBoxContainer.new()
	panel.add_child(controls)
	var modes := HBoxContainer.new()
	var actions := HBoxContainer.new()
	controls.add_child(modes)
	controls.add_child(actions)
	for i in MODES.size():
		_button(modes, MODES[i], _set_mode.bind(i))
	_button(actions, "Corner", _set_sample.bind(0))
	_button(actions, "Branches", _set_sample.bind(1))
	_button(actions, "Replay", _replay.bind(1.0))
	_button(actions, "Slow", _replay.bind(0.25))
	var lighting := CheckButton.new()
	lighting.text = "Arc shading"
	lighting.button_pressed = arc_light
	lighting.toggled.connect(_set_arc_light)
	var switches := HBoxContainer.new()
	controls.add_child(switches)
	switches.add_child(lighting)
	var landing := CheckButton.new()
	landing.text = "Tip lands last"
	landing.button_pressed = tip_lands_last
	landing.toggled.connect(_set_tip_landing)
	switches.add_child(landing)
	arch_toggle = CheckButton.new()
	arch_toggle.text = "Arched landing"
	arch_toggle.button_pressed = arched_landing
	arch_toggle.toggled.connect(_set_arch_landing)
	controls.add_child(arch_toggle)
	status = Label.new()
	controls.add_child(status)
	_set_mode(mode)
	_set_sample(sample)
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		busy = true
		if args[0] == "--verify":
			await _verify()
		else:
			await _record(args[0])


func _button(row: HBoxContainer, title: String, action: Callable) -> void:
	var button := Button.new()
	button.text = title
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	row.add_child(button)


func _set_mode(index: int) -> void:
	if busy:
		return
	mode = index
	_apply_mode()


func _apply_mode() -> void:
	game.board.fold_profile = Renderer.local_surface
	if mode >= 2:
		game.board.fold_profile = _book_surface.bind(mode == 3)
	game.board.ordinary_fold_motion_seconds = Renderer.BOOK_MOTION_TIME if mode != 0 else 0.0
	game.board.queue_redraw()
	arch_toggle.disabled = mode != 3 or not tip_lands_last
	var name: String = MODES[mode]
	if mode == 3 and tip_lands_last:
		name = "Arched" if arched_landing else "Previous landing"
	status.text = "%s  |  %s" % [name, "245 ms to land" if mode != 0 else "196 ms to land"]


func _set_arc_light(enabled: bool) -> void:
	arc_light = enabled
	game.board.queue_redraw()


func _set_tip_landing(enabled: bool) -> void:
	tip_lands_last = enabled
	_apply_mode()


func _set_arch_landing(enabled: bool) -> void:
	arched_landing = enabled
	_apply_mode()


func _set_sample(index: int) -> void:
	if busy or game.animating:
		return
	sample = index
	game._open_level(SAMPLE_LEVELS[sample])


func _book_surface(tile: float, count: int, angle: float, scale_to_paper: bool) -> Dictionary:
	return Renderer.book_surface(tile, count, angle, scale_to_paper, arc_light, tip_lands_last, arched_landing)


func _point(lift: float, axis := Vector2.ZERO, cell := Rules.NONE) -> Vector2:
	var board = game.board
	if axis == Vector2.ZERO:
		axis = DIRECTIONS[sample]
	if cell == Rules.NONE:
		cell = START_CELLS[sample]
	var local: Vector2 = board._center(cell) + axis * board.tile() * lift
	return board.get_global_transform_with_canvas() * local


func _touch(lift: float, down: bool) -> void:
	game._touch(1, _point(lift), down, false)


func _replay(speed: float) -> void:
	if busy or game.animating:
		return
	busy = true
	game._open_level(SAMPLE_LEVELS[sample])
	await process_frame
	Engine.time_scale = speed
	_touch(0.0, true)
	for i in range(1, 21):
		game._drag(1, _point(i * 0.055))
		await create_timer(0.016).timeout
	_touch(1.10, false)
	while game.animating:
		await process_frame
	Engine.time_scale = 1.0
	busy = false


func _record(folder: String) -> void:
	for speed: float in [1.0, 0.25]:
		for scenario in SAMPLE_LEVELS.size():
			sample = scenario
			var release_angle := -1.0
			for appearance in 2:
				mode = 3
				arched_landing = appearance == 1
				arch_toggle.set_pressed_no_signal(arched_landing)
				_apply_mode()
				status.text += "  |  %s" % ("1x" if speed == 1.0 else "0.25x")
				var tag := "normal" if speed == 1.0 else "slow"
				var path := folder.path_join("%s-%d-%d" % [tag, sample, appearance])
				var start := await _record_fold(path, speed)
				if start < 0.0 or (release_angle >= 0.0 and not is_equal_approx(start, release_angle)):
					push_error("Recording failed or release pose differs between modes")
					quit(1)
					return
				release_angle = start
	print("Recorded matching gestures for both landing profiles at both speeds")
	quit()


func _record_fold(path: String, speed: float) -> float:
	if DirAccess.make_dir_recursive_absolute(path) != OK:
		return -1.0
	game._open_level(SAMPLE_LEVELS[sample])
	await process_frame
	const LEAD := 12
	var drag_frames := roundi(20.0 / speed)
	var release := LEAD + drag_frames
	var finish := release + ceili(0.329 * FPS / speed) + 24
	var start := 0.0
	game.board.set_process(false)
	for i in finish:
		if i == LEAD:
			_touch(0.0, true)
		if i >= LEAD and i < release:
			game._drag(1, _point(1.20 * (i - LEAD + 1) / drag_frames))
			game.board.motion.advance(speed / FPS)
			game.board.queue_redraw()
		if i == release:
			_touch(1.20, false)
			start = game.board.animation_start_angle
			for tween in get_processed_tweens():
				tween.pause()
		if i >= release:
			var elapsed := (i - release) * speed / FPS
			game._frame(clampf(elapsed / game.board.animation_duration, 0.0, 1.0))
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(path.path_join("%03d.png" % i)) != OK:
			return -1.0
	for tween in get_processed_tweens():
		tween.kill()
	game.board.set_process(true)
	game.board.animation = {}
	game.animating = false
	return start


func _verify() -> void:
	mode = 3
	_apply_mode()
	if not _verify_paper_sizes() or not _verify_arch_landing():
		push_error("Scaled curl, grid joins or mirrored landing failed")
		quit(1)
		return
	for scenario in SAMPLE_LEVELS.size():
		sample = scenario
		if not await _verify_gestures():
			push_error("Gesture check failed on level %d" % (SAMPLE_LEVELS[sample] + 1))
			quit(1)
			return
	var board = game.board
	var ordinary := {"cuts": [], "transfer_from": Rules.NONE}
	board.configure_fold_timing(ordinary)
	if not is_equal_approx(board.animation_duration, 0.329) \
			or not is_equal_approx(board.animation_duration * board.animation_landing, 0.245):
		push_error("Incorrect ordinary animation timing")
		quit(1)
		return
	for special in [{"cuts": [Vector2i.ZERO], "transfer_from": Rules.NONE},
			{"cuts": [], "transfer_from": Vector2i.ZERO}]:
		board.configure_fold_timing(special)
		var duration := Renderer.duration(special)
		var landing := Renderer.FOLD_END
		if board.themed_cutter() and not special.cuts.is_empty():
			var travel := duration*landing
			duration = travel+0.34
			landing = travel/duration
		if not is_equal_approx(board.animation_duration,duration) or not is_equal_approx(board.animation_landing,landing):
			push_error("Special animation timing changed")
			quit(1)
			return
	game.queue_free()
	await process_frame
	await create_timer(0.5).timeout
	print("Verified book-page geometry, both gesture samples and animation timing")
	quit()


func _verify_paper_sizes() -> bool:
	for count in [1, 2, 3, 6]:
		var old := _book_surface(1.0, count, PI / 2.0, false)
		var middle := _book_surface(1.0, count, PI / 2.0, true)
		var flat := _book_surface(1.0, count, PI, true)
		if not is_equal_approx(middle.bend_depth, old.bend_depth * count):
			return false
		if not flat.sample.call(float(count)).is_equal_approx(Vector2(-count, 0)):
			return false
		for i in range(1, middle.cuts.size()):
			if middle.cuts[i - 1] >= middle.cuts[i]:
				return false
		for i in range(1, count + 1):
			if float(i) not in middle.cuts:
				return false
		var contact := _book_surface(1.0, count, deg_to_rad(167.0), true)
		var near: Vector2 = contact.sample.call(0.25 * count)
		var tip_lifting: Vector2 = contact.sample.call(float(count))
		if not near.is_equal_approx(Vector2(-0.25 * count, 0.0)) or tip_lifting.y <= 0.0:
			return false
		var curl_end: Vector2 = middle.sample.call(middle.bend_depth)
		var tip: Vector2 = middle.sample.call(float(count))
		if not is_equal_approx(tip.x, curl_end.x) or not is_equal_approx(tip.y - curl_end.y, count - middle.bend_depth):
			return false
	return true


func _verify_arch_landing() -> bool:
	for count in [1, 2, 3, 6]:
		var depth := float(count)
		var tip := Vector2.ZERO
		for degrees in [160.0, 167.0, 175.0, 179.0, 180.0]:
			var angle := deg_to_rad(degrees)
			var surface := _book_surface(1.0, count, angle, true)
			var next_tip: Vector2 = surface.sample.call(depth)
			if degrees > 160.0 and next_tip.y >= tip.y:
				return false
			if degrees < 180.0 and next_tip.y <= 0.0:
				return false
			if degrees == 167.0:
				var flat: Vector2 = surface.sample.call(depth * 0.5)
				var arch: Vector2 = surface.sample.call(depth * 0.9)
				if not flat.is_equal_approx(Vector2(-depth * 0.5, 0.0)) \
						or arch.y <= 0.0 or arch.y >= next_tip.y:
					return false
			tip = next_tip
		if not tip.is_equal_approx(Vector2(-depth, 0.0)):
			return false
		var start := deg_to_rad(145.0)
		var before: Vector2 = _book_surface(1.0, count, start, true).sample.call(depth)
		var after: Vector2 = _book_surface(1.0, count, start + 0.00001, true).sample.call(depth)
		if before.distance_to(after) > 0.001:
			return false
	return true


func _verify_gestures() -> bool:
	game._open_level(SAMPLE_LEVELS[sample])
	await process_frame
	var board = game.board
	var cell: Vector2i = START_CELLS[sample]
	var steps: int = game.session.history.size()
	var initial: Vector2 = DIRECTIONS[sample]
	var next := Vector2.DOWN
	game._touch(1, _point(0.0, initial, cell), true, false)
	for i in range(1, 13):
		game._drag(1, _point(1.2 * i / 12.0, initial, cell))
		board.motion.advance(1.0 / FPS)
	if board.motion.angle <= 0.7 or not game.candidate.get("valid", false):
		return false
	game._drag(1, _point(0.8, next, cell))
	if not game.candidate.get("valid", false) or board.motion.shown.direction != Vector2i(initial):
		return false
	var wanted: Dictionary = game.candidate.state
	game._touch(1, _point(0.8, next, cell), false, false)
	if board.pending_fold.is_empty() or game.session.state != wanted:
		return false
	while game.animating:
		await process_frame
	game._undo()
	game._touch(1, _point(0.0, initial, cell), true, false)
	game._drag(1, _point(1.2, initial, cell))
	board.motion.advance(0.05)
	game._touch(1, _point(1.2, initial, cell), false, true)
	if board.motion.angle <= 0.0 or game.session.history.size() != steps:
		return false
	board.motion.advance(0.13)
	return board.motion.angle == 0.0 and game.session.history.size() == steps
