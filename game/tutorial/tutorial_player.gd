extends RefCounted
## Deterministic timeline, also used by the preview scene.
const Rules = preload("res://board/fold_rules.gd")
const Data = preload("res://tutorial/tutorial_data.gd")
const RESET_TIME := 0.5

var clips: Array[Dictionary] = []
var elapsed := 0.0
var duration := 0.0
var guide: Data
var goals: Array = []


func prepare(data: Data) -> bool:
	clips.clear()
	elapsed = 0
	duration = 0
	if not data or not data.example or data.steps.is_empty():
		return false
	var level := data.example.to_level()
	if level.is_empty():
		return false
	guide = data
	goals = level.goals
	var state: Dictionary = level.state
	for step in data.steps:
		if not step:
			return false
		if step.reset_example:
			state = level.state
		var clip := step.prepare(state, goals)
		if clip.is_empty() or clip.length <= 0:
			return false
		clip.step = step
		clip.start_time = duration
		clip.first = clips.is_empty()
		clip.skip = 0.0 if clip.first or step.reset_example else 0.85
		clip.skip = minf(clip.skip,clip.length*0.5)
		clip.length -= clip.skip
		clips.append(clip)
		duration += clip.length
		state = clip.after
	duration += RESET_TIME
	return not data.require_win or Rules.matches(state, goals)


func current_step() -> int:
	for i in range(clips.size()-1,0,-1):
		if elapsed >= clips[i].start_time:
			return i
	return 0


func seek(board, seconds: float) -> void:
	elapsed = fposmod(seconds, duration)
	board.obstruction.clear()
	board.selected = Rules.NONE
	board.preview = {}
	board.clear_push()
	board.rotor.finish()
	board.motion.reset()
	if board.scissors.visible or board.scissors.active:
		board.scissors.park({})
	var t := elapsed
	board.paper_opacity = 1.0
	for clip in clips:
		if t < clip.length:
			clip.step.render(board, clip, t + clip.skip)
			return
		t -= clip.length
	var last := clips.back() as Dictionary
	var mix := t / RESET_TIME
	if mix < 0.5:
		last.step.render(board, last, last.length + last.skip)
	else:
		clips[0].step.render(board, clips[0], 0.0)
	board.paper_opacity = smoothstep(0.0, 1.0, absf(2*mix - 1))
