extends RefCounted
const Session = preload("res://board/session.gd")
var path := "user://paper-fold-challenges.json"
var records := {}

func _read(source: String) -> Dictionary:
	if not FileAccess.file_exists(source):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(source))!=OK:
		return {}
	var data = json.data
	if data is Dictionary and data.get("version")==1 and data.get("levels") is Dictionary:
		return data
	return {}

func restore() -> void:
	var data := _read(path)
	if data.is_empty():
		data = _read(path+".bak")
	records = data.get("levels",{})

func record(level: Dictionary) -> Dictionary:
	var r = records.get(level.id,{})
	if not r is Dictionary or not r.get("won",false) is bool or not _integer(r.get("best",0)) or r.get("best",0)<0:
		return {}
	if r.get("revision") != level.layout_revision:
		return {"won": r.get("won")==true}
	return r

func resume(level: Dictionary) -> Dictionary:
	var r := record(level)
	var session := Session.new(level)
	var moves = r.get("moves",[])
	if moves is Array:
		for action in moves:
			if not action is Array or action.size()!=(6 if session.state.has("scissors") else 5) or not action.all(_integer):
				session.restart()
				break
			var cell := Vector2i(action[1],action[2])
			var direction := Vector2i(action[3],action[4])
			if not r.get("branch_folds", false) and session.legacy_fold_changed(int(action[0]),cell,direction):
				return {"session":session, "paper":-1}
			var fold := session.preview(int(action[0]),cell,direction)
			if not fold.valid or fold.get("cut_count",-1)!=(action[5] if action.size()==6 else -1) or not session.commit(fold) or session.won():
				session.restart()
				break
			session.take_steps()
	var selected = r.get("paper",-1)
	return {"session":session,"paper":int(selected) if _integer(selected) and int(selected) in range(4) else -1}

func _integer(value: Variant) -> bool:
	return (value is float or value is int) and value == int(value)

func save(level: Dictionary, session: Session, paper: int) -> Error:
	var r := record(level)
	var best := int(r.get("best",0))
	if session.won() and (best<=0 or session.actions.size()<best):
		best = session.actions.size()
	records[level.id] = {"revision":level.layout_revision, "won":session.won() or r.get("won",false),
		"best":best, "moves":[] if session.won() else session.actions.duplicate(true), "paper":paper}
	if session.state.has("scissors"):
		records[level.id].branch_folds = true
	var file := FileAccess.open(path+".tmp", FileAccess.WRITE)
	if not file:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify({"version":1,"levels":records}))
	file.flush()
	var err := file.get_error()
	file.close()
	if err!=OK:
		return err
	if not _read(path).is_empty():
		err = DirAccess.rename_absolute(path,path+".bak")
		if err!=OK:
			return err
	return DirAccess.rename_absolute(path+".tmp",path)

func clear() -> Error:
	for suffix in [".tmp",".bak",""]:
		if FileAccess.file_exists(path+suffix):
			var err := DirAccess.remove_absolute(path+suffix)
			if err!=OK:
				return err
	records.clear()
	return OK
