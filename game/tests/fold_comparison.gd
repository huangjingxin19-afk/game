extends SceneTree

## Run with --path game --resolution 430x820 --script res://tests/fold_comparison.gd.
## Add -- <absolute output folder> to record deterministic comparison frames.
const Game = preload("res://scenes/game.tscn")
const Catalog = preload("res://levels/catalog.gd")
const Store = preload("res://board/progress_store.gd")
const Renderer = preload("res://presentation/fold_renderer.gd")
const SAMPLE_LEVELS := [0, 4]
const START_CELLS := [Vector2i(2, 2), Vector2i(4, 0)]
const DIRECTIONS := [Vector2.RIGHT, Vector2.LEFT]
const MODES := ["1.0.10", "Local .32", "Local .12", "Top-down", "Final .12"]

var game: Control
var status: Label
var sample := 0
var mode := 4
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
	game.cleared = 4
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
	_button(actions, "Long strip", _set_sample.bind(0))
	_button(actions, "Moving portal", _set_sample.bind(1))
	_button(actions, "Replay", _replay.bind(1.0))
	_button(actions, "Slow", _replay.bind(0.25))
	status = Label.new()
	controls.add_child(status)
	_set_mode(mode)
	_set_sample(sample)
	if not OS.get_cmdline_user_args().is_empty():
		busy = true
		await _record(OS.get_cmdline_user_args()[0])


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
	game.board.fold_profile = _legacy_surface if mode == 0 else Callable()
	game.board.fold_projection = [0.32, 0.32, 0.12, 0.0, 0.12][mode]
	game.board.fold_crease_shadow = Renderer.CREASE_SHADOW if mode == 4 else 0.0
	game.board.queue_redraw()
	status.text = "%s   |   Drag on the board or replay" % MODES[mode]


func _set_sample(index: int) -> void:
	if busy or game.animating:
		return
	sample = index
	game._open_level(SAMPLE_LEVELS[sample])


func _legacy_surface(tile: float, count: int, angle: float) -> Dictionary:
	var depths := PackedFloat64Array([0.0])
	var samples := PackedVector2Array([Vector2.ZERO])
	var spacing := tile / 6.0
	var strips := count * 6
	var bend := 0.0
	const REVEAL := 0.58
	if angle > 0.0 and angle < REVEAL:
		bend = 0.24 * sin(PI * angle / REVEAL)
	elif angle < PI:
		bend = -0.56 * pow(maxf(0.0, sin(PI * (angle - REVEAL) / (PI - REVEAL))), 0.75)
	for i in strips:
		var tangent := angle + bend * (i + 0.5) / strips
		var offset := Vector2(cos(tangent), maxf(0.0, sin(tangent))) * spacing
		if angle >= PI:
			offset.y = 0.0
		samples.append(samples[-1] + offset)
		depths.append((i + 1) * spacing)
	var section := func(depth: float) -> Vector2:
		var index := clampf(depth / spacing, 0.0, strips)
		var lower := mini(int(index), strips - 1)
		return samples[lower].lerp(samples[lower + 1], index - lower)
	return {"cuts": depths, "sample": section, "bend_depth": 0.0}


func _point(lift: float) -> Vector2:
	var board = game.board
	var local: Vector2 = board._center(START_CELLS[sample]) + DIRECTIONS[sample] * board.tile() * lift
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
	for scenario in SAMPLE_LEVELS.size():
		sample = scenario
		for appearance in MODES.size():
			mode = appearance
			_apply_mode()
			game._open_level(SAMPLE_LEVELS[sample])
			await process_frame
			var path := folder.path_join("%d-%d" % [sample, mode])
			if DirAccess.make_dir_recursive_absolute(path) != OK:
				quit(1)
				return
			for i in range(84):
				if i == 8:
					_touch(0.0, true)
					game.board.set_process(false)
				if i >= 8 and i < 38:
					game._drag(1, _point(1.10 * (i - 8) / 29.0))
					game.board.motion.advance(1.0 / 60.0)
					game.board.queue_redraw()
				if i == 38:
					_touch(1.10, false)
					for tween in get_processed_tweens():
						tween.pause()
				if i >= 38:
					game._frame(clampf((i - 38) / 35.0, 0.0, 1.0))
				await RenderingServer.frame_post_draw
				var image := root.get_texture().get_image()
				if image.save_png(path.path_join("%03d.png" % i)) != OK:
					quit(1)
					return
			for tween in get_processed_tweens():
				tween.kill()
			game.board.set_process(true)
			game.board.animation = {}
			game.animating = false
	print("Recorded all five appearances on both samples")
	quit()
