extends RefCounted
## Keep blades below/above paper, mobile portals on the moving sheet,
## and high walls in front of all moving material.
var wall_art := preload("res://presentation/wall_art.gd").new()


func sheets(board: Control, stacks: Dictionary, entry: Vector2i, lifting: bool) -> Dictionary:
	if board.state.has("scissors"):
		if not board.scissors.visible:
			board.scissors.park(board.state)
		board.scissors.draw_half(board, false)
	if board.rotor.active:
		board.rotor.draw_moving()
		stacks = board.rotor.turn.rest
		if board.rotor.turn.carries:
			entry = board.Rules.NONE
	# Active pushes own the moving paper, even on a resting sky platform.
	elif board.push != null and is_same(board.state, board.push.source) and board.animation.is_empty() and not lifting:
		board.push.draw(board)
	elif board.state.has("turntable") and board.rotor.sky:
		board.rotor.Platform.sheets(board,stacks,board.rotor)
	else:
		board._draw_papers(stacks)
	if board.state.has("scissors"):
		board.scissors.draw_seams(board, stacks)
	return {"stacks":stacks, "entry":entry}


func foreground(board: Control, stacks: Dictionary) -> void:
	if board.state.has("turntable"):
		board.rotor.foreground(stacks)
	if board.state.has("scissors"):
		board.scissors.draw_range(board)
		board.scissors.draw_half(board, true)


func obstacles(board: Control) -> void:
	if board.state.has("wall_edges"):
		if board.push != null and board.push.impact_time >= 0.0 and board.push.impact_time <= 0.4:
			wall_art.draw(board, board.push.blocked_edge, board.push.impact_time)
		elif board.scissors.active and board.scissors.phase == "settle":
			wall_art.draw(board, board.scissors.blocked_edge, board.scissors.elapsed)
		else:
			wall_art.draw(board, board.wall_edge, board.wall_time)
	if board.push != null:
		for edge in board.push.contacts:
			var age: float = board.push.flow.elapsed - board.push.contacts[edge]
			if age >= 0 and age < 0.52:
				preload("wave_art.gd").stop_mark(board,edge,1.0-smoothstep(0.15,0.52,age))
	elif board.preview.get("valid",false) and board.preview.has("wave"):
		for group in board.preview.wave.groups:
			if group.has("contact"):
				preload("wave_art.gd").stop_mark(board,group.contact.edge,1.0)
