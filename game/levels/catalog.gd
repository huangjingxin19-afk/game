extends RefCounted

const Rules = preload("res://board/fold_rules.gd")
const SIZE := Vector2i(7, 6)


static func all() -> Array[Dictionary]:
	return [
		_level("第一折", "简单", "左边实色格是青纸，右边虚线是目标。跟着箭头向右折。", 2,
			_region(3, 3, 1, 5), [], _region(3, 3, 6, 7), []),
		_level("两张纸", "简单", "把上下两张纸折向棋盘中间。两张纸可以盖住同一个目标格。", 2,
			_cells([[1, 2], [2, 2], [2, 3], [3, 2], [4, 2]]), _cells([[3, 4], [4, 4], [5, 4], [6, 3], [6, 4]]),
			_cells([[3, 2], [3, 3], [4, 2]]), _cells([[3, 3], [3, 4], [4, 4]])),
		_level("剪出缺口", "普通", "试着换一个方向折，把多出来的一格送到裁切垫上。", 2,
			_cells([[1, 1], [1, 2], [1, 3], [1, 4], [2, 1], [2, 2], [3, 2]]),
			[], _cells([[3, 4], [4, 3], [4, 4]]), [], _at(3, 3)),
		_level("跳到另一边", "普通", "紫色入口会送走一格橙纸。想想怎么把出口的纸也折到目标里。", 3,
			[], _cells([[2, 3], [2, 4], [2, 5], [3, 4], [3, 5], [4, 5]]), [],
			_cells([[4, 2], [4, 3], [5, 2], [5, 3], [5, 4]]),
			Rules.NONE, _at(3, 2), _at(1, 4), Rules.FIXED_PORTAL),
		_level("移动入口", "困难", "入口跟着青纸移动。想想出口收到的纸格还能折去哪。", 4,
			_cells([[1, 4], [1, 5], [1, 6], [2, 5], [2, 6]]),
			_cells([[2, 1], [2, 2], [2, 3], [3, 1], [3, 2], [3, 3], [4, 1], [4, 3]]), _cells([[1, 4], [2, 4]]),
			_cells([[2, 4], [3, 4], [5, 3], [5, 4]]), _at(4, 4), _at(2, 6), _at(5, 3)),
	]


static func _at(row: int, column: int) -> Vector2i:
	return Vector2i(column - 1, row - 1)


static func _cells(pairs: Array) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for pair: Array in pairs:
		cells.append(_at(pair[0], pair[1]))
	return cells


static func _region(first_row: int, last_row: int, first_column: int, last_column: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for row in range(first_row, last_row + 1):
		for column in range(first_column, last_column + 1):
			cells.append(_at(row, column))
	return cells


static func _level(title: String, difficulty: String, hint: String, minimum: int, cyan: Array,
		orange: Array, cyan_goal: Array, orange_goal: Array, cutter: Vector2i = Rules.NONE,
		entry: Vector2i = Rules.NONE, exit: Vector2i = Rules.NONE, portal_owner: int = Rules.CYAN) -> Dictionary:
	return {"title": title, "difficulty": difficulty, "hint": hint, "minimum": minimum,
		"state": Rules.new_state(SIZE, cyan, orange, cutter, portal_owner, entry, exit),
		"goals": [cyan_goal, orange_goal]}
