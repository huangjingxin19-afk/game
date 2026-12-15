extends SceneTree
## Offline only. Missing keys are dead ends only after a complete search.
const S = preload("res://tests/hint_solver.gd")
const H = preload("res://board/hint_table.gd")
const R = preload("res://board/fold_rules.gd")
const C = preload("res://levels/challenges/challenge_catalog.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for branch in 3:
		for level in C.pair(branch):
			if not args.is_empty() and not level.id in args:
				continue
			if not bake(level):
				quit(1)
				return
	quit()

# Without rotation, teleport or translation each fold maps an entire row/column
# to at most one other row/column. A collapsed axis cannot move again.
static func possible(state: Dictionary, goals: Array) -> bool:
	if not state.has("plates"):
		return true
	for p in goals.size():
		if goals[p].is_empty():
			continue
		var axes := [{},{}]
		for cell in state.stacks:
			if p in state.stacks[cell]:
				axes[0][cell.x] = true
				axes[1][cell.y] = true
		for axis in 2:
			var needed := {}
			for goal in goals[p]:
				needed[goal[axis]] = true
			if needed.size()>axes[axis].size() or (axes[axis].size()==1 and not axes[axis].has(goals[p][0][axis])):
				return false
	return true

# For equivalent shortest routes, demonstrate an adjustment with the cloud held.
# Never substitute an unverified step or make any other state depend on history.
static func prefer(level: Dictionary, entries: Dictionary) -> bool:
	if level.id!="sky_challenge_01":
		return true
	var state: Dictionary = level.state
	for code in ["011R","021R","206U","102R","115U","113D","225L"]:
		var key := H.state_key(state)
		var move := [int(code[0]),int(code[1]),int(code[2]),"UDLR".find(code[3])]
		var f := R.resolve_fold(state,move[0],Vector2i(move[1],move[2]),R.DIRECTIONS[move[3]])
		if not f.valid or entries.get(H.state_key(f.state),[-1])[0]!=entries[key][0]-1:
			return false
		entries[key] = [entries[key][0]]+move
		state = f.state
	return R.matches(state,level.goals)

static func bake(level: Dictionary) -> bool:
	var start := Time.get_ticks_msec()
	var memory := OS.get_static_memory_usage()
	var solver := S.new(level.state,level.goals)
	solver.filter = possible
	var entries := solver.solve()
	var st: Dictionary = level.state
	var key := H.state_key(st)
	var minimum := int(entries.get(key,[-1])[0])
	print(level.id, " min=",minimum," searched=",solver._boards.size()," solved=",entries.size(),
		" ms=",Time.get_ticks_msec()-start," retained MiB=",snappedf((OS.get_static_memory_usage()-memory)/1048576.0,0.1))
	if minimum!=level.minimum or not prefer(level,entries):
		return false
	var route := []
	for i in minimum:
		var a: Array = entries[key]
		var r := R.resolve_fold(st,a[1],Vector2i(a[2],a[3]),R.DIRECTIONS[a[4]])
		route.append("%d%d%d%s"%[a[1],a[2],a[3],"UDLR"[a[4]]])
		print(route.back(),r.steps.map(func(step):return step.kind),r.cuts,r.transfer_from if r.transfer_from.x>=0 else "")
		st = r.state
		key = H.state_key(st)
		if not r.valid or not entries.has(key) or entries[key][0]!=minimum-i-1:
			return false
	if not R.matches(st,level.goals):
		return false
	var file := FileAccess.open(H.path_for(level),FileAccess.WRITE)
	file.store_string(JSON.stringify({"id":level.id,"layout_revision":level.layout_revision,"entries":entries}))
	print("bytes=",file.get_position())
	return minimum==level.minimum
