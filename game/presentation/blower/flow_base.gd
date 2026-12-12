@abstract
extends RefCounted
## Effects are sampled in a local frame. +Y is the push direction and Y=0
## is the upstream paper edge. Coordinates scale with the actual tile.
const UNIT := 54.0
var power := 1
var gap := 0
var elapsed := -1.0
var clock := 0.0
var travel := 0.0
var lift := 0.0
var moving := 0.0
var margin := 0.0
var left := -27.0
var right := 27.0


@abstract func contact() -> float


@abstract func duration() -> float


@abstract func sample_time(_t: float) -> void


@abstract func surface(p: Vector2) -> Vector2


@abstract func draw_back(_canvas: CanvasItem) -> void


func draw_front(_canvas: CanvasItem) -> void:
	pass
