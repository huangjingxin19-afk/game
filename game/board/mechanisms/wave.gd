extends RefCounted
## Trigger once on empty -> occupied after the fold and any rotation.
const Blower = preload("blower.gd")
const Paper = preload("res://board/paper_links.gd")


static func resolve(before: Dictionary, landed: Dictionary) -> Dictionary:
	var wave: Dictionary = landed.wave
	var hit: Vector2i = wave.cell
	if before.stacks.has(hit) or not landed.stacks.has(hit):
		return {}
	var plan := Blower.inspect_push(landed,hit,wave.direction,wave.grade)
	if plan.is_empty():
		return {}
	var next := landed.duplicate()
	next.stacks = plan.stationary.duplicate(true)
	next.links = landed.links.duplicate(true)
	if landed.has("cut_edges"):
		next.cut_edges = landed.cut_edges.duplicate(true)
	# Translate each original bond once, even when cut pieces of one colour
	# move into each other's old cells. Never weld adjacent sheets together.
	var offsets := {}
	for g in plan.groups:
		if not offsets.has(g.paper):
			offsets[g.paper] = {}
		for pos: Vector2i in g.cells:
			offsets[g.paper][pos] = wave.direction * g.distance
	for pos: Vector2i in landed.stacks:
		for p in landed.stacks[pos]:
			if not offsets.get(p,{}).has(pos):
				continue
			var target: Vector2i = pos + offsets[p][pos]
			if not next.stacks.has(target):
				next.stacks[target] = []
			next.stacks[target].append(p)
	for p in offsets:
		var links := {}
		for edge: Vector4i in landed.links[p]:
			var a := Vector2i(edge.x,edge.y)
			var b := Vector2i(edge.z,edge.w)
			var offset: Vector2i = offsets[p].get(a,Vector2i.ZERO)
			links[Paper.edge(a+offset,b+offset)] = landed.links[p][edge]
		next.links[p] = links
		if next.get("cut_edges",{}).has(p):
			var destinations := {}
			for cell: Vector2i in offsets[p]:
				destinations[cell] = cell + offsets[p][cell]
			Paper.move_cuts(next,p,destinations)
	return {"kind":"wave","data":plan,"state":next}
