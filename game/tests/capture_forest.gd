extends SceneTree
## Replay baked hints through actual gestures with an isolated progress file.
const Game = preload("res://scenes/game.tscn")
const Store = preload("res://board/progress_store.gd")
var game = Game.instantiate()
var out := ProjectSettings.globalize_path("res://../.runtime/forest/")
var movie := ""
var frame := 0


func _initialize() -> void:
	run.call_deferred()


func snap(name := "") -> void:
	await RenderingServer.frame_post_draw
	if not name.is_empty() or not movie.is_empty():
		var file := name if name else movie+"%03d"%frame
		var result := root.get_texture().get_image().save_png(out+file+".png")
		assert(result==OK)
		if not movie.is_empty():
			frame += 1


func run() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var path := "user://forest-capture-%d.json" % Time.get_ticks_usec()
	game.store = Store.new(game.levels,path)
	root.add_child(game)
	await process_frame
	for i in game.levels.size():
		if game.levels[i].chapter_id != "forest":
			continue
		assert(game.levels[i].art.id=="forest" and game.levels[i].chapter_id=="forest")
		game._open_level(i)
		var id: String = game.levels[i].id
		await process_frame
		if not game.levels[i].tutorial_ids.is_empty():
			assert(game.modal=="tutorial")
			for j in 104:
				await snap(id+"_tutorial" if j==42 else "")
			game.tutorials.close()
			game._pause()
			game._open_tutorial(true)
			assert(game.modal=="tutorial" and game.tutorials.replay)
			game.tutorials.close()
			assert(game.modal=="pause")
			game._resume_game()
			assert(game.modal=="")
		if i==9:
			var original: Dictionary = game.session.state
			game.session.state = original.duplicate(true)
			var cell := Vector2i(2,2)
			game.session.state.stacks[cell] = [0,1,2,3]
			game._refresh()
			var point: Vector2 = game.board.get_global_transform_with_canvas()*game.board._center(cell)
			for expected in [2,1,0,3]:
				game._touch(0,point,true,false)
				game._touch(0,point,false,false)
				assert(game.selection==expected)
				await snap()
			game._restart()
			assert(game.session.state==original)
			game.pixel_nodes.toast.hide()
		for j in 5:
			await snap()
		await snap(id)
		assert(game.board.stage_art.id=="forest" and "森林遗迹" in game.pixel_nodes.level_number.text)
		print(id," start")
		frame = 0
		movie = id+"_" if i in [5,6,7,9] else ""
		for j in 12:
			await snap()
		var b = game.board
		for step in game.levels[i].minimum:
			for stage in game._hint_depth():
				game._request_hint()
			var h: Dictionary = game.hint_result
			assert(h.has("cell"))
			game.pixel_nodes.toast.hide()
			var point: Vector2 = b.get_global_transform_with_canvas()*b._center(h.cell)
			var stack: Array = game.session.state.stacks[h.cell]
			for taps in stack.size():
				if (game.selection if game.selection in stack else stack.back()) == h.paper:
					break
				game._touch(0,point,true,false)
				game._touch(0,point,false,false)
				for t in 10:
					await snap()
			game._touch(0,point,true,false)
			for j in 8:
				var p: Vector2 = point+Vector2(h.direction)*b.tile()*(j+1)*0.105*b.get_global_transform_with_canvas().get_scale()
				game._drag(0,p)
				await snap()
				if j==7:
					game._touch(0,p,false,false)
			if not game.animating:
				push_error("gesture rejected "+id+str(h))
				quit(1)
				return
			while game.animating:
				await snap()
			for j in 10:
				await snap()
			assert(game.store.load_progress().session.state==game.session.state)
		assert(game.session.won() and game.modal=="result")
		for j in 22:
			await snap()
		movie = ""
		await snap(id+"_win")
	game.queue_free()
	for j in 75:
		await process_frame
	for suffix in ["",".bak"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(path+suffix)
	print("All ten gesture routes passed")
	quit()
