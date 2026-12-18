extends SceneTree

const Catalog = preload("res://levels/catalog.gd")
const Session = preload("res://board/session.gd")
const Rules = preload("res://board/fold_rules.gd")
const Store = preload("res://board/progress_store.gd")
const Hints = preload("res://board/hint_table.gd")
const Solver = preload("res://tests/hint_solver.gd")
const Seams = preload("res://presentation/scissor_motion.gd")
# Independent reference routes for device order and replay.
const ROUTES := [
	"024U 043U",
	"012D 143U 141L 013R",
	"022R 032R 043L",
	"012R 021D 032R 144L 134L",
	"011R 030D 021R 041L",
	"003U 012R 021U",
	"023U 011D 033U 052L",
	"003R 023R 031R 042L",
	"022R 250R 053L 042R 054R 173D",
	"101D 103D 011R 124D 044L 054D",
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


func check_hints(level: Dictionary) -> void:
	var table := Hints.new([level])
	var solver := Solver.new(level.state, level.goals)
	var entries := solver.solve()
	expect(table.available(0) and entries.has(Hints.state_key(level.state)), level.id + " baked hints")
	expect(entries[Hints.state_key(level.state)][0]==level.minimum,level.id+" solved minimum")
	var initial := table.suggest(0, level.state, [])
	expect(initial.get("remaining", -1) == level.minimum, level.id + " minimum")
	# Also check branches outside the reference route, including dead ends.
	for state in solver._boards:
		var key := Hints.state_key(state)
		if state.get("turntable",{}).get("eject",false):
			var area := Rect2i(state.turntable.pivot-Vector2i.ONE,Vector2i(2,2))
			for cell in state.stacks:
				expect(not area.has_point(cell), "no paper left in ejecting vortex")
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


func check_devices(level: Dictionary) -> void:
	if level.id=="ocean_009":
		var solo: Dictionary = level.state.duplicate(true)
		for cell in solo.stacks.keys():
			solo.stacks[cell].erase(2)
			if solo.stacks[cell].is_empty():
				solo.stacks.erase(cell)
		solo.links = Rules.Paper.initial_links(solo.stacks)
		expect(not Solver.new(solo,level.goals).solve().has(Hints.state_key(solo)),"19 requires violet relay")
	for device in ["turntable", "wave", "scissors", "wall_edges"]:
		var state: Dictionary = level.state.duplicate(true)
		if not state.has(device) or state[device].is_empty():
			continue
		state.erase(device)
		if device == "wall_edges" and level.id == "ocean_004":
			var m := move_at(3,3)
			var first := Rules.resolve_fold(state,m.paper,m.cell,m.direction)
			expect(first.valid and first.cut_count==1,"unprotected orange sail is cut")
		var entries := Solver.new(state,level.goals).solve()
		expect(not entries.has(Hints.state_key(state)),level.id+" requires "+device)



# Include off-solution states. A fresh gap on this board must coincide with a bite.
func check_all_tide_cuts(initial: Dictionary) -> void:
	var queue := [initial]
	var seen := {Hints.state_key(initial):true}
	var i := 0
	while i < queue.size():
		var state: Dictionary = queue[i]
		i += 1
		for cell in state.stacks:
			for direction in Rules.DIRECTIONS:
				var fold := Rules.resolve_fold(state,0,cell,direction)
				if not fold.valid:
					continue
				var key := Hints.state_key(fold.state)
				if not seen.has(key):
					seen[key] = true
					queue.append(fold.state)
				if fold.cut_count == 0:
					continue
				var cut: Dictionary = fold.steps.back()
				var bites := {}
				for bite in cut.bites:
					bites[bite.bond] = true
				for a in cut.state.stacks:
					for d in [Vector2i.RIGHT,Vector2i.DOWN]:
						var b: Vector2i = a+d
						var bond := Rules.Paper.edge(a,b)
						if cut.state.stacks.has(b) and not bites.has(bond) and not Seams.separated(cut.before.links[0],bond):
							expect(not Seams.separated(cut.state.links[0],bond),"18 unexpected gap "+str(bond))


func check_wave_seams(level: Dictionary) -> void:
	var session := Session.new(level)
	var ride := session.preview(0, Vector2i(4,3), Vector2i.LEFT)
	expect(ride.valid and ride.has("wave") and ride.wave.distance == 1 and ride.cut_count == 0, "18 notch rides without a cut")
	var bond := Rules.Paper.edge(Vector2i(2,3),Vector2i(3,3))
	var links: Dictionary = ride.state.links[0]
	expect(links.get(bond,false) and not Seams.separated(links,bond), "18 touching notch still moves together")
	expect(Seams.cut_notice(ride.steps).is_empty(), "18 no cut notice for wave alone")
	var split := session.preview(0, Vector2i(1,3), Vector2i.RIGHT)
	expect(split.valid and split.has("wave") and split.cut_count == 3, "18 wave reaches crab")
	var fold: Dictionary = split.steps[0].state
	var wave: Dictionary = split.steps[1].state
	var bottom := Vector4i(3,2,4,2)
	expect(fold.links[0].get(Vector4i(3,4,4,4),false), "18 folded flap fills the notch")
	expect(wave.links[0].get(bottom,false) and split.state.links[0].get(bottom,false),
		"18 bottom seam survives both wave and crab")
	for y in [1,2]:
		var row := Rules.Paper.component(split.state.links[0],Vector2i(2,y))
		expect(row.size()==3 and row.has(Vector2i(3,y)) and row.has(Vector2i(4,y)),
			"18 exactly one three-cell piece per row")
	expect(session.commit(split),"18 commit wave and cut")
	var corner := session.preview(0,Vector2i(4,2),Vector2i.LEFT)
	expect(corner.valid and corner.state.stacks.size()==5 and corner.state.stacks.has(Vector2i(4,1)),
		"18 right corner folds with lower row, leaves upper intact")
	expect(session.undo() and session.state==level.state,"18 undo wave and cut")
	expect(session.replay(0,Vector2i(1,3),Vector2i.RIGHT,3) and session.state==split.state,
		"18 replay restores both three-cell pieces")
	expect("螃蟹" in Seams.cut_notice(split.steps), "18 wave explains actual separation")


# Recreate the old breakwater opening. The top fold and a remote orange
# fold used to cut both stationary cyan bonds.
func check_crab_trigger(level: Dictionary) -> void:
	var state := Rules.new_state(Vector2i(6,6),
		[Vector2i(2,0),Vector2i(2,1),Vector2i(2,2),Vector2i(2,3),
		Vector2i(3,0),Vector2i(3,1),Vector2i(3,2),Vector2i(3,3),Vector2i(4,0),Vector2i(4,1)],
		[Vector2i(2,4),Vector2i(3,4),Vector2i(3,5)])
	state = Rules.Scissors.configure(state,Vector2i(3,2),Vector2i.DOWN)
	state.scissors = level.state.scissors.duplicate()
	state.wall_edges = level.state.wall_edges.duplicate()
	expect(not Rules.Scissors.entry(state).is_empty(),"old board already spans the sensor")
	var top := Rules.resolve_fold(state,0,Vector2i(2,0),Vector2i.DOWN)
	var other := Rules.resolve_fold(state,1,Vector2i(2,4),Vector2i.DOWN)
	expect(top.valid and top.cut_count==0,"same sheet, unchanged crossing")
	expect(other.valid and other.cut_count==0,"another sheet cannot wake a stationary crossing")
	var safe := Rules.resolve_fold(level.state,1,Vector2i(4,4),Vector2i.LEFT)
	expect(safe.valid and safe.cut_count==0,"reef shields new orange crossing")


func _initialize() -> void:
	var levels := Catalog.all()
	check_crab_trigger(levels[13])
	check_wave_seams(levels[17])
	check_all_tide_cuts(levels[17].state)
	var path := "user://ocean-test-%d.json" % OS.get_process_id()
	var store := Store.new(levels,path)
	var done := {}
	for i in 10:
		done[levels[i].id] = true
	var legacy := FileAccess.open(path,FileAccess.WRITE)
	legacy.store_string(JSON.stringify({"version":6, "completed_levels":done.keys(),
		"current_level_id":"ocean_001", "layout_revision":2, "moves":[[0,1,4,0,-1]],
		"paper":0, "read_guides":["vortex"]}))
	legacy.close()
	var loaded := store.load_progress()
	expect(loaded.layout_reset and loaded.level==10 and loaded.completed==done
		and loaded.read_guides.has("vortex") and loaded.session.history.is_empty(),"old ocean layout")
	var prior := done.duplicate()
	prior[levels[10].id] = true
	legacy = FileAccess.open(path,FileAccess.WRITE)
	legacy.store_string(JSON.stringify({"version":6,"completed_levels":prior.keys(),
		"current_level_id":"ocean_002","layout_revision":3,"moves":[[0,0,4,1,0]],
		"paper":0,"read_guides":["vortex"]}))
	legacy.close()
	loaded = store.load_progress()
	expect(loaded.layout_reset and loaded.level==11 and loaded.completed==prior
		and loaded.read_guides.has("vortex") and loaded.session.history.is_empty(),"12 migrate old pool")
	for index in [12,13,18]:
		var cleared := {}
		for n in index:
			cleared[levels[n].id] = true
		legacy = FileAccess.open(path,FileAccess.WRITE)
		legacy.store_string(JSON.stringify({"version":6,"completed_levels":cleared.keys(),
			"current_level_id":levels[index].id,"layout_revision":4 if index==18 else 2,
			"moves":[[0,1,2,1,0,1]],"paper":0,"read_guides":["split"]}))
		legacy.close()
		loaded = store.load_progress()
		expect(loaded.layout_reset and loaded.level==index and loaded.session.history.is_empty()
			and loaded.completed==cleared and loaded.read_guides.has("split"),"migrate "+levels[index].id)
	var alternate := Session.new(levels[10])
	var trim := alternate.preview(0,Vector2i(3,4),Vector2i.LEFT)
	expect(not trim.has("turn") and alternate.commit(trim),"11 trim before entering")
	var launch := alternate.preview(0,Vector2i(1,4),Vector2i.UP)
	expect(launch.has("turn") and alternate.commit(launch) and alternate.won(),"11 eject directly onto goals")
	var launch_session := Session.new(levels[19])
	var before_launch_session := launch_session.state.duplicate(true)
	var wave_chain := launch_session.preview(0,Vector2i(1,1),Vector2i.RIGHT)
	expect(wave_chain.valid and wave_chain.steps.map(func(step):return step.kind)==["fold","turn","wave","turn","scissors"],
		"20 wave delivers orange to the vortex before cutting")
	expect(wave_chain.wave_turn.shift==Vector2i(0,2) and wave_chain.wave_turn.cargo[Vector2i(2,2)]==[1]
		and wave_chain.wave_turn.landed==wave_chain.steps[2].state,"20 launch uses incoming wave direction")
	expect(wave_chain.state.wave.cell in wave_chain.state.stacks,"20 ejection covers the wave without reactivating it")
	expect(launch_session.commit(wave_chain) and launch_session.history.size()==1,"20 single action")
	var unlocked := {}
	for n in 19:
		unlocked[levels[n].id] = true
	expect(store.save_progress(unlocked,19,-1,launch_session)==OK,"save wave relay")
	var replayed := store.load_progress()
	expect(replayed.level==19 and replayed.session.state==wave_chain.state and replayed.session.take_steps().is_empty(),"20 replay entire relay silently")
	var advice := Hints.new([levels[19]]).suggest(0,replayed.session.state,replayed.session.history)
	expect(advice.get("undo")==1,"20 unsolvable opening suggests one undo")
	expect(replayed.session.undo() and replayed.session.state==before_launch_session,"20 undo entire relay")
	for i in ROUTES.size():
		var level := levels[i+10]
		if level.state.has("scissors"):
			expect(level.state.scissors.get("new_crossing_only",false) and Rules.Scissors.entry(level.state).is_empty(),level.id+" clear starting sensor")
		check_hints(level)
		check_devices(level)
		expect(level.id=="ocean_%03d"%(i+1) and level.art.id=="ocean" and level.state.entry==Rules.NONE,"ocean catalog")
		expect(Catalog.unlocked(levels,done,i+10) and not Catalog.unlocked(levels,done,i+11),"unlock order")
		var session := Session.new(level)
		var waves := 0
		var turns := []
		expect(ROUTES[i].split(" ").size()==level.minimum,level.id+" reference length")
		for j in level.minimum:
			var m := move_at(i,j)
			var before := session.state.duplicate(true)
			var fold := session.preview(m.paper,m.cell,m.direction)
			expect(before==session.state and fold.valid,level.id+" preview")
			if not session.commit(fold):
				expect(false,level.id+" commit")
				break
			if fold.has("turn"):
				turns.append(m.paper)
			if i==4:
				if j==0:
					expect(session.state.cut_edges[0].has(Vector4i(4,0,4,1)) and not before.has("cut_edges"),
						"15 mark the actual bite without mutating history")
					expect(fold.has("turn") and fold.turn.shift==Vector2i(0,-2) and fold.cut_count==1,
						"15 counterclockwise launch opens one seam")
				if j==1:
					expect(fold.moves.size()==2 and session.state.stacks.has(Vector2i(1,0)),
						"15 only right flap moves")
				if j==2:
					expect(fold.cut_count==1 and Rules.Paper.component(session.state.links[0],Vector2i(4,0)).size()==1,
						"15 second cut separates tip")
			if i==3 and j in [0,1]:
				var state := session.state
				var cells: Array = state.stacks.keys().filter(func(c): return 0 in state.stacks[c])
				var connected: bool = Rules.Paper.component(state.links[0],cells[0]).size()==cells.size()
				expect(fold.steps.back().kind=="scissors" and connected==(j==0),"partial cut then separation")
				expect(("还连" in Seams.cut_notice(fold.steps)) == connected, "14 partial cut feedback")
				expect(state.links[1]==before.links[1],"reef protects orange")
			if fold.has("wave"):
				waves += 1
				expect(fold.wave.distance==[1,2,2,2,1][i-5],level.id+" wave distance")
				if i==8:
					expect(fold.wave.groups.size()==3 and fold.wave.moves.size()==6,"three sails ride the same wave")
					expect(fold.wave.cells.size()==2 and not fold.wave.cells.has(Vector2i(3,3)),"only upper sheet moves")
					var relay: Array = fold.wave.groups.filter(func(g): return g.paper==1 and not g.direct and g.start==1 and g.distance==1)
					expect(relay.size()==1,"purple hands the last tick to orange")
				if i==9:
					expect(fold.wave.groups.map(func(g): return g.distance).has(2) and fold.wave.groups.size()==2,"orange moves two cells while cyan moves one")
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
		if i==1:
			expect(turns==[1,0],"eject orange up and cyan down")
		session.restart()
		expect(session.state==level.state and session.history.is_empty(),level.id+" restart")
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(path+suffix)
	print("Ocean failures: ",failures)
	quit(int(failures>0))
