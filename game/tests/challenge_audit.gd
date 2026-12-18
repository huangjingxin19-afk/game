extends SceneTree
const C = preload("res://levels/challenges/challenge_catalog.gd")
const R = preload("res://board/fold_rules.gd")
const H = preload("res://board/hint_table.gd")
const EVENTS := ["cyan","orange","purple","gold","turn","push","cut","trim0","trim1","transfer","gate","chain","relay","release","layer","two_entries","middle","wave_launch"]

const REQUIRED := {
	"forest_challenge_01":["purple","gate","trim0"],
	"forest_challenge_02":["purple","gold","gate","trim0","trim1"],
	"ocean_challenge_01":["turn","layer","cut","push","purple"],
	"ocean_challenge_02":["chain","relay","wave_launch","cyan","orange","purple","gold"],
	"sky_challenge_01":["turn","release","push","purple"],
	"sky_challenge_02":["release","two_entries","middle","purple","gold"]
}
var failures := 0

func _initialize() -> void:
	for branch in 3:
		for level in C.pair(branch):
			if not OS.get_cmdline_user_args().is_empty() and level.id not in OS.get_cmdline_user_args():
				continue
			audit(level)
	quit(int(failures>0))

# Propagate the intersection of events across winning paths, including detours.
# Keep stack order, first transfer location and button occupancy in the graph.
func audit(level: Dictionary) -> void:
	var table := H.new([level])
	var entries: Dictionary = table.levels[0]
	var queue := [[level.state,0,R.NONE]]
	var seen := {}
	var cursor := 0
	var must := (1<<EVENTS.size())-1
	var wins := 0
	while cursor<queue.size():
		var item: Array = queue[cursor]
		cursor+=1
		var st: Dictionary = item[0]
		var bits: int = item[1]
		var stacks := []
		var keys: Array = st.stacks.keys()
		keys.sort()
		for cell in keys:
			stacks.append(st.stacks[cell])
		var key := H.state_key(st)+str(stacks)+str(item[2])
		if seen.has(key):
			if (seen[key]&bits)==seen[key]:
				continue
			bits &= seen[key]
		seen[key]=bits
		if R.matches(st,level.goals):
			wins+=1
			must &= bits
			continue
		if level.id=="ocean_challenge_02":
			var hint := table.suggest(0,st,[])
			if not hint.has("paper"):
				push_error("Missing storm hint: "+key)
				failures+=1
				continue
			var recommended := R.resolve_fold(st,hint.paper,hint.cell,hint.direction)
			if not recommended.valid or entries.get(H.state_key(recommended.state),[-1])[0]!=hint.remaining-1:
				push_error("Storm hint does not advance: "+key)
				failures+=1
		var used := {}
		for c in keys:
			for p in st.stacks[c]:
				for d in R.DIRECTIONS:
					var f := R.resolve_fold(st,p,c,d)
					if not f.valid:
						continue
					var target := H.state_key(f.state)
					if not entries.has(target):
						continue
					var action := str([p,d,c.x if d.x else c.y,target])
					if used.has(action):
						continue
					used[action]=true
					var mask: int = bits | (1<<p)
					var gate: Vector2i = item[2]
					if f.has("turn"):
						mask |= 16
						if st.turntable.button in st.stacks: mask |= 8192
					elif st.has("turntable") and st.turntable.button in st.stacks:
						mask |= 65536
					if f.has("wave"):
						mask |= 32
						for g in f.wave.groups:
							if not g.direct and g.distance>0: mask |= 4096
					if f.has("wave_turn") and f.steps.map(func(step):return step.kind)==["fold","turn","wave","turn","scissors"]:
						mask |= 1<<EVENTS.find("wave_launch")
					if f.get("cut_count",0)>0:
						mask |= 64
						if f.has("turn") and f.has("wave"): mask |= 2048
					if not f.cuts.is_empty() and p<2: mask |= 128<<p
					if f.transfer_from!=R.NONE and p==1:
						mask |= 512
						if gate!=R.NONE and gate!=f.transfer_from: mask |= 32768
						gate=f.transfer_from
					if f.steps.back().kind=="vine": mask |= 1024
					if st.stacks[table._visible_start(st,p,c,d)].back()!=p: mask |= 16384
					queue.append([f.state,mask,gate])
	var names := []
	for i in EVENTS.size():
		if must & (1<<i): names.append(EVENTS[i])
	print(level.id," winning visits ",wins," nodes ",seen.size()," required ",names)
	if wins==0 or not REQUIRED[level.id].all(func(event):return event in names):
		push_error("Missing required interaction: "+level.id)
		failures+=1
