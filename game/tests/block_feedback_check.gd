extends SceneTree

const Rules = preload("res://board/fold_rules.gd")
const Store = preload("res://board/progress_store.gd")
const Wave = preload("res://board/mechanisms/wave.gd")
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func expect(ok: bool, note: String) -> void:
	if not ok:
		failures += 1
		push_error(note)


func check_locations() -> void:
	var a := Vector2i(1,1)
	var b := Vector2i(2,1)
	var state := Rules.new_state(Vector2i(5,3), [a,b,Vector2i(3,1)], [])
	var outside := Rules.resolve_fold(state,0,a,Vector2i.LEFT)
	expect(outside.reason == "out_of_bounds" and outside.blocked_cell.x < 0, "rim on the left")
	state = Rules.new_state(Vector2i(6,3),[b,Vector2i(3,1)],[])
	expect(Rules.resolve_fold(state,0,b,Vector2i.LEFT).reason == "one_side", "missing stationary side")
	state = Rules.new_state(Vector2i(6,3),[a,b,Vector2i(4,1)],[])
	var hole := Vector2i(3,1)
	state.holes = {hole:true}
	expect(Rules.resolve_fold(state,0,b,Vector2i.RIGHT).get("blocked_cell") == hole, "hole")
	state.erase("holes")
	var edge := Vector4i(3,1,3,2)
	expect(Rules.Walls.configure(state,[edge]), "wall fixture")
	expect(Rules.resolve_fold(state,0,b,Vector2i.RIGHT).get("blocked_edge") == edge, "wall segment")
	state = Rules.new_state(Vector2i(5,3),[a,b],[],Rules.NONE,Rules.FIXED_PORTAL,b,hole)
	state.holes = {hole:true}
	expect(Rules.resolve_fold(state,0,a,Vector2i.RIGHT).get("blocked_cell") == hole, "portal exit")
	var before := Rules.new_state(Vector2i(6,3),[],[hole])
	var landed := Rules.new_state(before.size,[b],[hole])
	landed.links = Rules.Paper.initial_links(landed.stacks)
	landed.wave = {"cell":b,"direction":Vector2i.RIGHT,"grade":1}
	var wave := Wave.resolve(before,landed)
	expect(wave.data.groups.size()==2 and wave.state.stacks.has(hole+Vector2i.RIGHT),"move downstream paper")
	landed.wall_edges = {edge:true}
	expect(Wave.resolve(before,landed).data.blocked_edge == edge, "wave stops at wall")
	landed.wall_edges = {Vector4i(4,1,4,2):true}
	landed.wave.grade = 3
	landed.stacks.erase(hole)
	expect(Wave.resolve(before,landed).get("kind") == "wave", "legal shortened push")


func run() -> void:
	check_locations()
	root.size = Vector2i(430,820)
	var game = preload("res://scenes/game.tscn").instantiate()
	var path := "user://block-check-%d.json" % OS.get_process_id()
	game.store = Store.new(game.levels,path)
	root.add_child(game)
	for level in game.levels:
		game.completed_ids[level.id] = true
	game._open_level(19)
	if game.modal == "tutorial":
		game.tutorials.close()
	for i in 6:
		await process_frame
	var board = game.board
	var start: Vector2 = board.get_global_transform_with_canvas()*board._center(Vector2i(1,1))
	var right := Vector2.RIGHT*float(board.tile())*0.42
	var mark = board.obstruction
	game._touch(1,start,true,false)
	game._drag(1,start+right)
	expect(mark.hit.get("exit_obstacle")=="backflow" and mark.hit.get("blocked_cell")==Vector2i(2,2)
		and "海浪" in game.hint_label.text,"wave returns orange to water")
	game._touch(1,start+right,false,false)
	expect(game.session.history.is_empty(),"invalid backflow costs no move")
	# Move orange clear of the water, then repeat the very same cyan drag.
	for y in [1,3]:
		var point: Vector2 = board.get_global_transform_with_canvas()*board._center(Vector2i(0,y))
		game._touch(1,point,true,false)
		game._touch(1,point+Vector2.DOWN*board.tile()*0.42,false,false)
		var remaining := 5.0
		while game.animating and remaining > 0.0:
			await process_frame
			remaining -= game.get_process_delta_time()
		expect(not game.animating,"orange setup finished")
	game._touch(1,start,true,false)
	game._drag(1,start+right)
	expect(mark.hit.is_empty() and game.candidate.get("valid",false) and game.candidate.get("wave",{}).get("groups",[]).size()==2,"two paper forecast")
	game._drag(1,start)
	game._touch(1,start,false,false)
	expect(mark.hit.is_empty() and game.session.history.size()==2,"cancel forecast")
	for index in [3,4]:
		game._open_level(index)
		if game.modal == "tutorial":
			game.tutorials.close()
		await process_frame
		start = board.get_global_transform_with_canvas()*board._center(Vector2i(1,1))
		game._touch(1,start,true,false)
		game._drag(1,start + Vector2.RIGHT*board.tile()*0.42)
		if index == 3:
			expect(mark.hit.get("blocked_edge") == Vector4i(2,1,2,2), "lower log section")
		else:
			expect(mark.hit.get("blocked_cell") == Vector2i(3,1), "bridge gap")
		if "--capture" in OS.get_cmdline_user_args():
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://../.runtime/blocked-%d.png" % (index+1))
		game._drag(1,start + Vector2.DOWN*board.tile()*0.42)
		expect(game.candidate.valid and mark.hit.is_empty() and not game.pixel_nodes.toast.visible,
			"legal direction clears warning")
		game._touch(1,start,false,true)
	game._show_levels()
	game.game_audio.set_music(false)
	await create_timer(2.4).timeout
	OS.delay_msec(350)
	game.queue_free()
	await process_frame
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(path+suffix)
	print("Block feedback failures: ",failures)
	quit(int(failures>0))
