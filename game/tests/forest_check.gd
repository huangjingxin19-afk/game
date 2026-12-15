extends SceneTree

const Catalog = preload("res://levels/catalog.gd")
const Rules = preload("res://board/fold_rules.gd")
const Solver = preload("res://tests/hint_solver.gd")
const Hints = preload("res://board/hint_table.gd")
const Store = preload("res://board/progress_store.gd")
const Session = preload("res://board/session.gd")
var failures := 0
var shortest := {}

func expect(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1


func inspect_layout(level: Dictionary, mode: String) -> int:
	var state: Dictionary = level.state.duplicate(true)
	match mode:
		"no_clip": state.cutter = Rules.NONE
		"locked": state.erase("plates")
		"open": state.wall_edges.clear()
		"bridge": state.erase("holes")
	var solver := Solver.new(state,level.goals)
	var entries := solver.solve()
	var key := Hints.state_key(state)
	var n := int(entries.get(key,[-1])[0])
	if mode == "main":
		var baked := Hints.new([level])
		expect(baked.levels[0]==JSON.parse_string(JSON.stringify(entries)),level.id+" hint coverage")
		for node in solver._boards:
			var node_key := Hints.state_key(node)
			if not entries.has(node_key):
				continue
			if entries[node_key][0]==0:
				continue
			var action := baked.suggest(0,node,[])
			var move := Rules.resolve_fold(node,action.paper,action.cell,action.direction)
			expect(move.valid and entries[Hints.state_key(move.state)][0]==action.remaining-1,level.id+" dynamic hint")
	var paths := {}
	for target in solver._reverse:
		if entries[target][0] == 0:
			paths[target] = 1
		for e in solver._incoming.get(target,[]):
			if entries[e.source][0] == entries[target][0]+1:
				paths[e.source] = paths.get(e.source,0)+paths[target]
	shortest[mode] = paths.get(key,0)
	print(level.id," ",mode," min=",n," shortest=",paths.get(key,0)," solvable=",entries.size(),"/",solver._boards.size())
	return n


func plate_checks(levels: Array) -> void:
	var trapped := Session.new(levels[0])
	expect(trapped.commit(trapped.preview(0,Vector2i(2,1),Vector2i.LEFT)),"wrong fold allowed")
	var correction := Hints.new(levels).suggest(0,trapped.state,trapped.history)
	expect(correction.get("undo",0)==1 and trapped.undo(),"recover by undo")
	var s := Session.new(levels[7])
	var key := Hints.state_key(s.state)
	var locked := s.preview(0,Vector2i(1,2),Vector2i.RIGHT)
	expect(not locked.valid and locked.reason=="wall","closed log blocks")
	expect(s.commit(s.preview(3,Vector2i(1,3),Vector2i.DOWN)) and not s.state.plates[0].open,"align yellow before opening")
	var unlock := s.preview(3,Vector2i(2,4),Vector2i.RIGHT)
	expect(unlock.steps.back().kind=="vine" and not s.state.plates[0].open,"preview isolation")
	expect(s.commit(unlock) and s.state.plates[0].open,"plate pressed")
	expect(s.commit(s.preview(3,Vector2i(4,4),Vector2i.LEFT)) and not s.state.stacks.has(Vector2i(4,4)) and s.state.plates[0].open,"release keeps gate open")
	var completed := {}
	for i in 7:
		completed[levels[i].id] = true
	var path := "user://forest-%d.json" % Time.get_ticks_usec()
	var store := Store.new(levels,path)
	expect(store.save_progress(completed,7,3,s)==OK,"save yellow")
	var loaded := store.load_progress()
	expect(loaded.paper==3 and loaded.session.state==s.state,"replay plate")
	expect(s.undo() and s.undo() and s.undo() and Hints.state_key(s.state)==key,"undo restores gate")
	s.restart()
	expect(not s.state.plates[0].open,"restart")
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify({"current_level_id":"forest_008","version":6,"completed_levels":completed.keys(),"layout_revision":1,"moves":[[3,2,4,1,0]],"paper":3,"read_guides":["vine"]}))
	file.close()
	loaded = store.load_progress()
	expect(loaded.layout_reset and loaded.level==7 and loaded.session.history.is_empty()
		and loaded.completed==completed and loaded.read_guides.has("vine"),"reset only the outdated board")
	file = FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify({"current_level_id":"level_004","version":6,"completed_levels":["level_001"],"layout_revision":1,"moves":[],"paper":-1}))
	file.close()
	loaded = store.load_progress()
	expect(loaded.level==0 and loaded.completed.is_empty() and loaded.session.state==levels[0].state,"retire old chapter")
	for suffix in ["",".bak"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(path+suffix)


func _initialize() -> void:
	var levels := Catalog.from_chapters([preload("res://levels/forest/chapter.tres")])
	expect(levels.size()==10,"chapter size")
	for i in levels.size():
		var item: Dictionary = levels[i]
		expect(item.id=="forest_%03d"%(i+1) and item.chapter_id=="forest" and item.art.id=="forest","forest only")
	plate_checks(levels)
	var hints := Hints.new(levels)
	for i in levels.size():
		var level: Dictionary = levels[i]
		expect(inspect_layout(level,"main")==level.minimum,level.id+" minimum")
		if i in [5,6,8,9]:
			expect(inspect_layout(level,"no_clip")==-1,level.id+" cutter bypass")
		if i >= 7:
			expect(inspect_layout(level,"locked")==-1,level.id+" gate bypass")
		if i==3:
			inspect_layout(level,"open")
			expect(shortest.open > shortest.main,"log limits routes")
		if i==4:
			inspect_layout(level,"bridge")
			expect(shortest.bridge > shortest.main,"bridge limits routes")
		if i==8:
			var alternative := level.duplicate(true)
			alternative.state.wall_edges.erase(Vector4i(5,3,5,4))
			inspect_layout(alternative,"without fixed wall")
			expect(shortest["without fixed wall"] > shortest.main,"fixed wall limits routes")
		var s := Session.new(level)
		for j in level.minimum:
			var h := hints.suggest(i,s.state,s.history)
			if not h.has("cell"):
				expect(false,"no hint")
				break
			var f := s.preview(h.paper,h.cell,h.direction)
			var prior := s.state
			expect(s.commit(f),"commit")
			expect(s.undo() and prior==s.state,"exact undo")
			expect(s.commit(s.preview(h.paper,h.cell,h.direction)),"redo by gesture")
		expect(s.won(),"finish "+level.id)
	print("Forest failures ",failures)
	quit(1 if failures else 0)
