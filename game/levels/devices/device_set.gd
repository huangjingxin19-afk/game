extends RefCounted
## Normalize both authoring formats before constructing the runtime grid.
const Rules = preload("res://board/fold_rules.gd")
const NONE := Vector2i(-1,-1)


static func compile(level: Resource, state: Dictionary) -> Dictionary:
	var spec := {"wall_segments":[], "turn_pivot":NONE, "turn_button":NONE,
		"turn_clockwise":true, "cutter":NONE, "entry":NONE, "exit":NONE, "portal_owner":Rules.CYAN,
		"scissors_start":NONE, "scissors_direction":Vector2i.RIGHT, "trigger_range":-1}
	var ids := {}
	var kinds := {}
	for key in spec:
		if not level.devices.is_empty() and level.get(key) != spec[key]:
			return {"error":"devices 不能与旧机关字段混用，冲突字段 " + key}
		if level.devices.is_empty():
			spec[key] = level.get(key)
	spec.plates = []
	spec.logs = {}
	for device in level.devices:
		if device == null or str(device.id).strip_edges().is_empty():
			return {"error":"机关及其 ID 均不能为空"}
		if ids.has(device.id):
			return {"error":"机关 ID 重复 " + str(device.id)}
		var kind: StringName = device.kind()
		if kind not in [&"wall",&"plate"] and kinds.has(kind):
			return {"error":"该机关当前只支持一个实例 " + str(kind)}
		var issue: String = device.collect(spec)
		if not issue.is_empty():
			return {"error":str(device.id) + " " + issue}
		if kind == &"wall":
			spec.logs[device.id] = spec.wall_segments.back()
		ids[device.id] = kind
		kinds[kind] = true

	for cell in [spec.cutter, spec.entry, spec.exit]:
		if cell != NONE and not Rules.Shape.is_valid_cell(state,cell):
			return {"error":"机关越界或落入空洞 " + str(cell)}
	if (spec.entry == NONE) != (spec.exit == NONE):
		return {"error":"传送入口、出口需要成对配置"}
	if spec.entry != NONE and spec.portal_owner not in [Rules.FIXED_PORTAL, Rules.CYAN, Rules.ORANGE]:
		return {"error":"传送入口归属无效"}
	for key in ["cutter","portal_owner","entry","exit"]:
		state[key] = spec[key]
	if not Rules.Walls.configure(state, spec.wall_segments):
		return {"error":"墙段无效或压住初始纸面"}
	var issue := preload("res://board/mechanisms/vine.gd").configure(state,spec)
	if not issue.is_empty():
		return {"error":issue}
	if not Rules.Turntable.configure(state, spec.turn_pivot, spec.turn_button, spec.turn_clockwise, spec.get("eject",false)):
		return {"error":"转盘区域或压板位置无效"}
	if spec.has("wave"):
		var hit: Vector2i = spec.wave.cell
		if not Rules.Shape.is_valid_cell(state,hit) or state.stacks.has(hit) or hit == spec.cutter:
			return {"error":"浪格必须位于未占用的有效格"}
		if spec.entry != NONE:
			return {"error":"海浪不支持与传送门混用"}
		state.wave = spec.wave
		if not state.has("links"):
			state.links = Rules.Paper.initial_links(state.stacks)
	if spec.scissors_start != NONE:
		if spec.scissors_direction not in Rules.DIRECTIONS or spec.trigger_range < -1:
			return {"error":"剪刀方向或感应距离无效"}
		state = Rules.Scissors.configure(state, spec.scissors_start, spec.scissors_direction, spec.trigger_range)
		if spec.get("new_crossing_only",false):
			state.scissors.new_crossing_only = true
		if Rules.Scissors.range_to_edge(state) == 0:
			return {"error":"剪刀起点或方向超出棋盘"}
	return {"state":state, "ids":ids}
