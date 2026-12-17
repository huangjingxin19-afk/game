extends SceneTree
const R=preload("res://board/fold_rules.gd")
const P=preload("res://board/paper_links.gd")
const area=Rect2i(2,2,2,2)
var states=[]
var ids={}
var graph=[]
func cells(s):
	var a=[]
	for c in s.stacks:
		for p in s.stacks[c]: a.append(p*36+c.y*6+c.x)
	a.sort()
	return a
func index(s):
	var key=str(cells(s))
	if not ids.has(key):
		ids[key]=states.size()
		states.append(s)
	return ids[key]
func launch(s,p,d):
	var pieces=[[],[]]
	for c in s.stacks:
		for k in s.stacks[c]: pieces[k].append(c)
	for i in pieces[p].size():
		var c=pieces[p][i]
		pieces[p][i]=Vector2i(5-c.y,c.x)
		if pieces[p][i] in pieces[1-p]:return {}
	var v=Vector2i(-d.y,d.x)
	for dist in range(1,8):
		var wet=false
		for i in pieces[p].size():
			var c=pieces[p][i]+v
			if not Rect2i(0,0,6,6).has_point(c) or c in pieces[1-p]:return {}
			pieces[p][i]=c
			if area.has_point(c):wet=true
		if not wet:
			var out=R.new_state(Vector2i(6,6),pieces[0],pieces[1])
			out.links=P.initial_links(out.stacks)
			return {"s":out,"n":dist}
	return {}
func _initialize():
	var a=[Vector2i(0,1),Vector2i(1,1),Vector2i(2,1),Vector2i(1,2),Vector2i(1,3)]
	var b=[Vector2i(5,4),Vector2i(4,4),Vector2i(3,4),Vector2i(4,3),Vector2i(4,2),Vector2i(5,3)]
	var init=R.new_state(Vector2i(6,6),a,b)
	init.links=P.initial_links(init.stacks)
	index(init)
	while graph.size()<states.size():
		var s=states[graph.size()]
		var moves={}
		for c in s.stacks:
			var p=s.stacks[c][0]
			for j in 4:
				var d=R.DIRECTIONS[j]
				var f=R.resolve_fold(s,p,c,d)
				if not f.valid:continue
				var dest=f.state
				if dest.stacks.values().any(func(l):return l.size()>1):continue
				var n=0
				if dest.stacks.keys().any(func(at):return area.has_point(at)):
					var o=launch(dest,p,d)
					if o.is_empty():continue
					dest=o.s
					n=o.n
				if dest.stacks.values().any(func(l):return l.size()>1):continue
				for pos in dest.stacks:assert(not area.has_point(pos))
				moves[str((c.x+c.y*6)*4+j)]=[index(dest),n]
		graph.append([cells(s),moves])
	var path=OS.get_cmdline_user_args()
	if path.size()!=1:
		push_error("Pass output path after --")
		quit(1)
		return
	var file=FileAccess.open(path[0],FileAccess.WRITE)
	if file==null:
		quit(1)
		return
	file.store_string(JSON.stringify(graph))
	file.close()
	print("Generated ", graph.size(), " states")
	quit()
