extends RefCounted

const Catalog = preload("res://levels/catalog.gd")
const Original = preload("res://tests/fixtures/original/chapter.tres")


static func levels() -> Array[Dictionary]:
	var legacy := Catalog.from_chapters([Original])
	for level in legacy:
		level.hint_directory = "res://tests/fixtures/original/"
	return legacy
