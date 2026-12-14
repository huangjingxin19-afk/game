extends "res://tutorial/tutorial_step.gd"
## A rejected gesture is sampled without advancing the example.
func prepare(before: Dictionary, _goals: Array) -> Dictionary:
	var fold := Rules.resolve_fold(before,paper,start,direction)
	if fold.valid or fold.reason not in ["wall","hole","wave_blocked","turn_blocked"]:
		return {}
	fold.paper = paper
	fold.direction = direction
	return {"before":before,"during":before,"after":before,"fold":fold,"length":3.25}


func render(board, clip: Dictionary, time: float) -> void:
	board.render_fold(self,clip,minf(time,1.35),result_note if time>=1.55 else prompt)
	if time >= 0.8:
		board.pointer_at = start
		board.pointer_time = time-0.8 if time<2.3 else -1.0
		board.swipe = direction
	if time >= 1.55:
		board.preview = clip.fold
		board.selected = start
		board.direction = direction
		board.paper = paper
		board.obstruction.show(clip.fold)
		board.obstruction.elapsed = time-1.55
