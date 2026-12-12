extends RefCounted

const Rules = preload("res://board/fold_rules.gd")
const Session = preload("res://board/session.gd")
const VERSION := 4

var path: String
var levels: Array


func _init(catalog: Array, save_path := "user://paper-fold-progress.json") -> void:
	levels = catalog
	path = save_path


func load_progress() -> Dictionary:
	var progress := _read(path)
	if progress.is_empty():
		progress = _read(path + ".bak")
	return progress


func save_progress(cleared: int, level: int, paper: int, session: Session) -> Error:
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var data := {"version": VERSION, "cleared": cleared, "level": level, "paper": paper,
		"moves": session.actions}
	file.store_string(JSON.stringify(data))
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK:
		return error
	if not _read(path).is_empty():
		error = DirAccess.rename_absolute(path, path + ".bak")
		if error != OK:
			return error
	return DirAccess.rename_absolute(temporary, path)


func _read(source: String) -> Dictionary:
	var file := FileAccess.open(source, FileAccess.READ)
	if file == null:
		return {}
	var parser := JSON.new()
	var parse_result := parser.parse(file.get_as_text())
	file.close()
	if parse_result != OK:
		return {}
	var decoded: Variant = parser.data
	if not decoded is Dictionary:
		return {}
	var version := _integer(decoded.get("version"), 1, VERSION)
	if version < 1:
		return {}
	var cleared := _integer(decoded.get("cleared"), 0, levels.size())
	var level := _integer(decoded.get("level"), 0, mini(cleared, levels.size() - 1))
	var paper := _integer(decoded.get("paper"), Rules.AUTO, Rules.ORANGE)
	if cleared < 0 or level < 0 or paper < Rules.AUTO or not decoded.get("moves") is Array:
		return {}
	var session := Session.new(levels[level])
	if paper != Rules.AUTO and (session.goals[0].is_empty() or session.goals[1].is_empty()):
		return {}
	if (version == 1 and level == 0) or (version < 3 and level in [1, 2, 3]):
		return {"cleared": cleared, "level": level, "paper": Rules.AUTO, "session": session,
			"layout_reset": not decoded.moves.is_empty()}
	for move: Variant in decoded.moves:
		if not move is Array or move.size() != (6 if session.state.has("scissors") else 5) or session.won():
			return {}
		var id := _integer(move[0], Rules.CYAN, Rules.ORANGE)
		var x := _integer(move[1], 0, session.state.size.x - 1)
		var y := _integer(move[2], 0, session.state.size.y - 1)
		var dx := _integer(move[3], -1, 1)
		var dy := _integer(move[4], -1, 1)
		if id < 0 or x < 0 or y < 0 or dx < -1 or dy < -1:
			return {}
		if not session.commit(session.preview(id, Vector2i(x, y), Vector2i(dx, dy))):
			return {}
		if move.size() == 6:
			var count := _integer(move[5], 0, maxi(session.state.size.x, session.state.size.y))
			if count < 0 or not session.replay_cut(count):
				return {}
	if session.won() and cleared <= level:
		return {}
	return {"cleared": cleared, "level": level, "paper": paper, "session": session}


func _integer(value: Variant, minimum: int, maximum: int) -> int:
	if (value is float or value is int) and value >= minimum and value <= maximum and value == int(value):
		return int(value)
	return -2
