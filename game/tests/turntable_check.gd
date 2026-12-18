extends SceneTree
## Isolated fixture. Use --fixed-fps 30 and -- --capture for the actual game gestures.
const Level = preload("res://levels/level_data.gd")
const Rules = preload("res://board/fold_rules.gd")
const Session = preload("res://board/session.gd")
const Store = preload("res://board/progress_store.gd")
const Game = preload("res://scenes/game.tscn")
const Solver = preload("res://tests/hint_solver.gd")
const Hint = preload("res://board/hint_table.gd")
const PLATE := Vector2i(1,3)
var failures := 0
var checks := 0
var path := "user://rotor-check-%d.json" % Time.get_ticks_usec()


func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func fixture(sky: bool) -> Level:
	var level := Level.new()
	level.id = "rotor_test"
	if sky:
		level.turn_pivot = Vector2i(4,3)
		level.turn_button = PLATE
		level.cyan = [Vector2i(3,2),Vector2i(4,2),Vector2i(3,3)]
		level.orange = [Vector2i(0,3),Vector2i(0,4),Vector2i(1,4)]
	else:
		level.board_size = Vector2i(7,5)
		level.turn_pivot = Vector2i(3,2)
		level.cyan = [Vector2i(1,2),Vector2i(1,3),Vector2i(1,4),Vector2i(2,4)]
	return level


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	if "--capture" in OS.get_cmdline_user_args():
		await capture()
	else:
		check_ejection()
		check_ocean()
		check_sky()
	for suffix in ["", ".tmp", ".bak"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(path+suffix)
	print("Turntable checks: %d, failures: %d" % [checks, failures])
	quit(int(failures>0))


func check_ejection() -> void:
	var cells := [Vector2i(0,1),Vector2i(1,1),Vector2i(2,1),Vector2i(1,2)]
	var start := Vector2i(1,2)
	var pivot := Vector2i(3,3)
	var wet := Rules.new_state(Vector2i(6,6),[Vector2i(2,2)],[])
	expect(not Rules.Turntable.configure(wet,pivot,Rules.NONE,true,true),"no wet start")
	for clockwise in [true,false]:
		var dest := Vector2i(3,4) if clockwise else Vector2i(2,1)
		var state := Rules.new_state(Vector2i(6,6),cells,[dest])
		expect(Rules.Turntable.configure(state,pivot,Rules.NONE,clockwise,true),"configure pool")
		var fold := Rules.resolve_fold(state,0,start,Vector2i.RIGHT)
		expect(fold.valid and fold.turn.shift==Vector2i(0,2 if clockwise else -2),"rotate then fully eject")
		expect(fold.state.stacks.get(dest)==[1,0],"different colors stack in order")
		expect(Rules.Paper.component(fold.state.links[0],dest).size()==3,"preserve bonds")
		for cell in fold.state.stacks:
			expect(not Rect2i(2,2,2,2).has_point(cell),"no resting paper in water")
	var state := Rules.new_state(Vector2i(6,6),cells,[])
	Rules.Turntable.configure(state,pivot,Rules.NONE,true,true)
	var combo := Rules.Scissors.configure(state,Vector2i(3,5),Vector2i.RIGHT)
	combo.wave = {"cell":Vector2i(3,4),"direction":Vector2i.LEFT,"grade":1}
	var chain := Rules.resolve_fold(combo,0,start,Vector2i.RIGHT)
	expect(chain.valid and chain.steps.map(func(step):return step.kind)==["fold","turn","wave","scissors"]
		and chain.cut_count==1,"eject onto wave then cut at final position")
	combo.wave.direction = Vector2i.UP
	var backflow := Rules.resolve_fold(combo,0,start,Vector2i.RIGHT)
	expect(backflow.valid and backflow.has("wave_turn") and backflow.wave_turn.shift.x>0,
		"upward wave turns clockwise and ejects to the right")
	# A blocked second launch must reject the whole move, not strand paper.
	var delivery := Rules.new_state(Vector2i(6,5),[Vector2i(0,2),Vector2i(0,1),Vector2i(1,1)],[])
	Rules.Turntable.configure(delivery,pivot,Rules.NONE,true,true)
	delivery.wave = {"cell":Vector2i(1,2),"direction":Vector2i.RIGHT,"grade":1}
	delivery.holes = {Vector2i(3,4):true}
	var original := delivery.duplicate(true)
	var denied := Rules.resolve_fold(delivery,0,Vector2i(0,2),Vector2i.RIGHT)
	expect(not denied.valid and denied.get("wave_blocked",false) and denied.blocked_cell==Vector2i(3,4)
		and denied.state==original and delivery==original,"blocked wave launch is atomic")
	for obstacle in [{"holes":{Vector2i(3,4):true}}, {"wall_edges":{Vector4i(3,4,4,4):true}}, {"size":Vector2i(6,5)}]:
		var blocked := state.duplicate(true)
		blocked.merge(obstacle,true)
		var session := Session.new({"state":blocked,"goals":[]})
		var fold := session.preview(0,start,Vector2i.RIGHT)
		var cause := "outside" if obstacle.has("size") else ("wall" if obstacle.has("wall_edges") else "obstacle")
		expect(fold.get("exit_obstacle","")==cause, "identify blocked launch: "+cause)
		expect(not fold.valid and fold.reason=="turn_blocked" and not session.commit(fold)
			and session.history.is_empty(),"blocked exit cancels whole move")


func check_ocean() -> void:
	var shared := fixture(false)
	shared.orange = [Vector2i(4,2), Vector2i(5,2)]
	var together := Session.new(shared.to_level()).preview(0,Vector2i(1,4),Vector2i.UP)
	expect(together.valid and together.has("turn") and together.turn.cargo.has(Vector2i(5,2))
		and together.state.stacks.get(Vector2i(3,4),[]).has(1),"all touching sheets including overhang rotate")
	shared.orange = [Vector2i(5,2)]
	var outside := Session.new(shared.to_level()).preview(0,Vector2i(1,4),Vector2i.UP)
	expect(outside.valid and not outside.turn.cargo.has(Vector2i(5,2)),"outside sheet stays put")
	var level := fixture(false)
	level.cyan_goal = [Vector2i(2,0),Vector2i(2,1),Vector2i(3,0)]
	var s := Session.new(level.to_level())
	var result := s.preview(0,Vector2i(1,4),Vector2i.UP)
	expect(result.has("turn") and result.turn.cargo.size()==3 and not s.won(), "edge entry lifts entire piece")
	expect(s.commit(result) and s.won() and s.actions.size()==1, "final rotated goals count as one step")
	expect(s.state.links[0].size()==2 and s.undo() and s.state==s.initial, "preserve bonds and undo")
	var entries := Solver.new(s.initial,s.goals).solve()
	expect(entries.get(Hint.state_key(s.initial), [0])[0]==1, "solver sees rotated goal")
	level.turn_clockwise = false
	var reverse := Session.new(level.to_level()).preview(0,Vector2i(1,4),Vector2i.UP)
	expect(reverse.state.stacks.has(Vector2i(4,4)) and reverse.state.turntable.phase==3, "counterclockwise")
	level.turn_clockwise = true
	level.cyan_goal.clear()
	level.holes = [Vector2i(2,0)]
	expect(Session.new(level.to_level()).preview(0,Vector2i(1,4),Vector2i.UP).get("blocked_cell")==Vector2i(2,0), "hole blocks turn")
	level.holes.clear()
	level.wall_segments = [Vector4i(1,1,2,1)]
	expect(Session.new(level.to_level()).preview(0,Vector2i(1,4),Vector2i.UP).get("impact_edge")==level.wall_segments[0], "wall across arc")
	level.wall_segments.clear()
	level.cyan.append(Vector2i(2,2))
	expect(not Session.new(level.to_level()).preview(0,Vector2i(1,4),Vector2i.UP).has("turn"), "already in water")
	level.turn_pivot = Vector2i.ZERO
	expect(level.to_level().is_empty(), "incomplete sensor")


func check_sky() -> void:
	var level := fixture(true)
	var layout: Dictionary = level.to_level()
	var s := Session.new(layout)
	expect(s.commit(s.preview(1,Vector2i(0,3),Vector2i.RIGHT)) and s.state.turntable.phase==1, "press")
	var held := s.preview(0,Vector2i(4,2),Vector2i.RIGHT)
	expect(held.valid and not held.has("turn"), "plate held")
	var pressed := s.state
	expect(s.commit(s.preview(1,PLATE,Vector2i.DOWN)) and s.state.turntable.phase==2
		and s.state.stacks.has(Vector2i(5,4)), "release also clockwise")
	var store := Store.new([layout], path)
	var ok := store.save_progress({},0,Rules.AUTO,s)
	var saved := store.load_progress()
	expect(ok==OK and saved.has("session") and saved.session.state==s.state, "replay both turns")
	expect(s.undo() and s.state==pressed and s.undo() and s.state==s.initial, "undo release and press")
	level.cyan.append(Vector2i(2,2))
	level.cyan.append(Vector2i(2,3))
	var blocked := Session.new(level.to_level()).preview(1,Vector2i(0,3),Vector2i.RIGHT)
	expect(not blocked.valid and blocked.reason=="turn_blocked","do not tear paper")
	expect(blocked.get("overhang",{})=={Vector2i(2,2):true,Vector2i(2,3):true},
		"mark every protruding cell and no other sheet")


func capture() -> void:
	var game = Game.instantiate()
	game.store = Store.new(game.levels,path)
	root.add_child(game)
	for i in [1,2]:
		game.completed_ids[game.levels[i-1].id] = true
		game.levels[i].art = preload("res://themes/ocean.tres") if i==1 else preload("res://themes/sky.tres")
		game.levels[i].tutorial_ids = []
		var level := fixture(i==2)
		var scene: Dictionary = game.levels[i]
		var art = scene.art
		scene.merge(level.to_level(),true)
		scene.id = "turn_check_%d" % i
		scene.title = "潮汐漩涡" if i==1 else "风之纸轮"
		game._open_level(i)
		game.pixel_nodes.level_number.text = art.display_name + "  ·  机关演示"
		await process_frame
		await process_frame
		var b = game.board
		var out := ProjectSettings.globalize_path("res://../.runtime/turn-live/"+art.id+"/")
		DirAccess.make_dir_recursive_absolute(out)
		var point: Vector2
		for frame in 180:
			if frame==24 or (i==2 and frame==102):
				var cell := Vector2i(1,4) if i==1 else (PLATE if frame==102 else Vector2i(0,3))
				var d := Vector2.UP if i==1 else (Vector2.DOWN if frame==102 else Vector2.RIGHT)
				point = b.get_global_transform_with_canvas()*b._center(cell)
				game._touch(0,point,true,false)
				point += d*b.tile()*0.73
				game._drag(0,point)
				expect(b.preview.has("turn"), "gesture predicts turn")
			if frame==49 or (i==2 and frame==127):
				game._touch(0,point,false,false)
			if frame in [64,142] and (i==2 or frame==64):
				expect(game.animating and b.rotor.active, "locked while rotating")
			game.pixel_nodes.level_number.text = art.display_name + "  ·  机关演示"
			await RenderingServer.frame_post_draw
			if frame in [85,164] and (frame==85 or i==2):
				expect(b.rotor.active and absf(b.rotor.angle-PI/2)<0.07, "each animated quarter-turn matches the landing")
			if root.get_texture().get_image().save_png(out+"%03d.png"%frame)!=OK:
				push_error("capture failed")
				quit(1)
				return
		expect(not game.animating and game.session.state.turntable.phase==i and game.session.history.size()==i, "gesture settled")
		game._undo()
		expect(game.session.state.turntable.phase==i-1, "game undo")
	game.queue_free()
	await process_frame
	var end := Time.get_ticks_msec()+450
	while Time.get_ticks_msec()<end:
		await process_frame
