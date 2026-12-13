extends SceneTree

const Game = preload("res://scenes/game.tscn")
const Store = preload("res://board/progress_store.gd")
var out: String
var view := SubViewport.new()
var game
var route
var old := false

func _initialize():
	out = OS.get_cmdline_user_args()[0]
	old = out.ends_with("before")
	DirAccess.make_dir_recursive_absolute(out)
	call_deferred("run")

func resize_to(w,h):
	view.size = Vector2i(w,h)
	view.size_2d_override = Vector2i(430,roundi(h*430.0/w))
	view.size_2d_override_stretch = true
	await process_frame
	await process_frame

func shot(tag):
	await process_frame
	await RenderingServer.frame_post_draw
	var im := view.get_texture().get_image()
	assert(im.save_png(out.path_join(tag+".png")) == OK)

func run():
	root.size = Vector2i(430,820)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	await resize_to(1260,2800)
	game = Game.instantiate()
	game.store = Store.new(game.levels,"user://sizing-%d.json"%OS.get_process_id())
	view.add_child(game)
	await process_frame
	for i in 3:
		game._open_level(i)
		if game.modal == "tutorial":
			game.tutorials.close()
		await process_frame
		await process_frame
		print(i, " ",game.board.tile()," ",game.board.board_rect())
		await shot("board"+str(i+1))
		game.completed_ids[game.levels[i].id] = true
	game._open_level(3)
	if game.modal == "tutorial":
		game.tutorials.close()
	game._show_levels()
	route = game.pixel_nodes.level_map
	await process_frame
	if not old:
		route.call("apply_insets",Vector4(0,42,0,19))
	for wh in [Vector2i(1260,2800),Vector2i(1080,2400),Vector2i(430,820),Vector2i(430,960)]:
		await resize_to(wh.x,wh.y)
		for y in [110,-401,-969,-1130,-1710]:
			route.camera.move_to(y)
			route._place()
			await shot("%dx%d_%d"%[wh.x,wh.y,y])
		if old:
			break
	if not old:
		route.set_process(false)
		for j in 2:
			for i in 90:
				route.camera.move_to(lerpf([-185.0,-895.0][j],[-625.0,-1345.0][j],smoothstep(0,89,i)))
				route.clock = i/18.0
				route._place()
				await shot("scroll%d_%03d"%[j,i])
	game.queue_free()
	await process_frame
	await create_timer(0.4).timeout
	quit()
