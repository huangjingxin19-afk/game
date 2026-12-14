extends RefCounted
## One empty-to-occupied transition, sampled after rotation. No recursive triggers.
const Blower = preload("blower.gd")
const Paper = preload("res://board/paper_links.gd")


static func resolve(before: Dictionary, landed: Dictionary) -> Dictionary:
	var wave: Dictionary = landed.wave
	var hit: Vector2i = wave.cell
	if before.stacks.has(hit) or not landed.stacks.has(hit):
		return {}
	var color: int = landed.stacks[hit].back()
	var plan := Blower.inspect_push(landed, hit, wave.direction, wave.grade, color)
	if plan.has("reason"):
		return plan
	if plan.is_empty():
		return {"reason":"wave_blocked", "blocked_cell":hit}
	if plan.distance == 0:
		return {"reason":"wave_blocked", "impact_edge":plan.blocked_edge, "path_from":hit}
	var next := landed.duplicate()
	next.stacks = plan.stationary.duplicate(true)
	next.links = landed.links.duplicate(true)
	var moves := []
	for cell: Vector2i in plan.cells:
		var target: Vector2i = cell + wave.direction * plan.distance
		if next.stacks.has(target) or target == landed.cutter:
			return {"reason":"wave_occupied", "blocked_cell":target, "path_from":cell}
		next.stacks[target] = [color]
		moves.append({"from":cell, "to":target, "final":target})
	# Translate only the carried component. Keep all prior cuts and layer identities.
	Paper.after_fold(landed, next, color, moves, plan.cells)
	plan.moves = moves
	return {"kind":"wave", "data":plan, "state":next}
