extends RefCounted
## The only ordering authority for the consequences of one legal fold.
const Paper = preload("res://board/paper_links.gd")
const Cutter = preload("cutter.gd")
const Portal = preload("portal.gd")
const Turntable = preload("turntable.gd")
const Scissors = preload("scissors.gd")
const NONE := Vector2i(-1,-1)


static func settle(state: Dictionary, result: Dictionary, paper_id: int, piece: Dictionary,
		blocker: Callable, recorded: int) -> Dictionary:
	var next := state.duplicate(true)
	for move: Dictionary in result.moves:
		var stack: Array = next.stacks[move.from]
		stack.erase(paper_id)
		if stack.is_empty():
			next.stacks.erase(move.from)
	for move: Dictionary in result.moves:
		var carries: bool = paper_id == state.portal_owner and move.from == state.entry
		if Cutter.apply(state, next, move, result, carries):
			continue
		if not Portal.apply(state, next, move, result, paper_id, carries):
			return result

	for move: Dictionary in result.moves:
		if move.final == NONE:
			continue
		var stack: Array = next.stacks.get(move.final, [])
		stack.erase(paper_id)
		stack.append(paper_id)
		next.stacks[move.final] = stack
	if next.has("links"):
		Paper.after_fold(state, next, paper_id, result.moves, piece)
	var steps := [{"kind":"fold", "state":next}]
	if next.has("turntable"):
		var turn := Turntable.resolve(state, next, paper_id, piece, result.moves)
		if not turn.is_empty():
			if not turn.valid:
				result.merge(turn, true)
				return result
			next = turn.state
			turn.erase("state")
			result.turn = turn
			steps.append({"kind":"turn", "data":turn, "state":next})
	if next.has("wave"):
		var wave := preload("wave.gd").resolve(state, next)
		if wave.has("reason"):
			result.merge(wave, true)
			return result
		if not wave.is_empty():
			next = wave.state
			result.wave = wave.data
			steps.append(wave)
			# One wave and at most one follow-up spin. Never re-arm the wave
			# on this fold, even if the ejected piece covers its marker again.
			var relay := Turntable.after_wave(next)
			if not relay.is_empty():
				if not relay.valid:
					result.merge(relay, true)
					result.wave_blocked = true
					return result
				next = relay.state
				relay.erase("state")
				result.wave_turn = relay
				steps.append({"kind":"turn", "data":relay, "state":next})
	if next.has("plates"):
		var unlock := preload("vine.gd").trigger(next)
		if not unlock.is_empty():
			steps.append(unlock)
			next = unlock.state
	if next.has("scissors"):
		var cut := Scissors.plan(next, blocker, recorded, state)
		var count: int = cut.get("bites", []).size()
		if recorded >= 0 and count != recorded:
			result.reason = "invalid_recording"
			return result
		result.cut_count = count
		if not cut.is_empty():
			next = cut.state
			steps.append(cut)
	result.valid = true
	result.reason = ""
	result.landed = steps[0].state
	result.state = next
	result.steps = steps
	return result
