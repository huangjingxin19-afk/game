extends RefCounted

const DEFAULT = preload("res://tutorial/themes/default.tres")
const SKINS := {
	"forest": preload("res://tutorial/themes/forest.tres"),
	"ocean": preload("res://tutorial/themes/ocean.tres"),
	"sky": preload("res://tutorial/themes/sky.tres"),
}


static func resolve(art: Resource) -> Resource:
	return SKINS.get(art.id, DEFAULT) if art else DEFAULT
