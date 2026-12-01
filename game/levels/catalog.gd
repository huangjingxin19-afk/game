extends RefCounted

const Rules = preload("res://board/fold_rules.gd")
const SIZE := Vector2i(7, 6)


static func all() -> Array[Dictionary]:
	return [
		_level("第一折", "简单", "按住青纸上排的一格，试着向下滑。", 1,
			_region(2, 3, 2, 3), [], _region(3, 3, 2, 3), []),
		_level("两张纸", "简单", "各折一次。青纸和橙纸的目标可以共享一格。", 2,
			_region(2, 2, 1, 3), _region(2, 3, 4, 5),
			_region(2, 2, 3, 4), _region(2, 2, 4, 5)),
		_level("剪出缺口", "普通", "翻进裁切垫的一格会被剪掉。", 2,
			_region(2, 4, 1, 3), [], _cells([[2, 3], [3, 3], [3, 4]]), [], _at(2, 4)),
		_level("跳到另一边", "普通", "橙纸翻入紫色圆环时，只送走刚翻进的一格。", 2,
			_cells([[2, 4]]), _region(2, 3, 1, 3), _cells([[2, 4]]),
			_cells([[3, 3], [3, 4], [4, 4]]), Rules.NONE, _at(2, 4), _at(4, 4)),
		_level("移动入口", "困难", "入口跟着青纸移动。想想出口收到的纸格还能折去哪。", 4,
			_region(1, 2, 4, 6), _region(2, 4, 1, 3), _cells([[1, 4], [2, 4]]),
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
		entry: Vector2i = Rules.NONE, exit: Vector2i = Rules.NONE) -> Dictionary:
	return {"title": title, "difficulty": difficulty, "hint": hint, "minimum": minimum,
		"state": Rules.new_state(SIZE, cyan, orange, cutter, Rules.CYAN, entry, exit),
		"goals": [cyan_goal, orange_goal]}
