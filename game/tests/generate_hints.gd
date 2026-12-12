extends SceneTree

const Catalog = preload("res://levels/catalog.gd")
const HintTable = preload("res://board/hint_table.gd")
const HintSolver = preload("res://tests/hint_solver.gd")


func _initialize() -> void:
	var requested := OS.get_cmdline_user_args()
	var levels := Catalog.all()
	for id in requested:
		if Catalog.index_of(levels, id) < 0:
			push_error("Unknown level: " + id)
			quit(1)
			return
	var found := false
	for level in levels:
		if not requested.is_empty() and level.id not in requested:
			continue
		found = true
		if not level.bake_hints:
			print(level.id, ": dynamic hints disabled")
			continue
		var entries := HintSolver.new(level.state, level.goals).solve()
		if not entries.has(HintTable.state_key(level.state)):
			push_error("No solution for %s." % level.title)
			quit(1)
			return
		var file := FileAccess.open(HintTable.path_for(level), FileAccess.WRITE)
		if file == null:
			quit(1)
			return
		file.store_line(JSON.stringify({"id": level.id, "layout_revision": level.layout_revision, "entries": entries}))
		file.flush()
		var status := file.get_error()
		file.close()
		if status != OK:
			quit(1)
			return
		print("%s: %d hint entries" % [level.title, entries.size()])
	if not found:
		push_error("No matching level")
	quit(0 if found else 1)
