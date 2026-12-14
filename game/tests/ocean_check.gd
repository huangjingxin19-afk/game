extends SceneTree

const Catalog = preload("res://levels/catalog.gd")
const Session = preload("res://board/session.gd")
const Rules = preload("res://board/fold_rules.gd")
const Store = preload("res://board/progress_store.gd")
const Hints = preload("res://board/hint_table.gd")
const Solver = preload("res://tests/hint_solver.gd")
# Independent reference routes for device order and replay.
const ROUTES := [
	"014U",
	"014U 150D 030L",
	"012R 022R 033L",
	"012R 022R 033L 144U 143U",
	"010D 024U 044L",
	"012R 021R",
	"011D 032D",
	"023R 031R 042L",
	"012R 032R 043L 044R",
	"114U 103R 050D 054U 044L",
]
var failures := 0


static func move_at(index: int, step: int) -> Dictionary:
	var move: String = ROUTES[index].split(" ")[step]
	return {"paper":int(move[0]), "cell":Vector2i(int(move[1]),int(move[2])),
		"direction":Rules.DIRECTIONS["UDLR".find(move[3])]}


func expect(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1


func check_scissor_hints(level: Dictionary) -> void:
	var table := Hints.new([level])
	var solver := Solver.new(level.state, level.goals)
	var entries := solver.solve()
	expect(table.available(0) and entries.has(Hints.state_key(level.state)), level.id + " baked hints")
	var initial := table.suggest(0, level.state, [])
	expect(initial.get("remaining", -1) == level.minimum, level.id + " minimum")
	# Also check branches outside the reference route, including dead ends.
	for state in solver._boards:
		var key := Hints.state_key(state)
		var h := table.suggest(0, state, [level.state])
		if not entries.has(key):
			expect(h.get("undo", 0) == 1, level.id + " undo to known state")
		elif Rules.matches(state, level.goals):
			expect(h.is_empty(), level.id + " solved")
		else:
			if not h.has("paper"):
				expect(false, level.id + " missing move")
				continue
			var fold := Rules.resolve_fold(state, h.paper, h.cell, h.direction)
			var next: Array = entries.get(Hints.state_key(fold.state), [-1])
			expect(fold.valid and h.remaining == entries[key][0] and next[0] == h.remaining - 1,
				level.id + " hint reduces distance")
	if level.id == "ocean_003":
		var split: Dictionary = Rules.resolve_fold(level.state, 0, Vector2i(1,2), Vector2i.RIGHT).state
		var move := table.suggest(0, split, [])
		if move.has("cell"):
			# The other row has the same color and crease but is a different piece.
			split.stacks[move.cell].append(1)
			expect(table._visible_start(split, 0, move.cell, move.direction) == move.cell,
				"hidden hint stays on the cut piece")


func _initialize() -> void:
	var levels := Catalog.all()
	var path := "user://ocean-test-%d.json" % OS.get_process_id()
	var store := Store.new(levels,path)
	var done := {}
	for i in 10:
		done[levels[i].id] = true
	var blocked := Session.new(levels[19])
	var wrong := blocked.preview(0,Vector2i(5,0),Vector2i.DOWN)
	expect(wrong.reason=="wave_blocked" and not blocked.commit(wrong) and blocked.history.is_empty(),"clear upstream first")
	for i in ROUTES.size():
		var level := levels[i+10]
		if level.state.has("scissors"):
			check_scissor_hints(level)
		expect(level.id=="ocean_%03d"%(i+1) and level.art.id=="ocean" and level.state.entry==Rules.NONE,"ocean catalog")
		expect(Catalog.unlocked(levels,done,i+10) and not Catalog.unlocked(levels,done,i+11),"unlock order")
		var session := Session.new(level)
		var waves := 0
		for j in level.minimum:
			var m := move_at(i,j)
			var before := session.state.duplicate(true)
			var fold := session.preview(m.paper,m.cell,m.direction)
			expect(before==session.state and fold.valid,level.id+" preview")
			if not session.commit(fold):
				expect(false,level.id+" commit")
				break
			if fold.has("wave"):
				waves += 1
				expect(fold.wave.distance==[1,2,2,2,1][i-5],level.id+" wave distance")
				if i==8:
					expect(fold.wave.cells.size()==2 and not fold.wave.cells.has(Vector2i(2,3)),"only upper sheet moves")
				if i==9:
					expect(fold.steps.map(func(s): return s.kind)==["fold","turn","wave","scissors"],"final combo order")
			if session.won():
				done[level.id] = true
			# Persist before consuming any animation, as on application interruption.
			expect(store.save_progress(done,i+10,-1,session)==OK,"save")
			var restored := store.load_progress()
			expect(restored.level==i+10 and restored.session.state==session.state and restored.session.take_steps().is_empty(),"exact replay")
			expect(restored.session.undo() and restored.session.state==before,"one undo restores whole action")
		expect(session.won() and session.history.size()==level.minimum,level.id+" complete")
		expect(waves==int(i>=5),level.id+" one trigger")
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(path+suffix)
	print("Ocean failures: ",failures)
	quit(int(failures>0))
