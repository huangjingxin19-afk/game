extends Resource

@export var id := "default"
@export var background: Texture2D = preload("res://ui_pixel/assets/decor/background_tile.png")
@export var frame: Texture2D = preload("res://assets/board_pixel/board_frame.png")
@export var light_cell := Color("#FAEED9")
@export var dark_cell := Color("#F2E3C9")
@export var music: AudioStream = preload("res://assets/fold_audio/bgm_loop_v2.ogg")
