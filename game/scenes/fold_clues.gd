extends RefCounted
## Text only. The solver owns the move, the player decides when to reveal it.
const Rules = preload("res://board/fold_rules.gd")
const OPENING := {
	"forest_001":"虚线框里，正好放得下几格青纸？",
	"forest_002":"同一张纸，换个起点会带动几格？",
	"forest_003":"圆圈和菱形挤在一起，那里要放几张纸？",
	"forest_004":"倒木旁的空隙，容得下多宽的纸？",
	"forest_005":"看看木桥最窄的地方，纸能整张通过吗？",
	"forest_006":"对照终点，多出来的纸角可以去哪儿？",
	"forest_007":"咔嚓夹只咬一格。哪片枝叶需要修剪？",
	"forest_008":"找不到终点的那张纸，能帮谁开路？",
	"forest_009":"顺着藤蔓找一找，哪段倒木可以沉下去？",
	"forest_010":"有几种颜色需要归位？剩下的纸能做什么？",
	"ocean_001":"先从终点倒推，转过四分之一圈前是什么形状？",
	"ocean_002":"从哪边折入，才能被甩到对岸？",
	"ocean_003":"从哪儿折，才能让两排纸一起跨过虚线？",
	"ocean_004":"剪刀遇到礁石会停，哪里还会连着？",
	"ocean_005":"逆时针甩出后，哪一角能单独折？",
	"ocean_006":"从终点往回数，浪最多能送几格？",
	"ocean_007":"哪一处礁石能让纸提前靠岸？",
	"ocean_008":"潮水退去时，纸会横跨哪段剪切线？",
	"ocean_009":"沿着水道看，哪张纸会被另一张推到？",
	"ocean_010":"漩涡把纸送上浪格后，浪会把它送到哪里？",
	"sky_001":"远处的云岛上，需要几格纸穿过星门？",
	"sky_002":"两座岛上的纸，能沿同一条折痕翻动吗？",
	"sky_003":"入口能跟着纸走，出口会留在哪里？",
	"sky_004":"顺着风向看，路上还有谁会被吹动？",
	"sky_005":"断崖也能帮忙。哪张纸需要先停下？",
	"sky_006":"看看雷云旁边的纸角，少一格会有什么变化？",
	"sky_007":"纸轮转过四分之一圈，长边会朝哪边？",
	"sky_008":"云朵弹起时，纸轮还会再转一次。",
	"sky_009":"纸轮上除了纸，还有什么会跟着转？",
	"sky_010":"两翼要在云间相会，入口要先经过哪里？",
	"forest_challenge_01":"有终点的纸，在归位前也能替同伴开路。",
	"forest_challenge_02":"同一个咔嚓夹，能修剪几种颜色的纸？",
	"ocean_challenge_01":"哪两张纸可以叠在一起，搭同一波浪？",
	"ocean_challenge_02":"橙纸竖着，终点却横着。谁能帮它转向？",
	"sky_challenge_01":"云朵弹起的那一刻，风纹格上会出现什么？",
	"sky_challenge_02":"入口会移动，出口却只有一个。怎样再用一次？",
}


static func depth(id: String) -> int:
	match id:
		"forest_001": return 1
		"forest_002", "forest_003": return 2
	return 3


static func dead_end(session) -> String:
	var counts := [0, 0, 0, 0]
	for stack in session.state.stacks.values():
		for paper in stack:
			counts[paper] += 1
	for id in session.goals.size():
		if counts[id] < session.goals[id].size():
			return "%s剩下的格数不够盖满终点了。" % Rules.LABELS[id]
	return "这条折法走不通了，试试退回之前的局面。"


static func describe(id: String, session, hint: Dictionary) -> Dictionary:
	var fold: Dictionary = session.preview(hint.paper, hint.cell, hint.direction)
	var clues := _context(id, session, hint, fold)
	if session.history.is_empty() and OPENING.has(id):
		clues[0] = OPENING[id]
	if depth(id) == 2 and session.history.is_empty():
		clues[1] = clues[0]
	return {"idea":clues[0], "observation":clues[1], "devices":clues[2]}


static func _context(id: String, session, hint: Dictionary, fold: Dictionary) -> Array:
	var state: Dictionary = session.state
	var paper: int = hint.paper
	var name: String = Rules.LABELS[paper]
	var cells: Array = []
	if id == "sky_005" and session.history.is_empty():
		return [OPENING[id], "看看%s伸出的纸角和断崖的位置。" % name, state.wall_edges.keys()]
	if id == "ocean_challenge_02":
		if fold.has("wave_turn"):
			return ["同一股浪，能把两张纸送往不同的机关。", "让青纸启动海浪，橙纸就能借浪入涡。", [state.wave.cell,fold.wave_turn.contact]]
		if state.turntable.phase == 0:
			match paper:
				0: return ["青纸要先借漩涡转向。", "收起青纸最左边的纸角，给入水做准备。", cells]
				1: return ["橙纸要留一截，才能推到紫纸。", "先把橙纸下端收短一格。", cells]
				2: return ["紫纸可以搭橙纸的便车。", "让紫纸排成竖列，等橙纸把它推向终点。", cells]
				3: return ["紫纸靠岸前，需要给它腾出位置。", "把黄纸向右收，留出紫纸的终点。", cells]
	if fold.has("wave_turn"):
		return ["海浪送进漩涡的纸也会被甩出。", "顺着浪的方向转四分之一圈，看看纸会落在哪边。", [state.wave.cell,fold.wave_turn.contact]]
	if fold.has("turn"):
		var rotor: Dictionary = state.turntable
		if rotor.button == Rules.NONE:
			cells.append(fold.turn.contact if rotor.get("eject", false) else rotor.pivot)
			if fold.has("wave"):
				cells.append(state.wave.cell)
				return ["旋转结束时，哪一格会接上浪？", "留意%s转过后的形状和浪格。" % name, cells]
			if fold.get("cut_count", 0) > 0:
				return ["旋转后，纸会在哪儿被剪开？", "对照%s转动后的轮廓和剪切线。" % name, cells]
			if rotor.get("eject", false):
				return ["折入方向也会跟着转四分之一圈。", "看看%s离水后落在哪一边。" % name, cells]
			return ["新纸入水，碰到水域的纸都会转。", "看看%s和水域交界的纸边。" % name, cells]
		cells.append(rotor.button)
		var held: bool = state.stacks.has(rotor.button)
		var idea := "云朵弹起来，也会带动纸轮。" if held else "哪些纸能一起随纸轮转动？"
		if fold.has("wave"):
			cells.append(state.wave.cell)
			idea = "纸轮转完，哪张纸会碰到风纹？"
		return [idea, "看看%s离开云朵后会怎样。" % name if held else "留意%s和云朵压板的距离。" % name, cells]
	if fold.has("wave"):
		var wind: bool = id.begins_with("sky_")
		var force := "阵风" if wind else "海浪"
		var idea := "沿着箭头看，途中还有纸或障碍吗？"
		if fold.get("cut_count", 0) > 0:
			idea = "浪会把哪部分纸推到剪切线上？"
		cells.append(state.wave.cell)
		if fold.wave.blocked_edge != Vector4i.ZERO:
			cells.append(fold.wave.blocked_edge)
		return [idea, "对照%s的位置和%s能推的距离。" % [name,force], cells]
	if fold.transfer_from != Rules.NONE:
		return ["只有落进入口的格子会穿过星门。", "看看%s的哪一部分需要去出口。" % name, [state.entry,state.exit]]
	if paper == state.portal_owner and fold.state.entry != state.entry:
		return ["入口能移动，出口的位置固定。", "看看%s上的星门能落在哪儿。" % name, [state.entry]]
	if fold.get("cut_count",0) > 0:
		return ["剪掉一段连接，纸就一定分开了吗？", "看看%s会跨过哪一段剪切线。" % name, cells]
	if not fold.cuts.is_empty():
		return ["少掉一格，轮廓会更接近目标吗？", "对照%s的纸角和裁剪位置。" % name, [state.cutter]]
	if fold.steps.back().kind == "vine":
		for plate in state.plates:
			if not plate.open and fold.state.stacks.has(plate.cell):
				cells.append(plate.cell)
		return ["顺着藤蔓找找能打开的通路。", "看看%s和年轮压板的位置。" % name, cells]
	if state.stacks[hint.cell].back() != paper:
		return ["露出的折角下面还藏着一张纸。", "在重叠处找找%s。" % name, cells]
	if paper in state.get("helpers", {}):
		return ["没有终点的纸也能改变局面。", "想想%s能给其他纸留出什么空间。" % name, cells]
	var missing := 0
	for cell in session.goals[paper]:
		if paper not in state.stacks.get(cell, []):
			missing += 1
	if missing == 0:
		return ["终点盖满了，还有纸留在框外吗？", "对照%s和同色虚线框的轮廓。" % name, cells]
	if hint.remaining == 1:
		return ["最后一折，要让纸刚好填满空位。", "看看%s还缺哪些同色终点。" % name, cells]
	for move in fold.moves:
		if paper in state.stacks.get(move.to, []):
			return ["同色纸叠在一起，能缩小占地。", "看看%s的哪些部分能叠在一起。" % name, cells]
	return ["换一条折痕，能让纸边离终点更近吗？", "比较%s的轮廓和空着的同色终点。" % name, cells]
