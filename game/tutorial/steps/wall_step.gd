extends "res://tutorial/tutorial_step.gd"
## A rejected attempt is intentional here. Never commit it or animate a landing.
const INTRO := 0.9
const HIT := 2.4

@export var intro := "注意这段墙壁"


func prepare(before: Dictionary, _goals: Array) -> Dictionary:
	var attempt := Rules.resolve_fold(before, paper, start, direction)
	if attempt.valid or attempt.reason != "wall" or not attempt.has("blocked_edge"):
		return {}
	return {"before": before, "after": before, "edge": attempt.blocked_edge,
		"length": HIT + maxf(hold, 0.4)}


func render(board, clip: Dictionary, time: float) -> void:
	board.state = clip.before
	board.animation = {}
	board.glow = 0.0
	board.pointer_time = -1.0
	board.wall_edge = clip.edge
	var message := intro
	if time < INTRO:
		board.wall_time = fmod(time, 0.45)
	elif time < HIT:
		message = prompt
		board.wall_time = -1.0
		board.pointer_at = start
		board.swipe = direction
		board.pointer_time = time - INTRO
	else:
		message = result_note
		board.wall_time = time - HIT
	if board.caption != message or board.success:
		board.caption = message
		board.success = false
		board.caption_changed.emit(message, false)
	board.queue_redraw()
