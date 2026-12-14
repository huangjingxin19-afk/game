extends Resource

const LevelData = preload("res://levels/level_data.gd")
const ThemeData = preload("res://themes/theme_data.gd")

@export var id: String
@export var title: String
@export var art: ThemeData = preload("res://themes/default.tres")
@export var second_music: AudioStream
@export_range(1, 100) var second_music_from := 6
@export var levels: Array[LevelData] = []
