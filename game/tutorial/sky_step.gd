extends "res://tutorial/tutorial_step.gd"
## Timeline sampling keeps replays independent of the campaign and frame rate.
const Push = preload("res://presentation/blower/push_motion.gd")


func prepare(before: Dictionary, goals: Array) -> Dictionary:
	var clip := super.prepare(before, goals)
	if clip.is_empty():
		return {}
	var fold: Dictionary = clip.fold
	if fold.has("wave") or fold.has("turn"):
		fold.state = fold.landed
		fold.new_matches = []
		fold.clear = false
	if fold.has("wave"):
		var w: Dictionary = before.wave
		var push := Push.new()
		push.prepare_plan(fold.landed, "sky", w.cell, w.direction, w.grade, fold.wave)
		push.paused = true
		clip.push = push
	return clip


func render(board, clip: Dictionary, time: float) -> void:
	board.clear_push()
	board.rotor.finish()
	board.render_fold(self, clip, time)
	if time < 2.9:
		return
	var t := time - 2.9
	if clip.fold.has("turn"):
		board.rotor.start(clip.fold.turn)
		if t < board.rotor.duration():
			board.state = clip.fold.landed
			board.rotor.t = t
		else:
			board.rotor.finish()
	elif clip.has("push") and t*1.6 < clip.push.flow.duration():
		board.state = clip.fold.landed
		board.push = clip.push
		board.push.flow.sample_time(t*1.6)
