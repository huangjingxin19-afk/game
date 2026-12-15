extends SceneTree
## Isolated session. Capture the SFX bus, excluding music.
const Game = preload("res://scenes/game.tscn")
const Store = preload("res://board/progress_store.gd")
const Feedback = preload("res://presentation/board_feedback.gd")
var game = Game.instantiate()
var cues := []
var phases := []
var failures := 0
var checks := 0
var path := "user://sfx-check-%d.json" % Time.get_ticks_usec()


func _initialize() -> void:
	run.call_deferred()


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		push_error(message+" "+str(cues))
		failures += 1


func gesture(cell: Vector2i, direction: Vector2i, cancel := false) -> void:
	var board = game.board
	var start: Vector2 = board._center(cell)
	var xform: Transform2D = board.get_global_transform_with_canvas()
	var end: Vector2 = xform*(start+Vector2(direction)*board.tile()*0.68)
	game._touch(0,xform*start,true,false)
	game._drag(0,end)
	game._touch(0,end,false,cancel)


func open(index: int) -> void:
	game._open_level(index)
	await process_frame
	await process_frame
	cues.clear()
	phases.clear()


func run() -> void:
	game.store = Store.new(game.levels,path)
	root.add_child(game)
	for id in game.tutorials.guides:
		game.tutorials.read_ids[id] = true
	for i in 7:
		game.completed_ids[game.levels[i].id] = true
	var audio = game.game_audio
	audio.cue_played.connect(func(cue):
		cues.append(cue)
		if cue in [&"plate_press",&"vine_travel",&"log_sink"]:
			phases.append(game.board.vine.phase)
	)
	var bus := AudioServer.get_bus_index(&"SFX")
	var meter := AudioEffectCapture.new()
	meter.buffer_length = 2.0
	var index := AudioServer.get_bus_effect_count(bus)
	AudioServer.add_bus_effect(bus,meter)
	await open(3)
	gesture(Vector2i(1,1),Vector2i.RIGHT,true)
	gesture(Vector2i(1,1),Vector2i.ZERO)
	expect(cues.is_empty(),"cancel and tap are silent")
	gesture(Vector2i(1,1),Vector2i.RIGHT)
	expect(cues==[&"wood_block"] and game.session.history.is_empty(),"wall release")
	await open(6)
	gesture(Vector2i(2,1),Vector2i.ZERO)
	gesture(Vector2i(1,1),Vector2i.ZERO)
	expect(cues==[&"paper_layer"],"manual layer selection only")
	await open(7)
	gesture(Vector2i(1,3),Vector2i.DOWN)
	while game.animating:
		await process_frame
	cues.clear()
	var origin: Vector2 = game.board.get_global_transform_with_canvas() * game.board._center(Vector2i(2,4))
	var lifted: Vector2 = game.board.get_global_transform_with_canvas() * (game.board._center(Vector2i(2,4)) + Vector2.RIGHT * game.board.tile() * 0.6)
	game._touch(0,origin,true,false)
	game._drag(0,lifted)
	game._drag(0,lifted)
	game._drag(0,origin)
	game._touch(0,origin,false,false)
	expect(cues == [&"paper_drag",&"paper_rebound"] and game.session.history.size() == 1,"cancelled drag preserves setup fold")
	cues.clear()
	var test_fold := {"transfer_from": Vector2i(-1,-1), "moves":[{"from":Vector2i.ZERO,"final":Vector2i.RIGHT}],
		"landed":{"stacks":{Vector2i.RIGHT:[0,1]}}}
	var sound := Feedback.fold_sound({"stacks":{Vector2i.ZERO:[0,1]}}, test_fold)
	expect(sound.lift == &"paper_stack_fold" and sound.landing == &"paper_overlap", "layer lift and landing")
	test_fold.landed.stacks[Vector2i.RIGHT] = [0]
	sound = Feedback.fold_sound({"stacks":{Vector2i.ZERO:[0,1]}}, test_fold)
	expect(sound.landing == &"", "thick flip contains its own landing")
	await create_timer(0.25).timeout
	meter.clear_buffer()
	gesture(Vector2i(2,4),Vector2i.RIGHT)
	while game.animating:
		await process_frame
	expect(cues==[&"paper_drag",&"paper_lift",&"paper_crease",&"plate_press",&"vine_travel",&"log_sink"],"vine sequence")
	expect(phases.size()==3 and phases[0]==0 and phases[1]>=0.16 and phases[2]>=0.60,"vine timing")
	print("Vine phases ",phases)
	var peak := 0.0
	for sample in meter.get_buffer(meter.get_frames_available()):
		peak = maxf(peak,maxf(absf(sample.x),absf(sample.y)))
	print("SFX bus peak ",peak)
	expect(peak>0 and peak<1.0,"vine bus signal")
	cues.clear()
	game.store.load_progress()
	expect(cues.is_empty(),"silent save replay")
	gesture(Vector2i(4,4),Vector2i.LEFT)
	while game.animating:
		await process_frame
	expect(cues==[&"paper_drag",&"paper_lift",&"paper_crease"],"no closing sound on release")
	cues.clear()
	for i in 4:
		game._undo()
	expect(cues==[&"paper_undo",&"paper_undo",&"paper_undo"],"only successful undo")
	gesture(Vector2i(1,3),Vector2i.DOWN)
	while game.animating:
		await process_frame
	cues.clear()
	gesture(Vector2i(2,4),Vector2i.RIGHT)
	while game.animating and game.board.vine.active.is_empty():
		await process_frame
	game.playback.cancel(game.board,game.session.state)
	await create_timer(0.65).timeout
	expect(cues==[&"paper_drag",&"paper_lift",&"paper_crease",&"plate_press"],"cancel stops remaining cues")
	for theme in ["forest","default","ocean","sky"]:
		game.levels[5].art = load("res://themes/"+theme+".tres")
		await open(5)
		gesture(Vector2i(0,2),Vector2i.UP)
		while game.animating:
			await process_frame
		cues.clear()
		gesture(Vector2i(1,0),Vector2i.RIGHT)
		while game.animating:
			await process_frame
		var expected := StringName("cut_"+("forest" if theme=="default" else theme))
		expect(cues==[&"paper_drag",&"paper_lift",expected,&"level_clear"],"theme "+theme)
		expect(expected in audio.cutter_streams and audio.cutter_streams[expected].resource_path.ends_with(str(expected)+".wav"),"asset "+theme)
	var fold := {"cuts":[Vector2i.ZERO,Vector2i.ONE],"transfer_from":Vector2i(-1,-1)}
	cues.clear()
	Feedback.play_feedback(audio,fold,0,0.75,0.7,"sky")
	expect(cues.is_empty(),"no early bite")
	Feedback.play_feedback(audio,fold,0.75,0.9,0.7,"sky")
	Feedback.play_feedback(audio,fold,0.9,1,0.7,"sky")
	expect(cues==[&"cut_sky"],"one bite for multiple cells")
	audio.cutter_streams.erase(&"cut_sky")
	cues.clear()
	Feedback.play_feedback(audio,fold,0,1,0.7,"sky")
	expect(cues==[&"cut"],"missing variant fallback")
	AudioServer.remove_bus_effect(bus,index)
	game.queue_free()
	await create_timer(0.55).timeout
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(path+suffix)
	print("SFX checks: ",checks," failures: ",failures)
	quit(int(failures>0))
