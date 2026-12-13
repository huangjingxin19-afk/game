extends RefCounted
## Bind by chapter art and chapter-local number, never by a saved array offset.
var slots: Array[Dictionary] = []
var active := 0
var counts: Array[int] = []
var totals: Array[int] = []

func refresh(chapters: Array, nodes: Array, current_id: String) -> void:
	slots.clear()
	counts.clear()
	totals.clear()
	active = -1
	var offset := 0
	var by_theme := {}
	for chapter in chapters:
		by_theme[chapter.theme_id] = offset
		counts.append(0)
		totals.append(0)
		for point in chapter.points:
			slots.append({})
		offset += chapter.points.size()
	var sections := {}
	for node in nodes:
		if not sections.has(node.chapter_id):
			sections[node.chapter_id] = by_theme.get(node.chapter_id, by_theme.get(node.theme_id, -1))
		var start: int = sections[node.chapter_id]
		var i: int = start + node.chapter_number - 1
		if start < 0 or node.chapter_number > 10 or i >= slots.size() or not slots[i].is_empty():
			push_error("Missing map slot for " + node.id)
			continue
		slots[i] = node
		totals[i / 10] += 1
		if node.completed:
			counts[i / 10] += 1
		if node.id == current_id:
			active = i
	if active < 0:
		for i in slots.size():
			if slots[i].get("unlocked", false) and not slots[i].completed:
				active = i
				break
	if active < 0:
		active = 0
