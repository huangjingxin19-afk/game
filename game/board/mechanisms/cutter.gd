extends RefCounted


static func apply(state: Dictionary, next: Dictionary, move: Dictionary, fold: Dictionary, carries: bool) -> bool:
	if move.to != state.cutter:
		return false
	fold.cuts.append(move.to)
	move.final = Vector2i(-1,-1)
	if carries:
		next.entry = move.final
	return true
