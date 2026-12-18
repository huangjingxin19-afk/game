extends RefCounted
## Short-lived visual feedback only. Never store it in a puzzle snapshot.
const Links = preload("res://board/paper_links.gd")
const DIRS = [Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN]
const NONE := Vector2i(-1,-1)
const OPEN_TIME := 1.15
const RETURN_TIME := 0.78
var pulse := 0.0
var reminder := false
var extras := {}
var focus := {}
var focus_time := 0.0
var ripple := 0.0
var preparing := ""
const MATCH_TIME := 0.48
var matched := {}
var match_time := 0.0
var bites := []
var observation := {}
var observation_devices: Array = []
var observation_time := 0.0
var observation_color := -1


func observe(state: Dictionary, paper: int, devices: Array) -> void:
	stop_observation()
	observation_time = OPEN_TIME
	observation_color = paper
	observation_devices = devices.duplicate()
	# Highlight every piece of this color, never the solver's starting cell.
	for pos in state.stacks:
		if paper in state.stacks[pos]:
			observation[pos] = true


func stop_observation() -> void:
	observation_time = 0.0
	observation.clear()
	observation_devices.clear()
	observation_color = -1


func lead(step: Dictionary, remaining: float) -> void:
	if remaining > 0.16 or not preparing.is_empty() or step.is_empty():
		return
	if step.kind == "turn":
		preparing = "turn"
	elif step.kind == "wave":
		preparing = "wave"
	elif step.kind == "scissors" and step.bites.any(func(b): return not b.colors.is_empty()):
		preparing = "scissors"
		bites = step.bites


func end_lead() -> void:
	preparing = ""
	bites = []


func clear() -> void:
	stop_observation()
	pulse = 0
	reminder = false
	extras.clear()
	focus.clear()
	matched.clear()
	match_time = 0.0
	focus_time = 0
	ripple = 0
	end_lead()


func advance(delta: float) -> bool:
	if match_time <= 0 and maxf(maxf(pulse, ripple), maxf(focus_time, observation_time)) <= 0:
		return false
	match_time = maxf(0, match_time - delta)
	observation_time = maxf(0, observation_time - delta)
	pulse = maxf(0, pulse - delta)
	ripple = maxf(0, ripple - delta)
	focus_time = maxf(0, focus_time - delta)
	return true


# Compare settled stacks, including passengers and shared targets.
func confirm_matches(before: Dictionary, state: Dictionary, goals: Array) -> bool:
	matched.clear()
	for id in goals.size():
		for cell in goals[id]:
			if id in state.stacks.get(cell, []) and id not in before.stacks.get(cell, []):
				matched[cell] = id if not matched.has(cell) else -1
	match_time = MATCH_TIME if not matched.is_empty() else 0.0
	return not matched.is_empty()


func settled(before: Dictionary, state: Dictionary, goals: Array, pushed := false) -> void:
	clear()
	if state.has("wave"):
		var hit: Vector2i = state.wave.cell
		if (pushed or before.stacks.has(hit)) and not state.stacks.has(hit):
			ripple = 0.42
	for id in goals.size():
		for cell in goals[id]:
			if id not in state.stacks.get(cell, []):
				return
	for cell in state.stacks:
		for id in state.stacks[cell]:
			if id not in state.get("helpers", {}) and not goals[id].has(cell):
				extras[cell] = true
	if not extras.is_empty():
		pulse = OPEN_TIME


func piece(state: Dictionary, cell: Vector2i, id: int) -> Dictionary:
	if id not in state.stacks.get(cell, []):
		return {}
	if state.has("links"):
		return Links.component(state.links[id], cell)
	var cells := {}
	for pos in state.stacks:
		if id in state.stacks[pos]:
			cells[pos] = true
	return cells


func outline(board: Control, cells: Dictionary, tint: Color) -> void:
	for cell: Vector2i in cells:
		var rect: Rect2 = board._cell_rect(cell, 1)
		for side in 4:
			if not cells.has(cell + DIRS[side]):
				board.draw_rect(board._paper_edge(rect, side, 3), tint)


func sheets(board: Control, stacks: Dictionary, lifting: bool) -> void:
	if lifting and board.selected != NONE:
		# Use only the still-visible stack under the lifted flap.
		for pos in stacks:
			if board.state.stacks.get(pos, []).size() > 1 and board.paper not in stacks[pos]:
				board.draw_rect(board._cell_rect(pos, 2), Color("#493c5326"))
		return
	if lifting or not board.animation.is_empty() or board.push != null or board.rotor.active:
		return
	var held: bool = board.selected != board.Rules.NONE
	if not held and focus_time <= 0:
		return
	var id: int = board.paper if held else board.chosen_layer
	var cells := piece(board.state, board.selected, id) if held else focus
	if cells.is_empty() or id < 0:
		return
	for cell in stacks:
		if stacks[cell].size() > 1 and not cells.has(cell):
			board.draw_rect(board._cell_rect(cell, 2), Color("#493c531c"))
		if cells.has(cell) and stacks[cell].back() != id:
			board.draw_rect(board._cell_rect(cell, 2), Color(board.PALE[id], 0.64))
	var lift := 0.0 if held else roundf(board.layer_lift)
	if lift > 0:
		var raised := {}
		for cell in cells:
			raised[cell] = [id]
		board.draw_set_transform(Vector2.UP * lift)
		board._draw_papers(raised)
	outline(board, cells, board.PAPER[id])
	if lift > 0:
		board.draw_set_transform(Vector2.ZERO)


func start_goals(restored := false) -> void:
	extras.clear()
	reminder = restored
	pulse = RETURN_TIME if restored else OPEN_TIME


func goal_strength(done: bool) -> float:
	if pulse <= 0 or not extras.is_empty():
		return 0.0
	var period := RETURN_TIME if reminder else OPEN_TIME / 2
	var elapsed := (RETURN_TIME if reminder else OPEN_TIME) - pulse
	if done and elapsed >= period:
		return 0.0
	return pow(sin(PI * elapsed / period), 2) * (0.34 if done else 1.0) * (0.62 if reminder else 1.0)


static func goal_frame(canvas: Control, box: Rect2, ink: Color, strength: float) -> void:
	if strength <= 0:
		return
	canvas.draw_rect(box.grow(-2), Color(ink, 0.065 * strength))
	canvas.draw_rect(box.grow(-1), Color("#fff9e4", strength), false, 3)
	canvas.draw_rect(box.grow(-2), Color(ink, 0.82 * strength), false, 1)


# Only resolved effects get an accent. Never infer a trigger from proximity:
# a rotating sheet can land on a wave before the scissors are checked.
static func trigger_cells(state: Dictionary, fold: Dictionary) -> Dictionary:
	var cells := {}
	if not fold.get("valid", false):
		return cells
	for cell in fold.get("cuts", []):
		cells[cell] = true
	if fold.get("transfer_from", NONE) != NONE:
		cells[fold.transfer_from] = true
		cells[fold.transfer_to] = true
	for step in fold.get("steps", []):
		match step.kind:
			"turn":
				var button: Vector2i = state.turntable.button
				if button != NONE:
					cells[button] = true
				elif fold.has("wave_turn") and is_same(step.data, fold.wave_turn):
					cells[step.data.contact] = true
				else:
					# Contact in the turn data can belong to another already
					# submerged layer. Only mark a newly arrived paper cell.
					for move in fold.moves:
						var size := 2 if state.turntable.get("eject",false) else 3
						var area := Rect2i(state.turntable.pivot-Vector2i.ONE,Vector2i(size,size))
						if move.final != NONE and area.has_point(move.final):
							cells[move.final] = true
							break
			"wave":
				cells[state.wave.cell] = true
			"vine":
				for index in step.indices:
					cells[state.plates[index].cell] = true
	# The crab already marks the exact severed edges, not whole cells.
	return cells


static func preview_accents(board: Control) -> void:
	if board.selected == board.Rules.NONE or not board.preview.get("valid", false):
		return
	var u := maxf(1,roundf(board.tile()/30.0))
	for cell: Vector2i in trigger_cells(board.state,board.preview):
		var box: Rect2 = board._marker_rect(cell)
		# Short side ticks leave corners for target badges, layers and wind grade.
		for d: Vector2i in DIRS:
			var axis := Vector2(d)
			var center := (box.get_center()+axis*(box.size*0.5-Vector2.ONE*(u+2))).round()
			var size := axis.orthogonal().abs()*roundf(board.tile()*0.26)+axis.abs()*u
			var tick := Rect2((center-size/2).round(),size)
			board.draw_rect(tick.grow(1),Color("935723"))
			board.draw_rect(tick,Color("ffed95"))


func foreground(board: Control, stacks: Dictionary) -> void:
	if match_time > 0:
		var strength := sin(PI * match_time / MATCH_TIME)
		for cell in matched:
			var id: int = matched[cell]
			var ink: Color = board.PAPER[id] if id >= 0 else Color("b67b37")
			goal_frame(board, board._marker_rect(cell).grow(-2), ink, strength)
	if preparing == "turn":
		var device: Dictionary = board.state.turntable
		if device.button != NONE:
			goal_frame(board, board._marker_rect(device.button), Color("947ead"), 0.9)
		# Two tangential chevrons mark the actual spin, including reverse vortices.
		var u := maxf(1, roundf(board.tile()/26))
		for side in [-1, 1]:
			var center: Vector2 = board.rotor.c + Vector2.UP * side * board.tile() * (0.78 if board.rotor.eject else 1.16)
			for border in [1, 0]:
				var ink := Color("515577" if board.rotor.sky else "366576") if border else Color("fff5ce")
				for i in range(-3, 4):
					var offset := Vector2((2-absi(i))*side*int(device.sign), i)
					var mark := Rect2((center + offset*u).round(), Vector2.ONE*2*u)
					board.draw_rect(mark.grow(border), ink)
	if observation_time > 0 and board.selected == board.Rules.NONE:
		var strength := sin(PI * observation_time / OPEN_TIME)
		outline(board, observation, Color(board.PAPER[observation_color], strength * 0.8))
		for pos in observation_devices:
			if pos is Vector4i:
				var origin: Vector2 = board.board_rect().position
				var a: Vector2 = origin + Vector2(pos.x, pos.y) * board.tile()
				var b: Vector2 = origin + Vector2(pos.z, pos.w) * board.tile()
				board.draw_line(a, b, Color("ffe294", strength * 0.82), 5)
			else:
				goal_frame(board, board._marker_rect(pos), Color("bc802d"), strength)
	if pulse > 0 and board.selected == board.Rules.NONE:
		if extras.is_empty():
			for color in board.goals.size():
				for cell in board.goals[color]:
					var ids: Array = board._goal_ids(cell)
					if ids.front() != color:
						continue
					var stack: Array = stacks.get(cell, [])
					var missing: int = ids.find_custom(func(id): return id not in stack)
					var ink: Color = board.PAPER[ids[maxi(0, missing)]]
					goal_frame(board, board._marker_rect(cell), ink, goal_strength(missing < 0))
		else:
			outline(board, extras, Color("ffeda9", pow(sin(pulse / OPEN_TIME * TAU), 2)))
	var idle: bool = board.animation.is_empty() and not board.rotor.active
	if board.state.has("wave") and board.push == null and (idle or preparing == "wave"):
		var wave: Dictionary = board.state.wave
		var p: Vector2 = board._center(wave.cell).round()
		var unit := maxf(1, roundf(board.tile()/24))
		if stacks.has(wave.cell) or preparing == "wave":
			var d := Vector2(wave.direction)
			var n := d.orthogonal()
			var ink := Color("567283cc")
			if preparing == "wave":
				ink = Color("fff5ce")
				goal_frame(board, board._marker_rect(wave.cell), Color("366576"), 0.9)
				board.draw_line(p-d*unit*5,p+d*unit*4,Color("366576"),unit*4)
				for side in [-1,1]:
					board.draw_line(p+d*unit*4,p+(d+n*side*3)*unit,Color("366576"),unit*4)
			for i in range(-3,4):
				var at: Vector2 = p + d * unit * (4 - abs(i)) + n * unit * i
				board.draw_rect(Rect2(at - Vector2.ONE * unit, Vector2.ONE * 2 * unit), ink)
			for i in range(-4,3):
				board.draw_rect(Rect2(p + d*i*unit - Vector2.ONE*unit, Vector2.ONE*2*unit), ink)
		if ripple > 0 or preparing == "wave":
			var fade := ripple / 0.42 if ripple > 0 else 1.0
			for i in 12:
				var offset: Vector2 = Vector2.RIGHT.rotated(i * TAU/12) * board.tile() * (0.55 - fade * 0.23)
				board.draw_rect(Rect2((p + offset).round(), Vector2.ONE * 2 * unit), Color("fff9dc", fade))
	if preparing == "scissors" and board.scissors.ocean:
		board.scissors.Crab.forecast(board, bites)
