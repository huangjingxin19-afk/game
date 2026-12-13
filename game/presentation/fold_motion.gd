extends RefCounted

const Renderer = preload("res://presentation/fold_renderer.gd")
const TRACK_TIME := 0.050
const TURN_TIME := 0.075
const CANCEL_TIME := 0.120

var shown: Dictionary = {}
var wanted: Dictionary = {}
var angle := 0.0
var velocity := 0.0
var target := 0.0
var period_override := 0.0


func request(fold: Dictionary, lift: float = 0.0) -> void:
	wanted = fold
	target = lift * Renderer.DRAG_ANGLE


func same_fold(fold: Dictionary) -> bool:
	return shown.get("action", []) == fold.get("action", [])


func advance(delta: float) -> bool:
	if delta <= 0.0:
		return false
	if angle == 0.0:
		shown = wanted
	var switching := not same_fold(wanted)
	var goal := 0.0 if switching else target
	var period := TRACK_TIME
	if switching:
		period = CANCEL_TIME if wanted.is_empty() else TURN_TIME
	if shown.has("blocked_edge"):
		# The rejected lift uses a small fraction of the normal range.
		period = 0.47 if switching else 0.26
	if period_override > 0.0:
		period = period_override
	var previous := angle
	angle = move_toward(angle, goal, delta * Renderer.DRAG_ANGLE / period)
	velocity = (angle - previous) / delta
	return angle != previous


func reset() -> void:
	shown = {}
	request({})
	period_override = 0.0
	angle = 0.0
	velocity = 0.0
