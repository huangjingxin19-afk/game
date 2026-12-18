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
		var push := Push.new()
		clip.push = push
	return clip


func render(board, clip: Dictionary, time: float) -> void:
	board.clear_push()
	board.rotor.finish()
	var t: float = time - clip.landing
	if clip.has("push") and clip.push.flow == null:
		var w: Dictionary = clip.before.wave
		clip.push.prepare_plan(clip.fold.landed,board.stage_art.id,w.cell,w.direction,w.grade,clip.fold.wave)
		clip.push.paused = true
	if clip.fold.has("wave_turn"):
		var spin_time: float = t - clip.push.flow.duration()/1.6
		if spin_time >= 0:
			board.rotor.start(clip.fold.wave_turn)
			var spinning: bool = spin_time < board.rotor.duration()
			board.render_fold(self, clip, time, "顺着浪向右入水，再向下甩出" if spinning else "")
			if spinning:
				board.state = clip.fold.wave_turn.landed
				board.rotor.t = spin_time
			else:
				board.rotor.finish()
			return
	var moving: bool = t >= 0 and ((clip.has("push") and t*1.6 < clip.push.flow.duration()) or (clip.fold.has("turn") and t < (1.06 if clip.before.turntable.button.x>=0 else 0.90)))
	board.render_fold(self, clip, time, prompt if moving else "")
	if time < clip.landing:
		return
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
