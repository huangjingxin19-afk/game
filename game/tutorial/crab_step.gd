extends "res://tutorial/tutorial_step.gd"

# Rebuild the disposable animation on seek so replay and looping never alter the example.
func render(board, clip: Dictionary, time: float) -> void:
	board.scissors.park(clip.before)
	board.scissors.idle_time = minf(time,clip.landing) + clampf(time-HELD,0,RELEASE-HELD)
	var note := ""
	if time >= RELEASE and time < clip.landing:
		note = "松手后，螃蟹开始剪纸"
	elif time >= DRAG and time < RELEASE:
		note = "按住看红线，松手后才剪"
	elif time >= clip.landing and board.scissors.start(clip.fold.steps):
		board.scissors.tick((time-clip.landing)*1.25)
		if board.scissors.active:
			note = "沿红线剪开纸张"
	board.render_fold(self,clip,time,note)
	if time >= HELD and time < clip.landing and clip.fold.get("cut_count",0)>0:
		board.scissors.anticipation = 1.0
	if board.scissors.active:
		board.state = board.scissors.shown_state
