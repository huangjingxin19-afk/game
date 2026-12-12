extends Control
## F6: preview on the real game scene with an isolated save.
const Game = preload("res://scenes/game.tscn")
const Store = preload("res://board/progress_store.gd")
var game = Game.instantiate()
var path := "user://guide-preview-%d-%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]


func _ready() -> void:
	game.store = Store.new(game.levels,path)
	add_child(game)
	game._start_or_continue()


func _exit_tree() -> void:
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(path+suffix)
