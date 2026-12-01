extends SceneTree

const Catalog = preload("res://levels/catalog.gd")
const HintTable = preload("res://board/hint_table.gd")
const HintSolver = preload("res://tests/hint_solver.gd")


func _initialize() -> void:
	var tables := PackedStringArray()
	for level: Dictionary in Catalog.all():
		var entries := HintSolver.new(level.state, level.goals).solve()
		if not entries.has(HintTable.state_key(level.state)):
			push_error("No solution for %s." % level.title)
			quit(1)
			return
		tables.append(JSON.stringify(entries))
		print("%s: %d hint entries" % [level.title, entries.size()])
	var file := FileAccess.open(HintTable.PATH, FileAccess.WRITE)
	if file == null:
		push_error("Could not write the generated hint table.")
		quit(1)
		return
	file.store_string("[\n" + ",\n".join(tables) + "\n]\n")
	file.flush()
	var status := file.get_error()
	file.close()
	quit(0 if status == OK else 1)
