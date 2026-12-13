extends "res://presentation/board_view.gd"
const THEMES := [preload("res://themes/ocean.tres"), preload("res://themes/sky.tres")]
const DIRS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const ORIGINS: Array[Vector2i] = [Vector2i(0, 3), Vector2i(3, 0), Vector2i(6, 3), Vector2i(3, 5)]
const SHAPES := [
	[Vector2i.ZERO, Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1)],
	[Vector2i.ZERO],
	[Vector2i.ZERO, Vector2i(0, -1), Vector2i(0, 1), Vector2i(1, 1)],
	[Vector2i.ZERO, Vector2i(0, 1)]
]
var facing := 0
var power := 2
var gap := 1
var elapsed := -1.0
var depth := 2
var lift := 0.0
var travel := 0.0
var moving := 0.0


func tile() -> float:
	return maxf(1.0, floorf(minf(super.tile(), (size.x-74)/7.0)))


func setup(way: int, level: int, shape: int, space: int, theme: int) -> void:
	apply_art(THEMES[theme])
	facing = way
	power = level
	var axis := Vector2(DIRS[way])
	var across := axis.orthogonal()
	depth = 2 if shape in [0, 2] else 1
	gap = mini(space, (7 if way % 2 == 0 else 6) - power - depth)
	var origin := ORIGINS[way] + DIRS[way] * gap
	var cells := []
	for offset: Vector2i in SHAPES[shape]:
		cells.append(origin + Vector2i(axis * offset.x + across * offset.y))
	var sample := {}
	if shape == 3:
		# Two adjacent pieces of the same color with their shared bond removed.
		var other := origin - Vector2i(across)
		sample = Rules.Links.configure(Rules.new_state(Vector2i(7,6), cells + [other], []),
			Vector2i.ZERO, DIRS[way])
		sample.links[0].erase(Rules.Links.edge(origin, other))
		state = sample
		state.erase("scissors")
	else:
		state = Rules.new_state(Vector2i(7,6), cells, [])
	goals = [[], []]
	var ready_to_play := prepare_push(origin, DIRS[way], level)
	assert(ready_to_play)
	push.paused = true
	sample_time(-1)


func contact() -> float:
	return push.flow.contact()


func duration() -> float:
	return push.flow.duration()


func sample_time(t: float) -> void:
	push.flow.sample_time(t)
	elapsed = push.flow.elapsed
	moving = push.flow.moving
	travel = push.flow.travel
	lift = push.flow.lift
	queue_redraw()


func _landscape(y: float, height: float, first: int, rows: int) -> void:
	if height <= 0:
		return
	var width := roundf(minf(size.x, height * 215 / rows))
	var pad := floorf((size.x - width) / 2)
	var tex: Texture2D = stage_art.background
	if pad > 0:
		draw_texture_rect_region(tex, Rect2(0,y,pad,height), Rect2(0,first,1,rows))
		draw_texture_rect_region(tex, Rect2(pad+width,y,size.x-pad-width,height), Rect2(214,first,1,rows))
	draw_texture_rect_region(tex, Rect2(pad,y,width,height), Rect2(0,first,215,rows))


func _draw() -> void:
	if state.is_empty() or tile() <= 0:
		return
	# Preserve the skyline above the rim instead of hiding it behind the playfield.
	var top := floorf(board_rect().position.y - 8)
	var bottom := ceilf(board_rect().end.y + (36 if stage_art.id=="sky" else 18))
	_landscape(0,top,48,52)
	draw_texture_rect_region(stage_art.background, Rect2(0,top,size.x,bottom-top), Rect2(0,100,215,177))
	_landscape(bottom, size.y-bottom, 277, 59)
	super._draw()
