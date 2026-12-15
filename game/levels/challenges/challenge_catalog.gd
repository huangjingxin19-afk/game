extends RefCounted
## Branch IDs never enter the numbered chapter catalog.
const Catalog = preload("res://levels/catalog.gd")
const NAMES := ["森林秘境", "沉船秘境", "星空秘境"]
const NUM := ["一", "二"]

static func pair(chapter: int) -> Array[Dictionary]:
	var theme = Catalog.CHAPTERS[chapter]
	var result: Array[Dictionary] = []
	for slot in 2:
		var id := "%s_challenge_%02d" % [theme.id, slot+1]
		var resource = load("res://levels/challenges/"+id+".tres")
		var level: Dictionary = resource.to_level()
		assert(not level.is_empty() and level.id == id, id)
		level.merge({"chapter_id":theme.id, "chapter_title":NAMES[chapter],
			"art":theme.art,"music":theme.second_music if theme.second_music else theme.art.music,
			"branch":chapter, "number":NUM[slot], "slot":slot})
		result.append(level)
	return result

# One-based main level numbers, in chapter and slot order.
const ANCHORS := [10,10,18,20,27,30]

static func unlocked(index: int, done: Dictionary) -> bool:
	var chapter := index / 2
	return done.has(Catalog.CHAPTERS[chapter].levels[(ANCHORS[index]-1)%10].id)
