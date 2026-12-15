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
	guide = data
	if not _append_example(data):
		return false
	goals = clips[0].goals
	if data.follow_up != null:
		if not data.follow_up is Data or not _append_example(data.follow_up):
			return false
	duration += RESET_TIME
	return true


func _append_example(data: Data) -> bool:
	if not data or not data.example or data.steps.is_empty():
		return false
	var level := data.example.to_level()
	if level.is_empty():
		return false
	var first := true
	var state: Dictionary = level.state
	for step in data.steps:
		if not step:
			return false
		if step.reset_example:
			state = level.state
		var clip := step.prepare(state, level.goals)
		if clip.is_empty() or clip.length <= 0:
			return false
		clip.step = step
		clip.start_time = duration
		clip.first = first
		if first and not clips.is_empty():
			clips.back().fade_out = true
		clip.goals = level.goals
		clip.initial_prompt = data.initial_prompt
		first = false
		clip.skip = 0.0 if clip.first or step.reset_example else 0.85
		clip.skip = minf(clip.skip,clip.length*0.5)
		clip.length -= clip.skip
		clips.append(clip)
		duration += clip.length
		state = clip.after
	return not data.require_win or Rules.matches(state, level.goals)


func current_step() -> int:
	for i in range(clips.size()-1,0,-1):
		if elapsed >= clips[i].start_time:
			return i
	return 0


func _render(board, clip: Dictionary, time: float) -> void:
	board.goals = clip.goals
	clip.step.render(board, clip, time)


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
			_render(board, clip, t + clip.skip)
			if clip.get("fade_out", false):
				board.paper_opacity = smoothstep(0.0, RESET_TIME*0.5, clip.length-t)
			if clip.first and clip.start_time > 0:
				board.paper_opacity = smoothstep(0.0, RESET_TIME*0.5, t)
			return
		t -= clip.length
	var last := clips.back() as Dictionary
	var mix := t / RESET_TIME
	if mix < 0.5:
		_render(board, last, last.length + last.skip)
	else:
		_render(board, clips[0], 0.0)
	board.paper_opacity = smoothstep(0.0, 1.0, absf(2*mix - 1))
