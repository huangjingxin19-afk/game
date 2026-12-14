extends "res://tutorial/tutorial_step.gd"

# Rebuild the disposable animation on seek so replay and looping never alter the example.
func render(board, clip: Dictionary, time: float) -> void:
	board.scissors.park(clip.before)
	board.scissors.idle_time = time
	var note := ""
	if time >= 1.4 and time < 2.9:
		note = "松手后，只剪红色实线"
	elif time >= 2.9 and board.scissors.start(clip.fold.steps):
		board.scissors.tick(time-2.9)
		if board.scissors.active:
			note = "绕过左边，从红线开始剪"
	board.render_fold(self,clip,time,note)
	if time >= 1.4 and time < 2.9:
		board.pointer_time = -1.0
		board.scissors.anticipation = smoothstep(1.4,1.6,time)
	if board.scissors.active:
		board.state = board.scissors.shown_state
