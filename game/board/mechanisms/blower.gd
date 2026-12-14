extends RefCounted
## Only a preview query. The caller still supplies the trigger, direction and grade.
const Rules = preload("res://board/fold_rules.gd")


static func preview(state: Dictionary, hit: Vector2i, direction: Vector2i, grade: int, color: int) -> Dictionary:
	var plan := inspect_push(state, hit, direction, grade, color)
	return {} if plan.has("reason") else plan


# Keep preview's empty-plan contract for the manual wind lab.
static func inspect_push(state: Dictionary, hit: Vector2i, direction: Vector2i, grade: int, color: int) -> Dictionary:
	if color not in [Rules.AUTO, Rules.CYAN, Rules.ORANGE]:
		return {}
	if direction not in Rules.DIRECTIONS or grade < 1 or grade > 3:
		return {}
	var paper := Rules.paper_at(state, hit, color)
	if paper not in [Rules.CYAN, Rules.ORANGE]:
		return {}
	var cells := {}
	var blocked_edge := Vector4i.ZERO
	var stationary: Dictionary = state.stacks.duplicate(true)
	# Teleported cells retain their identity. Only explicit links split a sheet.
	var linked := state.has("links")
	var piece := Rules.Paper.component(state.links[paper], hit) if linked else {}
	for pos: Vector2i in state.stacks:
		if not state.stacks[pos].has(paper) or (linked and not piece.has(pos)):
			continue
		cells[pos] = true
		stationary[pos].erase(paper)
		if stationary[pos].is_empty():
			stationary.erase(pos)
	# Resolve the whole sheet one step at a time. A wall can stop it before
	# a farther hole or rim. Neither of those is a valid preview on its own.
	var walls: Dictionary = state.get("wall_edges", {})
	var distance := grade
	# In a tie, show the impact along the selected line of force.
	var lanes: Array = cells.keys()
	if not walls.is_empty():
		lanes.sort_custom(func(a: Vector2i, b: Vector2i):
			return a.distance_squared_to(hit) < b.distance_squared_to(hit))
	for n in range(1, grade + 1):
		if not walls.is_empty():
			var moves := []
			for pos: Vector2i in lanes:
				moves.append({"from": pos, "to": pos + direction * n})
			blocked_edge = Rules.Walls.first_hit(state, paper, moves)
			if blocked_edge != Vector4i.ZERO:
				distance = n - 1
				break
		for pos: Vector2i in cells:
			if not Rules.Shape.can_land(state, pos + direction * n):
				return {"reason":"wave_blocked", "blocked_cell":pos + direction * n, "path_from":pos}
	var gap := 0
	var upstream := hit - direction
	while Rules.Shape.can_cross(state, upstream):
		if walls.has(Rules.Walls.between(upstream, upstream + direction)):
			return {"reason":"wave_blocked", "impact_edge":Rules.Walls.between(upstream, upstream + direction),
				"upstream":true, "path_from":hit}
		if state.stacks.has(upstream):
			return {"reason":"wave_blocked", "blocked_cell":upstream, "upstream":true,
				"blocking_paper":state.stacks[upstream].back(), "path_from":hit}
		gap += 1
		upstream -= direction
	return {"paper":paper, "cells":cells, "stationary":stationary, "distance":distance,
		"blocked_edge":blocked_edge, "gap":gap}
