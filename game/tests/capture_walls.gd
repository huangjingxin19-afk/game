extends SceneTree
## Native viewport capture. Pass an output directory after -- and optionally --stills.
const Lab = preload("res://tests/wall_lab.tscn")
var lab = Lab.instantiate()
var out: String


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		quit(1)
		return
	out = args[0]
	if out.is_relative_path():
		out = ProjectSettings.globalize_path("res://").path_join(out)
	run.call_deferred()


func snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := out.path_join(name + ".png")
	if root.get_texture().get_image().save_png(path) != OK:
		push_error("Could not capture " + path)
		quit(1)


func choose(skin: int, layout: int) -> void:
	lab.skins.select(skin)
	lab.layouts.select(layout)
	lab.reset()
	await process_frame
	await process_frame


func drag_start() -> void:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = lab.board._center(lab.start)
	lab._input_board(press)
	var move := InputEventMouseMotion.new()
	move.position = press.position + Vector2(lab.direction) * lab.board.tile() * 0.75
	lab._input_board(move)


func drag_end() -> void:
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.position = lab.board._center(lab.start) + Vector2(lab.direction) * lab.board.tile() * 0.75
	lab._input_board(release)


func run() -> void:
	root.add_child(lab)
	lab.set_process(false)
	var stills := "--stills" in OS.get_cmdline_user_args()
	for skin in 3:
		var name := str(lab.ART[skin].id)
		DirAccess.make_dir_recursive_absolute(out.path_join(name))
		await choose(skin, lab.MIXED)
		await snap(name)
		await choose(skin, lab.JOINTS)
		await snap(name + "-nodes")
		await choose(skin, lab.SWEEP)
		drag_start()
		lab.tick(0.08)
		await snap(name + "-hit")
		if not lab.board.preview.has("blocked_edge") or lab.board.motion.angle <= 0:
			push_error("Drag should hit the wall tip")
			quit(1)
			return
		drag_end()
		lab.tick(0.5)
		if not lab.session.actions.is_empty() or lab.board.motion.angle != 0:
			push_error("Blocked drag did not return")
			quit(1)
			return
		if skin > 0:
			await choose(skin, lab.FLUSH)
			lab.demo()
			for frame in 43:
				lab.tick(1.0/24)
			await snap(name + "-flush")
			if lab.board.push.distance != 0 or lab.board.push.impact_time < 0:
				push_error("Flush impact should have no translation")
				quit(1)
				return
		if stills:
			continue
		# Start with the same blocked flip, then compare a legal fold to
		# two different push effects. No campaign pages or saved progress.
		await choose(skin, lab.MIXED)
		for i in 132:
			if i == 15:
				drag_start()
			elif i == 31:
				drag_end()
			elif i == 63:
				lab.demo()
			elif i == 50:
				await choose(skin, lab.ALONG if skin == 0 else lab.PUSH)
			lab.tick(1.0/24)
			await snap(name + "/%03d" % i)
		if (skin == 0 and lab.session.actions.size() != 1) or (skin != 0 and lab.board.push.flow.travel != 1):
			push_error("Bad final wall preview " + name)
			quit(1)
			return
	if not stills:
		DirAccess.make_dir_recursive_absolute(out.path_join("cut"))
		await choose(0, lab.SCISSORS)
		for i in 115:
			if i == 12:
				lab.demo()
			lab.tick(1.0/24)
			await snap("cut/%03d" % i)
		if lab.session.actions.back()[5] != 3 or lab.board.scissors.active:
			push_error("Scissor stop not reached")
			quit(1)
			return
	lab.queue_free()
	await process_frame
	quit()
