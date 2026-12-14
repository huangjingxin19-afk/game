extends RefCounted
const Shape = preload("res://board/board_shape.gd")


static func apply(state: Dictionary, next: Dictionary, move: Dictionary, fold: Dictionary, paper: int, carries: bool) -> bool:
	if carries:
		next.entry = move.to
	elif paper != state.portal_owner and move.to == state.entry:
		if not Shape.can_land(state, state.exit):
			fold.reason = "invalid_exit"
			fold.blocked_cell = state.exit
			fold.path_from = state.entry
			return false
		fold.transfer_from = move.to
		fold.transfer_to = state.exit
		move.final = state.exit
	return true
