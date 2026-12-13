extends SceneTree

const Lab = preload("res://tutorial/preview/theme_lab.tscn")
const Rules = preload("res://board/fold_rules.gd")
const FPS := 15
var errors := 0
var checks := 0
var out := OS.get_environment("GUIDE_CAPTURE")


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(label)


func click(button: Button) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = button.get_global_rect().get_center()
		event.pressed = down
		root.push_input(event, true)


func capture(name: String) -> void:
	await RenderingServer.frame_post_draw
	var file := out.path_join(name + ".png")
	if root.get_texture().get_image().save_png(file) != OK:
		push_error(file)
		quit(2)


func _run() -> void:
	var lab = Lab.instantiate()
	root.add_child(lab)
	var card = lab.card
	var demo = card.demo
	await process_frame
	await process_frame
	for theme in 3:
		click(lab.tabs[theme])
		await process_frame
		await process_frame
		var id: String = lab.ART[theme].id
		expect(lab.current == theme, "Theme tab")
		if not out.is_empty():
			await capture(id + "_menu")
		for index in 4:
			click(lab.buttons[index])
			await process_frame
			await process_frame
			var player = demo.player
			if not player:
				push_error("Missing player %s %s" % [id, index])
				quit(1)
				return
			expect(player.elapsed > 0 and player.guide == lab.GUIDES[index], "Autoplay")
			expect(card.decor.skin.motif == id and demo.stage_art.id == id, "Same skin")
			expect(root.get_visible_rect().encloses(card.panel.get_global_rect()), "Card fits")
			demo.set_process(false)
			var first: Dictionary = player.clips[0]
			var initial: Dictionary = first.before.duplicate(true)
			match index:
				1:
					expect(first.edge == Vector4i(4,1,4,2) and first.after == initial, "Wall rejection")
					player.seek(demo, 2.5)
					expect(demo.wall_edge == first.edge and demo.state == initial, "Blocked edge feedback")
					expect(Rules.matches(player.clips[1].after, player.goals), "Left fold wins")
				2:
					expect(first.fold.cuts == [first.before.cutter] and Rules.matches(first.after, player.goals), "Single cut")
				3:
					var move: Dictionary = player.clips[1]
					expect(move.after.entry != move.before.entry and move.after.exit == move.before.exit, "Moving entry")
					for clip in [first, player.clips[2]]:
						expect(clip.fold.transfer_from == clip.before.entry and clip.fold.transfer_to == clip.before.exit, "Portal endpoints")
			var record: bool = not out.is_empty() and index == [1,2,3][theme]
			for frame in ceili(player.duration * FPS):
				player.seek(demo, float(frame) / FPS)
				if record:
					await capture("%s%04d" % [id, frame])
			player.seek(demo, player.duration * 3 + 0.05)
			expect(demo.state == initial and demo.animation.is_empty() and demo.pointer_time < 0, "Loop")
			player.seek(demo, 2.5)
			click(card.close_button)
			expect(not card.visible and not demo.is_processing() and demo.player == null, "Close")
			expect(demo.wall_edge == Vector4i.ZERO and demo.help_cell == Rules.NONE, "Clear markers")
			await process_frame
			await process_frame
			click(lab.buttons[index])
			expect(card.visible and demo.player.elapsed == 0 and demo.state == initial, "Restart")
			await process_frame
			await process_frame
			click(card.continue_button)
			await process_frame
			await process_frame
		click(lab.play_all)
		for i in (3 if theme == 0 else 4):
			await process_frame
			await process_frame
			expect(demo.player != null and demo.player.guide == lab.GUIDES[i], "Sequence")
			click(card.continue_button)
		expect(lab.menu.visible and not card.visible, "Sequence end")
		await process_frame
		await process_frame
	card.present(_basic(lab), preload("res://themes/default.tres"), false, false)
	expect(card.decor.skin.motif == "default" and not card.panel.has_theme_stylebox_override("panel"), "Default")
	print("Theme checks: ", checks, " failures: ", errors)
	lab.free()
	quit(1 if errors else 0)


func _basic(lab):
	var player = lab.Player.new()
	player.prepare(lab.GUIDES[0])
	return player
