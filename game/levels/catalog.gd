extends RefCounted

const CHAPTERS := [preload("res://levels/forest/chapter.tres"), preload("res://levels/ocean/chapter.tres"), preload("res://levels/sky/chapter.tres")]


static func all() -> Array[Dictionary]:
	return from_chapters(CHAPTERS)


static func from_chapters(chapters: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var seen := {}
	var sections := {}
	for chapter in chapters:
		if chapter == null:
			push_error("Missing chapter")
			return []
		if chapter.id.is_empty() or sections.has(chapter.id) or not chapter.art:
			push_error("Invalid chapter: " + chapter.id)
			return []
		sections[chapter.id] = true
		var number := 0
		for resource in chapter.levels:
			number += 1
			if resource == null:
				push_error("Missing level in " + chapter.id)
				return []
			var level: Dictionary = resource.to_level()
			if (level.is_empty() or resource.id.is_empty() or not resource.id.is_valid_identifier()
					or seen.has(resource.id) or resource.layout_revision < 1):
				push_error("Invalid or duplicate level: " + resource.id + " " + resource.device_error)
				return []
			seen[resource.id] = true
			level.chapter_id = chapter.id
			level.chapter_title = chapter.title
			level.art = resource.theme_override if resource.theme_override else chapter.art
			level.music = level.art.music
			if not resource.theme_override and chapter.second_music and number >= chapter.second_music_from:
				level.music = chapter.second_music
			result.append(level)
	return result


static func index_of(levels: Array, id: String) -> int:
	for i in levels.size():
		if levels[i].id == id:
			return i
	return -1


static func unlocked(levels: Array, completed: Dictionary, index: int) -> bool:
	if index < 0 or index >= levels.size():
		return false
	if completed.has(levels[index].id):
		return true
	for i in index:
		if not completed.has(levels[i].id):
			return false
	return true


# Map slots consume the same unlock rules as the game.
static func map_nodes(levels: Array, completed: Dictionary, current_id: String) -> Array[Dictionary]:
	var nodes: Array[Dictionary] = []
	var chapter_index := 0
	for i in levels.size():
		var level: Dictionary = levels[i]
		if i == 0 or level.chapter_id != levels[i-1].chapter_id:
			chapter_index = 0
		chapter_index += 1
		nodes.append({"id": level.id, "index": i, "chapter_id": level.chapter_id,
			"chapter_title": level.chapter_title, "chapter_number": chapter_index,
			"theme_id": level.art.id, "title": level.title, "difficulty": level.difficulty,
			"completed": completed.has(level.id), "unlocked": unlocked(levels, completed, i),
			"current": current_id == level.id})
	return nodes
