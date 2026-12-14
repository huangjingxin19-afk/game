extends SceneTree

const Catalog = preload("res://levels/catalog.gd")
const Session = preload("res://board/session.gd")
const Rules = preload("res://board/fold_rules.gd")
const Store = preload("res://board/progress_store.gd")
# Each move records sheet, column, row, direction. Scissor routes are not player hints.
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
