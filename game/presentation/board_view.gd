extends Control

const Rules = preload("res://board/fold_rules.gd")
const FoldRenderer = preload("res://presentation/fold_renderer.gd")
const BoardFeedback = preload("res://presentation/board_feedback.gd")
const PAPER := [Color("#386B55"), Color("#914A27")]
const PALE := [Color("#A8D8BA"), Color("#F4B580")]
const TARGET := PAPER
const INK := Color("#59463D")
const VIOLET := Color("#765399")
const RED := Color("#A64F45")
const EDGE := Color("#E5D2B7")
const CELL_TEX = preload("res://assets/board_pixel/cell.png")
const PAPER_TEX = [
	[preload("res://assets/board_pixel/paper_cyan_0.png"),
		preload("res://assets/board_pixel/paper_cyan_1.png"),
		preload("res://assets/board_pixel/paper_cyan_2.png")],
	[preload("res://assets/board_pixel/paper_orange_0.png"),
		preload("res://assets/board_pixel/paper_orange_1.png"),
		preload("res://assets/board_pixel/paper_orange_2.png")],
]
const GOAL_TEX = [preload("res://assets/board_pixel/goal_cyan.png"), preload("res://assets/board_pixel/goal_orange.png")]
const GOAL_FILL = [preload("res://assets/board_pixel/goal_fill_cyan.png"), preload("res://assets/board_pixel/goal_fill_orange.png")]
const GOAL_OVER = [preload("res://assets/board_pixel/goal_on_paper_cyan.png"), preload("res://assets/board_pixel/goal_on_paper_orange.png")]
const DUAL_TEX = preload("res://assets/board_pixel/goal_dual.png")
const DUAL_FILL = preload("res://assets/board_pixel/goal_fill_dual.png")
const DUAL_OVER = preload("res://assets/board_pixel/goal_dual_on_paper.png")
const GHOST_TEX = [preload("res://assets/board_pixel/ghost_cyan.png"), preload("res://assets/board_pixel/ghost_orange.png")]
const CUTTER_TEX = preload("res://assets/board_pixel/cutter.png")
const CUT_HIT_TEX = preload("res://assets/board_pixel/cut_hit.png")
const ENTRY_TEX = preload("res://assets/board_pixel/portal_fixed.png")
const MOVING_TEX = preload("res://assets/board_pixel/portal_moving.png")
const EXIT_TEX = preload("res://assets/board_pixel/portal_exit.png")
const FRAME_TEX = preload("res://assets/board_pixel/board_frame.png")
const SELECT_TEX = preload("res://assets/board_pixel/selected.png")
const INVALID_TEX = preload("res://assets/board_pixel/invalid.png")
const HINT_TEX = preload("res://assets/board_pixel/hint.png")
const LAYER_TEX = [preload("res://assets/board_pixel/layer_cyan.png"), preload("res://assets/board_pixel/layer_orange.png")]
var frame_style := StyleBoxTexture.new()
var state: Dictionary = {}
var goals: Array = []
var selected := Rules.NONE
var direction := Vector2i.ZERO
var preview: Dictionary = {}
var animation: Dictionary = {}
var pending_fold: Dictionary = {}
var animation_time := 0.0
var animation_duration := FoldRenderer.BASE_TIME
var animation_landing := FoldRenderer.FOLD_END
var ordinary_fold_motion_seconds := FoldRenderer.BOOK_MOTION_TIME
var animation_start_angle := 0.0
var animation_start_velocity := 0.0
var motion = preload("res://presentation/fold_motion.gd").new()
var fold_profile := Callable()
var moving_decal_bounds := Rect2()
var fold_projection := FoldRenderer.PROJECTION
var fold_crease_shadow := FoldRenderer.CREASE_SHADOW
var drag_lift := 0.0
var paper := Rules.AUTO
var tutorial_cell := Rules.NONE
var help_cell := Rules.NONE
var help_paper := Rules.AUTO
var help_direction := Vector2i.ZERO


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame_style.texture = FRAME_TEX
	frame_style.set_texture_margin(SIDE_LEFT, 12)
	frame_style.set_texture_margin(SIDE_TOP, 12)
	frame_style.set_texture_margin(SIDE_RIGHT, 12)
	frame_style.set_texture_margin(SIDE_BOTTOM, 16)
	resized.connect(queue_redraw)


func _process(delta: float) -> void:
	if motion.advance(delta):
		queue_redraw()


func tile() -> float:
	var grid: Vector2i = state.get("size", Vector2i(7, 6))
	return minf((size.x - 16.0) / grid.x, (size.y - 16.0) / grid.y)


func board_rect() -> Rect2:
	var extent := Vector2(state.get("size", Vector2i(7, 6))) * tile()
	return Rect2((size - extent) / 2.0, extent)


func _cell_rect(cell: Vector2i, inset: float = 0.0) -> Rect2:
	return Rect2(board_rect().position + Vector2(cell) * tile(), Vector2.ONE * tile()).grow(-inset)


func _center(cell: Vector2i) -> Vector2:
	return _cell_rect(cell).get_center()


func _draw() -> void:
	if state.is_empty() or tile() <= 0:
		return
	var board := board_rect()
	var card := board.grow(8)
	draw_style_box(frame_style, card)
	for y in state.size.y:
		for x in state.size.x:
			var cell_rect := Rect2(board.position + Vector2(x, y) * tile(), Vector2.ONE * tile())
			draw_texture_rect(CELL_TEX, cell_rect, false)
	draw_rect(board.grow(1), EDGE, false, 1.0)
	moving_decal_bounds = Rect2()
	var stacks: Dictionary = state.stacks
	var entry: Vector2i = state.entry
	var visible_fold: Dictionary = motion.shown
	var lifting: bool = motion.angle > 0.0 and not visible_fold.is_empty()
	if not animation.is_empty() and animation_time >= animation_landing:
		stacks = _landed_stacks(stacks)
		entry = animation.state.entry
	elif lifting:
		stacks = FoldRenderer.lift_stacks(stacks, visible_fold)
		if visible_fold.has("entry_from"):
			entry = Rules.NONE
	_draw_goal_fills(stacks)
	_draw_papers(stacks)
	_draw_goals(stacks, entry)
	_draw_devices(entry)
	if not pending_fold.is_empty():
		_draw_landing_preview(pending_fold)
	if lifting:
		_draw_fold(visible_fold, motion.angle)

	if selected == Rules.NONE and animation.is_empty():
		if help_cell != Rules.NONE:
			_draw_guide(help_cell, TARGET[help_paper] if help_paper in [0, 1] else INK, help_direction)
		elif tutorial_cell != Rules.NONE:
			_draw_guide(tutorial_cell, TARGET[Rules.CYAN], Vector2i.RIGHT)
	if selected != Rules.NONE:
		var invalid: bool = not preview.is_empty() and not preview.valid
		draw_texture_rect(INVALID_TEX if invalid else SELECT_TEX, _cell_rect(selected), false)
	_draw_preview()
	_draw_animation()
	if lifting or (not animation.is_empty() and animation_time < animation_landing):
		for cell: Vector2i in goals[0]:
			_draw_goal_cell(cell, true, moving_decal_bounds)
		for cell: Vector2i in goals[1]:
			if not goals[0].has(cell):
				_draw_goal_cell(cell, true, moving_decal_bounds)


func _draw_guide(cell: Vector2i, color: Color, dir: Vector2i) -> void:
	var r := _cell_rect(cell, 2)
	draw_texture_rect(HINT_TEX, r, false)
	draw_rect(r.grow(-4), color, false, 1)
	if dir == Vector2i.ZERO:
		return
	var center := r.get_center() + Vector2(0, -tile() * 0.24)
	var along := Vector2(dir)
	var across := along.orthogonal()
	var tip := center + along * 8
	var shoulder := center + along * 3
	draw_line(center - along * 8, tip, INK, 3, false)
	draw_polyline(PackedVector2Array([shoulder - across * 5, tip, shoulder + across * 5]), INK, 3, false)


func _top_at(stacks: Dictionary, cell: Vector2i) -> int:
	var stack: Array = stacks.get(cell, [])
	return Rules.AUTO if stack.is_empty() else int(stack.back())


func _paper_texture(id: int, cell: Vector2i) -> Texture2D:
	return PAPER_TEX[id][posmod(cell.x + cell.y * 2, 3)]


func _draw_goal_fills(stacks: Dictionary) -> void:
	for y in state.size.y:
		for x in state.size.x:
			var cell := Vector2i(x, y)
			if _top_at(stacks, cell) != Rules.AUTO:
				continue
			var cyan: bool = goals[0].has(cell)
			var orange: bool = goals[1].has(cell)
			if cyan and orange:
				draw_texture_rect(DUAL_FILL, _cell_rect(cell), false)
			elif cyan or orange:
				draw_texture_rect(GOAL_FILL[0 if cyan else 1], _cell_rect(cell), false)


func _draw_papers(stacks: Dictionary) -> void:
	# Draw visible paper surfaces according to actual stack order, never color order.
	for cell: Vector2i in stacks:
		var id := _top_at(stacks, cell)
		var r := _cell_rect(cell)
		draw_texture_rect(_paper_texture(id, cell), r, false)
		if _top_at(stacks, cell + Vector2i.RIGHT) == id:
			draw_rect(Rect2(r.end.x - 1, r.position.y, 1, r.size.y), PAPER[id].lerp(PALE[id], 0.78))
		if _top_at(stacks, cell + Vector2i.DOWN) == id:
			draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), PAPER[id].lerp(PALE[id], 0.78))
	for cell: Vector2i in stacks:
		_draw_paper_outline(stacks, cell, _top_at(stacks, cell))


func _draw_goals(stacks: Dictionary, entry: Vector2i) -> void:
	for y in state.size.y:
		for x in state.size.x:
			var cell := Vector2i(x, y)
			var covered: bool = _top_at(stacks, cell) != Rules.AUTO \
				or cell == entry or cell == state.exit or cell == state.cutter
			_draw_goal_cell(cell, covered)
	# Keep lower-layer identity above the goal overlay, at the lower right.
	for cell: Vector2i in stacks:
		var stack: Array = stacks[cell]
		if stack.size() == 2:
			var r := _cell_rect(cell)
			var t := tile()
			var tab := Rect2(r.end - Vector2(t * 0.42, t * 0.38), Vector2(t * 0.38, t * 0.34))
			draw_texture_rect_region(LAYER_TEX[int(stack.front())], tab, Rect2(0, 0, 9, 8))


func _draw_goal_cell(cell: Vector2i, covered: bool, avoid := Rect2()) -> void:
	var cyan: bool = goals[0].has(cell)
	var orange: bool = goals[1].has(cell)
	if not cyan and not orange:
		return
	var texture: Texture2D
	if cyan and orange:
		texture = DUAL_OVER if covered else DUAL_TEX
	else:
		var id := 0 if cyan else 1
		texture = GOAL_OVER[id] if covered else GOAL_TEX[id]
	var rect := _cell_rect(cell)
	var blocked := rect.intersection(avoid)
	if not blocked.has_area():
		draw_texture_rect(texture, rect, false)
		return
	# Draw the goal around the moving entrance, preserving its central symbol.
	var visible := [
		Rect2(rect.position, Vector2(rect.size.x, blocked.position.y - rect.position.y)),
		Rect2(Vector2(rect.position.x, blocked.end.y), Vector2(rect.size.x, rect.end.y - blocked.end.y)),
		Rect2(Vector2(rect.position.x, blocked.position.y),
			Vector2(blocked.position.x - rect.position.x, blocked.size.y)),
		Rect2(Vector2(blocked.end.x, blocked.position.y), Vector2(rect.end.x - blocked.end.x, blocked.size.y))
	]
	var scale := texture.get_size() / rect.size
	for part: Rect2 in visible:
		if part.has_area():
			var source := Rect2((part.position - rect.position) * scale, part.size * scale)
			draw_texture_rect_region(texture, part, source)


func _device_rect(cell: Vector2i, ratio: float = 0.60) -> Rect2:
	var n := maxf(1.0, tile() * ratio)
	return Rect2(_center(cell) - Vector2.ONE * n / 2.0, Vector2.ONE * n)


func _draw_devices(entry: Vector2i) -> void:
	if state.cutter != Rules.NONE:
		draw_texture_rect(CUTTER_TEX, _cell_rect(state.cutter, tile() * 0.08), false)
	if state.exit != Rules.NONE:
		_draw_exit(state.exit)
	if entry != Rules.NONE:
		_draw_entry(entry)


func _draw_entry(cell: Vector2i) -> void:
	var fixed: bool = state.portal_owner == Rules.FIXED_PORTAL
	draw_texture_rect(ENTRY_TEX if fixed else MOVING_TEX, _device_rect(cell), false)


func _draw_exit(cell: Vector2i) -> void:
	draw_texture_rect(EXIT_TEX, _device_rect(cell, 0.64), false)


func _draw_preview() -> void:
	if preview.is_empty():
		return
	var stroke := VIOLET if preview.valid else RED
	var center := _center(selected)
	var offset := Vector2(direction) * tile() * 0.5
	for move: Dictionary in preview.moves:
		var source := _cell_rect(move.from, 2)
		if direction.x != 0:
			var edge_x := source.end.x if direction.x > 0 else source.position.x
			if absf(edge_x - center.x - offset.x) <= 3:
				draw_line(Vector2(edge_x, source.position.y), Vector2(edge_x, source.end.y), stroke, 3, false)
		else:
			var edge_y := source.end.y if direction.y > 0 else source.position.y
			if absf(edge_y - center.y - offset.y) <= 3:
				draw_line(Vector2(source.position.x, edge_y), Vector2(source.end.x, edge_y), stroke, 3, false)
		if not Rect2i(Vector2i.ZERO, state.size).has_point(move.to):
			continue
		draw_texture_rect(GHOST_TEX[paper] if preview.valid else INVALID_TEX, _cell_rect(move.to, 0.0), false)
	for cell: Vector2i in preview.cuts:
		draw_texture_rect(CUT_HIT_TEX, _cell_rect(cell), false)
	if preview.transfer_from != Rules.NONE:
		_transfer_line(preview.transfer_from, preview.transfer_to)


func _landed_stacks(stacks: Dictionary) -> Dictionary:
	if animation.transfer_from == Rules.NONE:
		return animation.state.stacks
	# Restore the exit as it looked before the travelling cell arrives.
	var landed: Dictionary = animation.state.stacks.duplicate()
	var exit: Vector2i = animation.transfer_to
	var stack: Array = stacks.get(exit, []).duplicate()
	for move: Dictionary in animation.moves:
		if move.to == exit and move.final == exit and move.to != animation.transfer_from:
			stack.erase(animation.paper)
			stack.append(animation.paper)
	if stack.is_empty():
		landed.erase(exit)
	else:
		landed[exit] = stack
	return landed


func configure_fold_timing(fold: Dictionary) -> void:
	animation_duration = FoldRenderer.duration(fold)
	animation_landing = FoldRenderer.FOLD_END
	if ordinary_fold_motion_seconds > 0.0 and fold.cuts.is_empty() and fold.transfer_from == Rules.NONE:
		var feedback_time := FoldRenderer.BASE_TIME * (1.0 - FoldRenderer.FOLD_END)
		animation_duration = ordinary_fold_motion_seconds + feedback_time
		animation_landing = ordinary_fold_motion_seconds / animation_duration


func _draw_animation() -> void:
	if animation.is_empty():
		return
	if animation_time < animation_landing:
		var step := animation_time / animation_landing
		var angle := FoldRenderer.landing_angle(animation_start_angle, animation_start_velocity, step,
			animation_duration * animation_landing)
		_draw_landing_preview(animation)
		_draw_fold(animation, angle, smoothstep(0.78, 1.0, step))
	else:
		BoardFeedback.draw(self, animation, inverse_lerp(animation_landing, 1.0, animation_time))


func _draw_landing_preview(fold: Dictionary) -> void:
	for move: Dictionary in fold.moves:
		var texture: Texture2D = CUT_HIT_TEX if move.to in fold.cuts else GHOST_TEX[fold.paper]
		draw_texture_rect(texture, _cell_rect(move.to), false, Color(1.0, 1.0, 1.0, 0.65))


func _draw_fold(fold: Dictionary, angle: float, flatten := 0.0) -> void:
	moving_decal_bounds = FoldRenderer.draw(self, fold, angle, fold.buried, flatten,
		fold_profile, fold_projection, fold_crease_shadow)


func _transfer_line(from: Vector2i, to: Vector2i) -> void:
	draw_dashed_line(_center(from), _center(to), VIOLET, 2.5, 6)
	_draw_entry(from)
	_draw_exit(to)


func _draw_paper_outline(stacks: Dictionary, cell: Vector2i, id: int) -> void:
	var thick := maxf(2.0, floorf(tile() / 16.0))
	var light := Color("#D9EDCE") if id == Rules.CYAN else Color("#FAD8B1")
	var shade := Color("#76A88D") if id == Rules.CYAN else Color("#C88D5B")
	var r := _cell_rect(cell)
	var sides := {
		Vector2i.UP: Rect2(r.position, Vector2(r.size.x, thick)),
		Vector2i.DOWN: Rect2(r.position + Vector2(0, r.size.y - thick), Vector2(r.size.x, thick)),
		Vector2i.LEFT: Rect2(r.position, Vector2(thick, r.size.y)),
		Vector2i.RIGHT: Rect2(r.position + Vector2(r.size.x - thick, 0), Vector2(thick, r.size.y)),
	}
	for dir: Vector2i in sides:
		if _top_at(stacks, cell + dir) == id:
			continue
		var edge: Rect2 = sides[dir]
		draw_rect(edge, INK)
		edge.position -= Vector2(dir) * thick
		draw_rect(edge, light if dir in [Vector2i.UP, Vector2i.LEFT] else shade)
