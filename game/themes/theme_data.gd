extends Resource

const PIXEL_SCENES := ["forest", "ocean", "sky"]


func has_scenery() -> bool:
	return id in PIXEL_SCENES


@export var display_name := "折纸手册"
@export var rim := Color("#946849")
@export var trim := Color("#f4d9ac")
@export var panel := Color("#fffaec")
@export var ink := Color("#59463d")
@export var id := "default"
@export var background: Texture2D = preload("res://ui_pixel/assets/decor/background_tile.png")
@export var frame: Texture2D = preload("res://assets/board_pixel/board_frame.png")
@export var light_cell := Color("#FAEED9")
@export var dark_cell := Color("#F2E3C9")
@export var music: AudioStream = preload("res://assets/fold_audio/bgm_loop_v2.ogg")
