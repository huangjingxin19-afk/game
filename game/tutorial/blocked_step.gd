extends "res://tutorial/tutorial_step.gd"
## A rejected gesture is sampled without advancing the example.
func prepare(before: Dictionary, _goals: Array) -> Dictionary:
	var fold := Rules.resolve_fold(before,paper,start,direction)
	if fold.valid or fold.reason not in ["one_side","wall","hole","wave_blocked","turn_blocked"]:
		return {}
	if fold.reason == "one_side":
		fold.blocked_cell = start + direction
	fold.paper = paper
	fold.direction = direction
	return {"before":before,"during":before,"after":before,"fold":fold,"length":4.1,"landing":LANDED}


func render(board, clip: Dictionary, time: float) -> void:
	board.render_fold(self,clip,time,result_note if time>=HELD else "")
	if time >= HELD:
		board.obstruction.show(clip.fold)
		board.obstruction.elapsed = time-HELD
