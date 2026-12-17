extends RefCounted

const Rules = preload("res://board/fold_rules.gd")
const START_DISTANCE := 0.30
const RESET_DISTANCE := 0.18
const TURN_RATIO := 1.45
const MIN_START_PX := 14.0
const MAX_START_PX := 18.0
const AXIS_RATIO := 1.25
const FULL_LIFT_DISTANCE := 1.20

var start_distance := START_DISTANCE
var reset_distance := RESET_DISTANCE
var had_direction := false
var active := false
var finger := 0
var origin := Vector2.ZERO
var cell := Vector2i.ZERO
var paper := Rules.AUTO
var direction := Vector2i.ZERO


# Only expand into empty space. Equidistant corners must not pick an arbitrary paper.
static func pick_cell(point: Vector2, state: Dictionary, margin: float) -> Vector2i:
	var exact := Vector2i(point.floor())
	if state.stacks.has(exact) or state.get("holes", {}).has(exact):
		return exact
	var best := exact
	var nearest := INF
	for at: Vector2i in state.stacks:
		var corner := Vector2(at)
		var distance := point.distance_to(point.clamp(corner, corner + Vector2.ONE))
		if distance > margin:
			continue
		if is_equal_approx(distance, nearest):
			best = exact
		elif distance < nearest:
			best = at
			nearest = distance
	return best


func begin(index: int, point: Vector2, state: Dictionary, mode: int, start := Rules.NONE, tile := 0.0) -> bool:
	if active:
		return false
	if start == Rules.NONE:
		start = Vector2i(point.floor())
	var hit := Rules.paper_at(state, start, mode)
	if hit == Rules.AUTO:
		return false
	# Freeze logical-pixel thresholds for the lifetime of this contact.
	start_distance = clampf(tile * START_DISTANCE, MIN_START_PX, MAX_START_PX) / tile if tile > 0 else START_DISTANCE
	reset_distance = start_distance * (RESET_DISTANCE / START_DISTANCE)
	active = true
	had_direction = false
	finger = index
	origin = point
	cell = start
	paper = hit
	direction = Vector2i.ZERO
	return true


func drag(index: int, point: Vector2, bounds: Rect2, releasing := false) -> void:
	if not active or index != finger:
		return
	if not bounds.has_point(point):
		cancel()
		return
	var prior := direction
	var delta := point - origin
	var horizontal := absf(delta.x)
	var vertical := absf(delta.y)
	if delta.length() <= reset_distance:
		direction = Vector2i.ZERO
	elif horizontal >= start_distance and horizontal >= vertical * (TURN_RATIO if direction.y else AXIS_RATIO):
		direction = Vector2i(int(signf(delta.x)), 0)
	elif vertical >= start_distance and vertical >= horizontal * (TURN_RATIO if direction.x else AXIS_RATIO):
		direction = Vector2i(0, int(signf(delta.y)))
	elif delta.dot(Vector2(direction)) <= reset_distance:
		direction = Vector2i.ZERO
	# A down/up flick may start a fold. After a preview, only a live drag
	# can choose a new direction, including after returning to the origin.
	if releasing and had_direction and direction != prior:
		cancel()
	elif direction != Vector2i.ZERO:
		had_direction = true


func release(index: int, point: Vector2, bounds: Rect2) -> bool:
	if not active or index != finger:
		return false
	var accepted := bounds.has_point(point) and direction != Vector2i.ZERO \
		and point.distance_to(origin) > reset_distance
	cancel()
	return accepted


func lift_ratio(point: Vector2) -> float:
	if not active or direction == Vector2i.ZERO:
		return 0.0
	var travel := (point - origin).dot(Vector2(direction))
	return clampf(inverse_lerp(reset_distance, FULL_LIFT_DISTANCE, travel), 0.0, 1.0)


func cancel() -> void:
	active = false
	direction = Vector2i.ZERO
