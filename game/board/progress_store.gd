extends RefCounted

const Rules = preload("res://board/fold_rules.gd")
const Session = preload("res://board/session.gd")
const Catalog = preload("res://levels/catalog.gd")
const VERSION := 6
# Frozen v1-v4 positions, independent of the current chapter order.
const LEGACY_IDS := ["level_001", "level_002", "level_003", "level_004", "level_005"]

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


# Keep preferences separate. Remove fallback files before the active save so
# loading after a reset cannot bring back an earlier board.
func clear_progress() -> Error:
	for suffix in [".tmp", ".bak", ".atlas.cfg", ""]:
		var file := path + str(suffix)
		if FileAccess.file_exists(file):
			var error := DirAccess.remove_absolute(file)
			if error != OK:
				return error
	return OK


func save_progress(completed: Dictionary, level: int, paper: int, session: Session,
		read_guides: Array = []) -> Error:
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var data := {"version": VERSION, "completed_levels": completed.keys(),
		"current_level_id": levels[level].id, "layout_revision": levels[level].layout_revision, "paper": paper,
		"moves": session.actions, "read_guides": read_guides}
	if session.state.has("scissors"):
		data.branch_folds = true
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
	var completed := {}
	var id := ""
	var revision := 1
	var reset_layout := false
	if version < 5:
		var cleared := _integer(decoded.get("cleared"), 0, LEGACY_IDS.size())
		var old_index := _integer(decoded.get("level"), 0, mini(cleared, LEGACY_IDS.size()-1))
		if old_index < 0 or cleared < 0:
			return {}
		id = LEGACY_IDS[old_index]
		for i in cleared:
			if Catalog.index_of(levels, LEGACY_IDS[i]) >= 0:
				completed[LEGACY_IDS[i]] = true
		reset_layout = (version == 1 and old_index == 0) or (version < 3 and old_index in [1, 2, 3])
	else:
		if not decoded.get("completed_levels") is Array or not decoded.get("current_level_id") is String:
			return {}
		id = decoded.current_level_id
		revision = _integer(decoded.get("layout_revision"), 1, 1000000)
		if revision < 1:
			return {}
		for done in decoded.completed_levels:
			if not done is String:
				return {}
			if Catalog.index_of(levels, done) >= 0:
				completed[done] = true
	var paper := _integer(decoded.get("paper"), Rules.AUTO, Rules.LABELS.size()-1)
	if paper < Rules.AUTO or not decoded.get("moves") is Array or levels.is_empty():
		return {}
	var level := Catalog.index_of(levels, id)
	# A newly inserted prerequisite may now precede the unfinished board.
	var relocated := not Catalog.unlocked(levels, completed, level)
	if relocated:
		level = 0
		for i in levels.size():
			if not completed.has(levels[i].id):
				level = i
				break
	var session := Session.new(levels[level])
	var read_guides := {}
	if decoded.get("read_guides") is Array:
		for guide in decoded.read_guides:
			if guide is String and not guide.is_empty():
				read_guides[guide] = true
	var result := {"completed": completed, "level": level, "paper": paper, "session": session,
		"read_guides": read_guides}
	if relocated or reset_layout or revision != levels[level].layout_revision:
		result.paper = Rules.AUTO
		result.layout_reset = relocated or not decoded.moves.is_empty()
		return result
	if paper != Rules.AUTO and not _has_paper(session.state,paper):
		return {}
	for move: Variant in decoded.moves:
		if not move is Array or move.size() != (6 if session.state.has("scissors") else 5) or session.won():
			return {}
		var color := _integer(move[0], Rules.CYAN, Rules.LABELS.size()-1)
		var x := _integer(move[1], 0, session.state.size.x - 1)
		var y := _integer(move[2], 0, session.state.size.y - 1)
		var dx := _integer(move[3], -1, 1)
		var dy := _integer(move[4], -1, 1)
		if color < 0 or x < 0 or y < 0 or dx < -1 or dy < -1:
			return {}
		# v5 and earlier may contain a stroke interrupted mid-animation.
		# v6 stores the complete count on commit; imported prefixes stay exact.
		var count := -1
		if move.size() == 6:
			count = _integer(move[5], 0, maxi(session.state.size.x, session.state.size.y))
			if count < 0:
				return {}
		if not decoded.get("branch_folds", false) and session.legacy_fold_changed(color, Vector2i(x,y), Vector2i(dx,dy)):
			result.paper = Rules.AUTO
			return result
		if not session.replay(color, Vector2i(x,y), Vector2i(dx,dy), count):
			return {}
	if session.won() and not completed.has(id):
		return {}
	return result


func _has_paper(state: Dictionary, paper: int) -> bool:
	for stack in state.stacks.values():
		if paper in stack:
			return true
	return false


func _integer(value: Variant, minimum: int, maximum: int) -> int:
	if (value is float or value is int) and value >= minimum and value <= maximum and value == int(value):
		return int(value)
	return -2
