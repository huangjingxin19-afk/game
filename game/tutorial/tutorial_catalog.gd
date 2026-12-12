extends Resource
const Data = preload("res://tutorial/tutorial_data.gd")
@export var guides: Array[Data] = []


func by_id() -> Dictionary:
	var result := {}
	for guide in guides:
		if not guide or guide.id.is_empty() or result.has(guide.id):
			push_warning("Skipping missing or duplicate tutorial in catalog")
			continue
		result[guide.id] = guide
	return result
