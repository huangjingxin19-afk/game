extends SceneTree
## Real 7x6 fold fixtures, with no campaign, save or capture dependencies.
const Rules = preload("res://board/fold_rules.gd")
const Session = preload("res://board/session.gd")
const Board = preload("res://presentation/board_view.gd")
const Feedback = preload("res://presentation/board_feedback.gd")
const Audio = preload("res://presentation/game_audio.gd")
const SKY = preload("res://themes/sky.tres")
const GRID := Vector2i(7,6)
const ENTRY := Vector2i(3,3)
const EXIT := Vector2i(5,1)
const START := Vector2i(2,3)
const ON_PAPER := Vector2i(3,2)
var checks := 0
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		push_error(label)
		failures += 1


func fixed(cutter := Rules.NONE) -> Session:
	var cells := [Vector2i(1,3),START,Vector2i(1,4),Vector2i(2,4),Vector2i(3,4)]
	var state := Rules.new_state(GRID,cells,[],cutter,Rules.FIXED_PORTAL,ENTRY,EXIT)
	return Session.new({"state":state,"goals":[[EXIT],[]]})


func check_fixed() -> void:
	var s := fixed()
	var fold := s.preview(Rules.CYAN,START,Vector2i.RIGHT)
	expect(fold.valid and fold.transfer_from == ENTRY and fold.transfer_to == EXIT,"fixed route")
	expect(s.commit(fold) and s.state.entry == ENTRY and s.state.exit == EXIT,"fixed endpoints stay")
	expect(s.state.stacks == {EXIT:[0],Vector2i(4,3):[0],Vector2i(4,4):[0],Vector2i(3,4):[0]},
		"only the cell landing at the entry moves to the exit")
	expect(s.undo() and s.state == s.initial,"undo fixed transfer")
	s = fixed(ENTRY)
	fold = s.preview(Rules.CYAN,START,Vector2i.RIGHT)
	expect(fold.cuts == [ENTRY] and fold.transfer_from == Rules.NONE and s.commit(fold)
		and not s.state.stacks.has(EXIT),"cut takes priority over transfer")


func check_carrier(owner: int) -> void:
	var papers := [[],[]]
	var guest := 1-owner
	papers[owner] = [ON_PAPER,Vector2i(4,2),Vector2i(4,3)]
	papers[guest] = [START,Vector2i(2,4),Vector2i(3,4)]
	var state := Rules.new_state(GRID,papers[0],papers[1],Rules.NONE,owner,ON_PAPER,EXIT)
	var s := Session.new({"state":state,"goals":[[],[]]})
	var move := s.preview(owner,ON_PAPER,Vector2i.DOWN)
	expect(move.transfer_from == Rules.NONE and s.commit(move) and s.state.entry == ENTRY
		and s.state.exit == EXIT and not s.state.stacks.has(EXIT),"owner carries gate %d" % owner)
	var moved := s.state.duplicate(true)
	var send := s.preview(guest,START,Vector2i.RIGHT)
	expect(send.transfer_from == ENTRY and send.transfer_to == EXIT and s.commit(send)
		and s.state.stacks.get(ENTRY) == [owner] and s.state.stacks.get(EXIT) == [guest],
		"other paper transfers through the new entry %d" % owner)
	expect(s.undo() and s.state == moved and s.undo() and s.state == state,"undo both folds %d" % owner)
	state.cutter = ENTRY
	s = Session.new({"state":state,"goals":[[],[]]})
	expect(s.commit(s.preview(owner,ON_PAPER,Vector2i.DOWN)) and s.state.entry == Rules.NONE
		and s.state.exit == EXIT and s.undo() and s.state.entry == ON_PAPER,"cut and restore carrier %d" % owner)


func check_pinwheel() -> void:
	var cyan := [ON_PAPER,Vector2i(4,2),ENTRY]
	var orange := [Vector2i(0,3),Vector2i(0,4),Vector2i(1,4)]
	var state := Rules.new_state(GRID,cyan,orange,Rules.NONE,Rules.CYAN,ON_PAPER,EXIT)
	var plate := Vector2i(1,3)
	expect(Rules.Turntable.configure(state,Vector2i(4,3),plate,true),"configure pinwheel")
	var s := Session.new({"state":state,"goals":[[],[]]})
	for action in [[Vector2i(0,3),Vector2i.RIGHT,Vector2i(5,2)],[plate,Vector2i.DOWN,Vector2i(5,4)]]:
		var turn := s.preview(Rules.ORANGE,action[0],action[1])
		expect(turn.has("turn") and turn.turn.carries and turn.transfer_from == Rules.NONE
			and s.commit(turn) and s.state.entry == action[2] and s.state.exit == EXIT
			and s.state.stacks.get(action[2]) == [Rules.CYAN],"pinwheel carries gate to %s" % action[2])
	expect(s.undo() and s.state.entry == Vector2i(5,2) and s.undo() and s.state == state,"undo pinwheel")


func check_feedback() -> void:
	var board := Board.new()
	var audio := Audio.new()
	root.add_child(audio)
	var cues: Array[StringName] = []
	audio.cue_played.connect(func(cue: StringName): cues.append(cue))
	var s := fixed()
	var fold := s.preview(Rules.CYAN,START,Vector2i.RIGHT)
	fold.paper = Rules.CYAN
	fold.new_matches = Feedback.new_matches(s.state,fold,s.goals)
	for art in [SKY,preload("res://themes/ocean.tres"),preload("res://themes/forest.tres")]:
		board.apply_art(art)
		var art_prefix := "portal_sky_" if art == SKY else "portal_"
		var skins := {"fixed":board.portal.fixed, "moving":board.portal.moving, "exit":board.portal.exit_texture}
		for kind in skins:
			expect(skins[kind].resource_path.get_file() == art_prefix + kind + ".png",
				"texture after theme switch %s %s" % [art.id,kind])
		board.configure_fold_timing(fold)
		var landing := board.animation_landing
		expect(is_equal_approx(landing*board.animation_duration,0.322),"landing "+art.id)
		expect(is_equal_approx(board.animation_duration,0.782 if art == SKY else 0.46),"duration "+art.id)
		var departure := lerpf(landing,1.0,0.33) if art == SKY else 0.77
		var arrival := lerpf(landing,1.0,0.84)
		cues.clear()
		Feedback.play_feedback(audio,fold,0.0,departure-0.0001,landing,art.id)
		expect(cues == [&"settle"],"only landing before portal "+art.id)
		Feedback.play_feedback(audio,fold,departure-0.0001,departure,landing,art.id)
		expect(cues == [&"settle",&"portal"],"portal cue "+art.id)
		Feedback.play_feedback(audio,fold,departure,arrival-0.0001,landing,art.id)
		expect(cues == [&"settle",&"portal"],"no early match "+art.id)
		Feedback.play_feedback(audio,fold,arrival-0.0001,arrival,landing,art.id)
		Feedback.play_feedback(audio,fold,arrival,1.0,landing,art.id)
		var expected := [&"settle",&"portal",&"portal_exit",&"goal"] if art == SKY else [&"settle",&"portal",&"goal"]
		expect(cues == expected,"one arrival cue "+art.id)
	await create_timer(0.1,true,false,true).timeout
	audio.free()
	board.free()


func run() -> void:
	check_fixed()
	check_carrier(Rules.CYAN)
	check_carrier(Rules.ORANGE)
	check_pinwheel()
	await check_feedback()
	# Give the audio server time to retire the stopped WAV playbacks.
	await create_timer(0.25,true,false,true).timeout
	print("Sky portal checks: %d, failures: %d" % [checks,failures])
	quit(int(failures != 0))
