extends RefCounted

const WORLD_START := -1750.0
const WORLD_END := 520.0
var offset := 110.0
var bottom := 110.0
var top := -1710.0
var center := 240.0

var pointer := -1
var origin := Vector2.ZERO
var start_offset := 0.0
var dragged := false

func resize(height: float, header: float, bottom_inset: float) -> void:
	var at_end := is_equal_approx(offset, bottom)
	var at_start := is_equal_approx(offset, top)
	var old_center := center
	center = (height + header - bottom_inset) * 0.5
	bottom = ceilf(WORLD_END - height + bottom_inset)
	top = minf(WORLD_START + 40.0, -1580.0 - header - 55)
	pointer = -1
	move_to(bottom if at_end else (top if at_start else offset + old_center - center))

func move_to(value: float) -> void:
	offset = clampf(value, top, bottom)

func locate(point: Vector2) -> void:
	move_to(point.y - center)

func begin(id: int, pos: Vector2) -> void:
	if pointer != -1:
		return
	pointer = id
	origin = pos
	start_offset = offset
	dragged = false

func motion(id: int, pos: Vector2) -> void:
	if pointer != id:
		return
	if origin.distance_to(pos) > 5:
		dragged = true
	if dragged:
		move_to(start_offset + origin.y - pos.y)
