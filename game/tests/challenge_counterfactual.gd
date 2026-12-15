extends SceneTree
const C=preload("res://levels/challenges/challenge_catalog.gd")
const R=preload("res://board/fold_rules.gd")
const S=preload("res://tests/hint_solver.gd")
const Bake=preload("res://tests/challenge_bake.gd")

func _initialize():
	for chapter in 3:
		for l in C.pair(chapter):
			if OS.get_cmdline_user_args() and l.id not in OS.get_cmdline_user_args():continue
			for kind in ["turntable","wave","scissors","portal","plates","cutter"]:
				if "cutter-only" in OS.get_cmdline_user_args() and kind!="cutter":continue
				var st=l.state.duplicate(true)
				if kind=="portal":
					if st.entry==R.NONE:continue
					st.entry=R.NONE
					st.exit=R.NONE
				elif kind=="cutter":
					if st.cutter==R.NONE:continue
					st.cutter=R.NONE
				elif not st.has(kind):continue
				elif kind=="plates":st.plates=[]
				else:st.erase(kind)
				if kind=="cutter" and chapter==2:
					# Replace the snip by first flattening the protruding corner.
					var route = ("011R 021D 022R 206U 102R 115U 113D 225L" if l.slot==0
						else "011R 021D 022R 134U 244D 303R 142R 313R 324U 142R 133R")
					if replay(st,l.goals,route):
						print(l.id," no cutter bypass ",route)
						continue
				if l.id=="sky_challenge_01" and kind=="turntable" and not row_possible(st,l.goals[0]):
					print(l.id," no turntable unsolvable even ignoring column constraints")
					continue
				if l.id=="sky_challenge_02" and kind=="turntable":
					# No rotor or wind: only its own folds can ever move the portal carrier.
					# If even that single goal is unreachable, so is the joint goal.
					var solo=st.duplicate(true)
					for c in solo.stacks.keys():
						if 0 in solo.stacks[c]:solo.stacks[c]=[0]
						else:solo.stacks.erase(c)
					solo.links=R.Paper.initial_links(solo.stacks)
					var proof=search(solo,[l.goals[0],[],[],[]])
					if proof.begins_with("unsolvable"):
						print(l.id," no turntable, cyan alone ",proof)
						continue
				print(l.id," no ",kind," ",search(st,l.goals))
	quit()

# Forward search only. Release expanded boards, stop as soon as a bypass is found.
static func search(st,goals):
	var s=S.new(st,goals)
	s.filter=Bake.possible
	var i=0
	while i<s._boards.size():
		var state=s._boards[i]
		if R.matches(state,goals): return "bypass"
		if i>125000:return "inconclusive"
		s._expand(state)
		s._boards[i]={}
		s._incoming.clear()
		i+=1
	return "unsolvable "+str(i)

static func replay(state,goals,route):
	for code in route.split(" "):
		var f=R.resolve_fold(state,int(code[0]),Vector2i(int(code[1]),int(code[2])),R.DIRECTIONS["UDLR".find(code[3])])
		if not f.valid:return false
		state=f.state
	return R.matches(state,goals)

# Sky I without the wheel: no blade or teleport, and gusts move horizontally.
# Relax all column constraints. Count overlapping cells separately and ignore
# clipping, allowing excess material to disappear for free. This only adds options.
static func row_possible(state,goal):
	var rows={}
	var need={}
	for c in state.stacks:
		if 0 in state.stacks[c]:rows[c.y]=rows.get(c.y,0)+1
	for c in goal:need[c.y]=need.get(c.y,0)+1
	var queue=[rows]
	while queue:
		var a=queue.pop_back()
		if need.keys().all(func(y):return a.get(y,0)>=need[y]):return true
		for crease in a:
			for d in [-1,1]:
				if not a.keys().any(func(y):return (y-crease)*d>0):continue
				var b={}
				for y in a:
					var z=y if (y-crease)*d>0 else 2*crease+d-y
					b[z]=b.get(z,0)+a[y]
				queue.append(b)
	return false
