extends RefCounted

var offset := 110.0
var pointer := -1
var origin := Vector2.ZERO
var start_offset := 0.0
var dragged := false

func move_to(value: float) -> void:
	offset = clampf(value, -1710, 110)

func locate(point: Vector2) -> void:
	move_to(point.y - 240)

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
