extends Control

const Rules = preload("res://board/fold_rules.gd")
const FoldRenderer = preload("res://presentation/fold_renderer.gd")
const BoardFeedback = preload("res://presentation/board_feedback.gd")
const PAPER := [Color("#386B55"), Color("#914A27"), Color("#70548B"), Color("#946822")]
const PALE := [Color("#A8D8BA"), Color("#F4B580"), Color("#CDB9E2"), Color("#F5D680")]
const TARGET := PAPER
const INK := Color("#59463D")
const VIOLET := Color("#765399")
const RED := Color("#A64F45")
const CELL_COLORS := [Color("#FAEED9"), Color("#F2E3C9")]
const GRID_LINE := Color("#DEC9AB")
const GRID_JOINT := Color("#CFB999")
const PAPER_FLECK := Color("#C5A77F4D")
const FRAME_WOOD := Color("#D6B28A")
const FRAME_LIGHT := Color("#F4D9AC")
const FRAME_DEPTH := Color("#946849")
const FRAME_RECESS := Color("#9D7756")
const PAPER_HIGHLIGHT := [Color("#DDF0CF"), Color("#FFDCB5"), Color("#EDE1F6"), Color("#FFF2BA")]
const PAPER_DEPTH := [Color("#78AC91"), Color("#CA8956"), Color("#A28ABB"), Color("#CDA04D")]
const PAPER_CONTACT := Color("#5D42354D")
const PAPER_SHADOW := Color("#785B4336")
const PAPER_SHADOW_EDGE := Color("#785B4320")
const EDGE_DIRECTIONS := [Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN]
const GOAL_TEX = [preload("res://assets/board_pixel/goal_cyan.png"), preload("res://assets/board_pixel/goal_orange.png")]
const GOAL_FILL = [preload("res://assets/board_pixel/goal_fill_cyan.png"), preload("res://assets/board_pixel/goal_fill_orange.png")]
const GOAL_OVER = [preload("res://assets/board_pixel/goal_on_paper_cyan.png"), preload("res://assets/board_pixel/goal_on_paper_orange.png")]
const DUAL_FILL = preload("res://assets/board_pixel/goal_fill_dual.png")
const GHOST_TEX = [preload("res://assets/board_pixel/ghost_cyan.png"), preload("res://assets/board_pixel/ghost_orange.png")]
const CUTTER_TEX = preload("res://assets/board_pixel/cutter.png")
const ThemeCutter = preload("res://presentation/theme_cutter.gd")
const CUT_HIT_TEX = preload("res://assets/board_pixel/cut_hit.png")
const FRAME_TEX = preload("res://assets/board_pixel/board_frame.png")
const SELECT_TEX = preload("res://assets/board_pixel/selected.png")
const HINT_TEX = preload("res://assets/board_pixel/hint.png")
const PushMotion = preload("res://presentation/blower/push_motion.gd")
var push: PushMotion
var rotor := preload("res://presentation/turntable_art.gd").new()
var layers := preload("res://presentation/mechanism_layers.gd").new()
var vine := preload("res://presentation/vine_art.gd").new()
var wall_edge := Vector4i.ZERO
var wall_time := -1.0
var wave_clock := 0.0
var wave_motion := true
var scissors := preload("res://presentation/scissor_motion.gd").new()
const Platform = preload("res://presentation/platform_art.gd")
var platform := Platform.new()
var stage_art: Resource
var chosen_layer := Rules.AUTO
var tutorial_direction := Vector2i.RIGHT
var layer_lift := 0.0
var cell_colors := CELL_COLORS
var frame_style := StyleBoxTexture.new()
var paper_faces := _make_paper_faces()
var portal := preload("res://presentation/portal_art.gd").new()
var state: Dictionary = {}:
	set(value):
		if not is_same(value, state):
			wall_edge = Vector4i.ZERO
			wall_time = -1.0
		state = value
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
var obstruction := preload("block_feedback.gd").new()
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


func prepare_push(hit: Vector2i, heading: Vector2i, grade: int, color := Rules.AUTO) -> bool:
	clear_push()
	if stage_art == null or state.is_empty() or not animation.is_empty():
		return false
	var effect := PushMotion.new()
	if not effect.prepare(state, stage_art.id, hit, heading, grade, color):
		return false
	push = effect
	queue_redraw()
	return true


func clear_push() -> void:
	if push != null:
		push = null
		queue_redraw()


## A blocked flap lifts briefly on the near side and springs back, even
## while the player keeps dragging in the same direction.
func track_drag(fold: Dictionary, lift: float) -> void:
	drag_lift = lift if fold.get("valid", false) else 0.0
	if fold.has("blocked_edge"):
		if not is_same(preview, fold):
			wall_edge = fold.blocked_edge
			wall_time = 0.0
			motion.request(fold, 0.34)
		return
	motion.request(fold if drag_lift > 0.0 else {}, drag_lift)


func _process(delta: float) -> void:
	if wave_motion and state.has("wave") and push==null and is_visible_in_tree() and not state.stacks.has(state.wave.cell):
		var old_tick := floori(wave_clock*12)
		wave_clock += delta
		if old_tick != floori(wave_clock*12):
			queue_redraw()
	if obstruction.advance(delta):
		queue_redraw()
	if scissors.ocean and scissors.visible and not scissors.active and is_visible_in_tree():
		var frame := floori(scissors.idle_time*24)
		scissors.idle_time += delta
		var predicted := preview if not preview.is_empty() else animation
		var ready: bool = predicted.get("cut_count",0) > 0
		scissors.anticipation = move_toward(scissors.anticipation,1.0 if ready else 0.0,delta*6.0)
		if frame != floori(scissors.idle_time*24):
			queue_redraw()
	if state.has("turntable") and (rotor.active or is_visible_in_tree()):
		var frame := floori(rotor.clock * 24)
		rotor.advance(delta, preview.has("turn"))
		if rotor.active or frame != floori(rotor.clock * 24):
			queue_redraw()
	if wall_edge != Vector4i.ZERO:
		wall_time += delta
		if wall_time >= 0.12 and motion.wanted.has("blocked_edge"):
			motion.request({})
		if wall_time > 0.4 and not preview.has("blocked_edge"):
			wall_edge = Vector4i.ZERO
		if wall_time <= 0.4 + delta or wall_edge == Vector4i.ZERO:
			queue_redraw()
	if push != null:
		if not is_same(state, push.source) or not animation.is_empty():
			clear_push()
		elif push.advance(delta):
			queue_redraw()
	if motion.advance(delta):
		queue_redraw()
	if not is_visible_in_tree() or not _portal_flow_visible() or state.exit == Rules.NONE:
		return
	if portal.advance(delta):
		queue_redraw()


func _portal_flow_visible() -> bool:
	return not state.is_empty() and selected == Rules.NONE and motion.angle <= 0.0 \
		and pending_fold.is_empty() and animation.is_empty()


func uses_scenery() -> bool:
	return stage_art != null and stage_art.has_scenery() and size.y > 265


func tile() -> float:
	var grid: Vector2i = state.get("size", Vector2i(7, 6))
	# Leave room for the skyline and foreground without changing grid hit testing.
	var reserve := minf(188.0, size.y * 0.34) if uses_scenery() else 16.0
	# Keep short forest puzzles at the five-column scale without adding cells.
	var columns := maxi(5, grid.x) if uses_scenery() and stage_art.id == "forest" else grid.x
	return minf((size.x - 16.0) / columns, (size.y - reserve) / grid.y)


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
	_draw_board_surface(board_rect(), state.size)
	if state.has("turntable"):
		rotor.background(self)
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
	if state.has("wave"):
		preload("wave_art.gd").draw(self,wave_clock if wave_motion else 0.0)
	var visible := layers.sheets(self, stacks, entry, lifting)
	stacks = visible.stacks
	entry = visible.entry
	_draw_goals(stacks, entry)
	_draw_devices(entry)
	if chosen_layer != Rules.AUTO and animation.is_empty() and not lifting:
		for cell: Vector2i in stacks:
			if stacks[cell].size() < 2 or chosen_layer not in stacks[cell]:
				continue
			var marker := _marker_rect(cell).grow(-3)
			marker.position.y -= roundf(layer_lift)
			draw_rect(marker, Color("#fff9e4"), false, 5)
			draw_rect(marker, PAPER[chosen_layer], false, 3)
	if not pending_fold.is_empty():
		_draw_landing_preview(pending_fold)
	if lifting:
		_draw_fold(visible_fold, motion.angle)

	if selected == Rules.NONE and animation.is_empty():
		if help_cell != Rules.NONE:
			_draw_guide(help_cell, TARGET[help_paper] if help_paper in range(PAPER.size()) else INK, help_direction)
		elif tutorial_cell != Rules.NONE:
			_draw_guide(tutorial_cell, TARGET[Rules.CYAN], tutorial_direction)
	if selected != Rules.NONE:
		draw_texture_rect(SELECT_TEX, _cell_rect(selected), false)
	_draw_preview()
	_draw_animation()
	layers.foreground(self, stacks)
	if (lifting and not visible_fold.has("blocked_edge")) or (not animation.is_empty() and animation_time < animation_landing):
		var drawn := {}
		for group in goals:
			for cell: Vector2i in group:
				if not drawn.has(cell):
					drawn[cell] = true
					_draw_goal_cell(cell, true, moving_decal_bounds, stacks.get(cell, []))
	if scissors.ocean and state.has("scissors") and not scissors.active:
		var predicted: Dictionary = preview if not preview.is_empty() else animation
		if predicted.get("cut_count",0)>0:
			scissors.Crab.forecast(self,predicted.steps.back().bites)
	layers.obstacles(self)
	vine.draw(self)
	# Plates cover the sheet surface. Restore the corner cues above them.
	for plate in state.get("plates", []):
		var cell: Vector2i = plate.cell
		var ids := _goal_ids(cell)
		if ids.size() > 1:
			_shared_symbols(_marker_rect(cell), ids, stacks.get(cell, []), moving_decal_bounds)
		elif not ids.is_empty():
			_goal_symbols(_marker_rect(cell), ids)
		var stack: Array = stacks.get(cell, [])
		if stack.size() > 1:
			_layer_tabs(cell, stack)
	obstruction.draw(self)


func apply_art(art: Resource) -> void:
	clear_push()
	stage_art = art
	portal.configure(art.id)
	scissors.ocean = art.id == "ocean"
	if not scissors.active:
		scissors.park(state)
	frame_style.texture = art.frame
	cell_colors = [art.light_cell, art.dark_cell]
	queue_redraw()


func _draw_shaped_surface() -> void:
	# Draw the outline behind the cells, so inner cutouts reveal the scene background.
	var edges := Rules.Shape.get_boundary_edges(state)
	var outline: Color = stage_art.ink if uses_scenery() else FRAME_DEPTH
	var edge_fill: Color = stage_art.dark_cell.darkened(0.2) if uses_scenery() else FRAME_WOOD
	for edge in edges:
		var box := _cell_rect(Vector2i(edge.x, edge.y))
		draw_rect(box.grow(6), outline)
		draw_rect(box.grow(4), edge_fill)
	for y in state.size.y:
		for x in state.size.x:
			var cell := Vector2i(x, y)
			if not Rules.Shape.is_valid_cell(state, cell):
				continue
			var rect := _cell_rect(cell)
			rect = Rect2(rect.position.round(), rect.end.round() - rect.position.round())
			draw_rect(rect, cell_colors[(x+y)%2])
			for d: Vector2i in [Vector2i.RIGHT,Vector2i.DOWN]:
				if Rules.Shape.is_valid_cell(state, cell + d):
					var edge := SIDE_RIGHT if d.x else SIDE_BOTTOM
					draw_rect(_paper_edge(rect, edge, 1.0), GRID_LINE)
	for edge in edges:
		var normal := Vector2(edge.z, edge.w)
		var center := _center(Vector2i(edge.x, edge.y)) + normal * (tile()/2 + 1)
		var half := normal.orthogonal() * tile()/2
		draw_line(center-half, center+half, outline if uses_scenery() else FRAME_RECESS, 2.0)


func _draw_board_surface(board: Rect2, grid: Vector2i) -> void:
	if state.has("holes") and not state.holes.is_empty():
		_draw_shaped_surface()
		return
	var start := board.position.round()
	var end := board.end.round()
	var face := Rect2(start, end - start)
	if uses_scenery():
		platform.draw(self, face, stage_art)
	else:
		draw_style_box(frame_style, board.grow(8))
		draw_rect(face.grow(5), FRAME_WOOD)
		draw_rect(Rect2(start - Vector2(5, 6), Vector2(face.size.x + 10, 3)), FRAME_LIGHT)
		draw_rect(Rect2(start - Vector2(5, 3), Vector2(2, face.size.y + 4)), FRAME_LIGHT)
		draw_rect(Rect2(Vector2(end.x + 4, start.y - 3), Vector2(1, face.size.y + 5)), FRAME_DEPTH)
		draw_rect(Rect2(Vector2(start.x - 5, end.y + 2), Vector2(face.size.x + 10, 4)), FRAME_DEPTH)
		draw_rect(Rect2(Vector2(start.x - 4, end.y + 2), Vector2(face.size.x + 8, 1)), FRAME_WOOD)
		draw_rect(face.grow(2), FRAME_RECESS)
		for x in [start.x - 6, end.x + 3]:
			for y in [start.y - 6, end.y + 3]:
				draw_rect(Rect2(x, y, 3, 3), FRAME_DEPTH)
				draw_rect(Rect2(x, y, 2, 1), FRAME_LIGHT)

	var cell_size := tile()
	for y in grid.y:
		for x in grid.x:
			var origin := board.position + Vector2(x, y) * cell_size
			var cell := Rect2(origin.round(), (origin + Vector2.ONE * cell_size).round() - origin.round())
			draw_rect(cell, cell_colors[(x + y) % 2])
			var grain := posmod(x * 3 + y * 5, 7)
			var fleck := (cell.position + cell.size * Vector2(0.19 + grain * 0.04, 0.28)).round()
			draw_rect(Rect2(fleck, Vector2(2, 1)), PAPER_FLECK)
			fleck = (cell.position + cell.size * Vector2(0.78 - grain * 0.03, 0.73)).round()
			draw_rect(Rect2(fleck, Vector2.ONE), PAPER_FLECK)

	for x in range(1, grid.x):
		var line_x := roundf(board.position.x + x * cell_size)
		draw_rect(Rect2(line_x, start.y, 1, face.size.y), GRID_LINE)
	for y in range(1, grid.y):
		var line_y := roundf(board.position.y + y * cell_size)
		draw_rect(Rect2(start.x, line_y, face.size.x, 1), GRID_LINE)
		for x in range(1, grid.x):
			var line_x := roundf(board.position.x + x * cell_size)
			draw_rect(Rect2(line_x, line_y, 1, 1), GRID_JOINT)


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


static func _make_paper_faces() -> Array:
	var faces: Array = []
	for color: Color in PALE:
		var base := Image.create_empty(24, 24, false, Image.FORMAT_RGBA8)
		base.fill(color)
		var fiber := base.duplicate()
		fiber.fill_rect(Rect2i(5, 15, 3, 1), color.lerp(Color.WHITE, 0.27))
		var fleck := base.duplicate()
		fleck.fill_rect(Rect2i(16, 7, 2, 1), color.lerp(Color.WHITE, 0.24))
		fleck.set_pixel(10, 18, color.lerp(INK, 0.13))
		faces.append([ImageTexture.create_from_image(base), ImageTexture.create_from_image(fiber),
			ImageTexture.create_from_image(fleck)])
	return faces


func _paper_texture(id: int, cell: Vector2i) -> Texture2D:
	var grain := posmod(cell.x * 7 + cell.y * 11 + cell.x * cell.y, 5)
	return paper_faces[id][maxi(0, grain - 2)]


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
	var bounds := board_rect()
	for cell: Vector2i in stacks:
		var rect := _cell_rect(cell)
		# Paint the shadow before any paper so it only shows outside the footprint.
		draw_rect(Rect2(rect.position + Vector2(4, 5), rect.size).intersection(bounds), PAPER_SHADOW_EDGE)
		draw_rect(Rect2(rect.position + Vector2(2, 3), rect.size).intersection(bounds), PAPER_SHADOW)

	# Draw visible paper surfaces according to actual stack order, never color order.
	for cell: Vector2i in stacks:
		var id := _top_at(stacks, cell)
		var rect := _cell_rect(cell)
		draw_texture_rect(_paper_texture(id, cell), rect, false)
		var seam: Color = PAPER[id].lerp(PALE[id], 0.82)
		if _top_at(stacks, cell + Vector2i.RIGHT) == id:
			draw_dashed_line(Vector2(rect.end.x - 0.5, rect.position.y), rect.end - Vector2(0.5, 0),
				seam, 1.0, 4.0)
		if _top_at(stacks, cell + Vector2i.DOWN) == id:
			draw_dashed_line(Vector2(rect.position.x, rect.end.y - 0.5), rect.end - Vector2(0, 0.5),
				seam, 1.0, 4.0)
	for cell: Vector2i in stacks:
		_draw_paper_outline(stacks, cell, _top_at(stacks, cell))
	for cell: Vector2i in stacks:
		var stack: Array = stacks[cell]
		if stack.size() > 1:
			_draw_layer_contact(stacks, cell, stack.front())


func _draw_layer_contact(stacks: Dictionary, cell: Vector2i, lower: int) -> void:
	for side in EDGE_DIRECTIONS.size():
		var neighbor: Vector2i = cell + EDGE_DIRECTIONS[side]
		var exposed: Array = stacks.get(neighbor, [])
		if exposed.size() != 1 or exposed[0] != lower:
			continue
		var rect := _cell_rect(neighbor)
		var edge := (side + 2) % 4
		draw_rect(_paper_edge(rect, edge, 5.0), PAPER_SHADOW_EDGE)
		draw_rect(_paper_edge(rect, edge, 3.0), PAPER_CONTACT)


func _marker_rect(cell: Vector2i) -> Rect2:
	var rect := _cell_rect(cell)
	if state.has("wall_edges"):
		var margin := roundf(tile() * 0.14)
		for side in 4:
			var edge := Rules.Walls.between(cell, cell + EDGE_DIRECTIONS[side])
			if state.wall_edges.has(edge):
				rect = rect.grow_side(side, -margin)
	return rect


func _draw_goals(stacks: Dictionary, entry: Vector2i) -> void:
	for y in state.size.y:
		for x in state.size.x:
			var cell := Vector2i(x, y)
			var covered: bool = _top_at(stacks, cell) != Rules.AUTO \
				or cell == entry or cell == state.exit or cell == state.cutter
			_draw_goal_cell(cell, covered, Rect2(), stacks.get(cell, []))
	# Keep lower-layer identity above the goal overlay, at the lower right.
	for cell: Vector2i in stacks:
		var stack: Array = stacks[cell]
		if stack.size() > 1:
			_layer_tabs(cell, stack)


# Expose a strip of each buried sheet in physical order, bottom sheet lowest.
func _layer_tabs(cell: Vector2i, stack: Array) -> void:
	var box := _marker_rect(cell)
	var t := minf(box.size.x, box.size.y)
	var rim := maxf(1, roundf(t / 32.0))
	var end := (box.end - Vector2.ONE * rim).round()
	var count := stack.size() - 1
	var width := roundf(t * (0.46 if count == 1 else 0.56))
	# Stepped crease with a pale lip. Draw the bottom sheet last so it stays visible.
	for i in range(count - 1, -1, -1):
		var id: int = stack[i]
		var span := roundf(width * (i + 1) / count)
		var steps := maxi(3, roundi(span / maxf(2, t / 16)))
		var strips: Array[Rect2] = []
		for j in steps:
			var x := roundf(span * j / steps)
			var next := roundf(span * (j + 1) / steps)
			var pos := end - Vector2(span - x, next)
			var strip := Rect2(pos, Vector2(next - x, next))
			draw_rect(strip.grow(rim), INK)
			strips.append(strip)
		for strip in strips:
			draw_rect(strip, PALE[id])
			draw_rect(Rect2(strip.position, Vector2(strip.size.x, rim)), Color("#fff9e4"))
		draw_rect(Rect2(end - Vector2(span, rim), Vector2(span, rim)), PAPER[id])


func _goal_ids(cell: Vector2i) -> Array[int]:
	var ids: Array[int] = []
	for id in goals.size():
		if cell in goals[id]:
			ids.append(id)
	return ids


# Same circle and diamond as the basic lesson, plus distinct violet and gold shapes.
const GLYPHS := [
	["01110","11011","10001","11011","01110"],
	["00100","01110","11011","01110","00100"],
	["00100","00100","11111","00100","00100"],
	["11111","10001","10001","10001","11111"],
]


func _goal_symbols(box: Rect2, ids: Array[int]) -> void:
	var size := floorf(minf(minf(box.size.x, box.size.y) * 0.31, (box.size.x - 4) / ids.size()))
	var pos := box.position.round() + Vector2(2, 2)
	for id in ids:
		draw_rect(Rect2(pos, Vector2.ONE * size), Color("#fff9e4"))
		var rows: Array = GLYPHS[id]
		var unit := size / 7.0
		for y in 5:
			for x in 5:
				if rows[y][x] == "1":
					var p := (Vector2(x+1, y+1) * unit).round()
					var q := (Vector2(x+2, y+2) * unit).round()
					draw_rect(Rect2(pos + p, q - p), PAPER[id])
		pos.x += size


# One stamp per requested sheet. The visible stack can differ from the settled
# state while the paper is lifted, travelling or still emerging from a portal.
const SHARED_GLYPHS := [
	["0011100","0111110","1100011","1100011","1100011","0111110","0011100"],
	["0001000","0011100","0110110","1100011","0110110","0011100","0001000"],
	["0011100","0011100","1111111","1111111","1111111","0011100","0011100"],
	["1111111","1111111","1100011","1100011","1100011","1111111","1111111"],
]
const GOAL_CHECK := ["0000000","0000011","0000111","1101110","1111100","0111000","0010000"]
const SMALL_CHECK := ["00001","00011","10110","11100","01000"]


func _shared_symbols(rect: Rect2, ids: Array[int], stack: Array, avoid: Rect2) -> void:
	var n := ids.size()
	var gap := 1.0 if n > 2 else 2.0
	var side := floorf(minf(rect.size.y * 0.40, (rect.size.x - 4 - gap * (n - 1)) / n))
	var width := side * n + gap * (n - 1)
	var pos := Vector2(rect.get_center().x - width / 2, rect.position.y + 2).round()
	var rim := maxf(1, roundf(side / 12))
	var pixels := minf(side, maxf(5, side - 2 * (rim + 1)))
	var cream := Color("#fff9e4")
	for id in ids:
		var badge := Rect2(pos, Vector2.ONE * side)
		pos.x += side + gap
		if badge.intersects(avoid):
			continue
		var done := stack.has(id)
		draw_rect(badge, PAPER[id])
		if not done:
			draw_rect(badge.grow(-rim), cream)
		var rows: Array = GOAL_CHECK if done else SHARED_GLYPHS[id]
		if pixels < 7:
			rows = SMALL_CHECK if done else GLYPHS[id]
		var origin := badge.position + Vector2.ONE * floorf((side - pixels) * 0.5)
		var unit := pixels / rows.size()
		for y in rows.size():
			for x in rows.size():
				if rows[y][x] == "1":
					var a := (Vector2(x,y) * unit).round()
					var b := (Vector2(x+1,y+1) * unit).round()
					draw_rect(Rect2(origin + a, b - a), cream if done else PAPER[id])


func _draw_goal_cell(cell: Vector2i, covered: bool, avoid := Rect2(), stack: Array = []) -> void:
	var ids := _goal_ids(cell)
	if ids.is_empty():
		return
	var rect := _marker_rect(cell)
	if ids.size() > 1 or ids[0] >= 2:
		var box := rect.grow(-3)
		if not covered and ids.size() == 1:
			draw_rect(box, Color(PALE[ids[0]], 0.42))
		var thickness := maxf(2, roundf(minf(rect.size.x, rect.size.y) * 0.065))
		for side in 4:
			var vertical := side % 2 == 0
			var edge := _paper_edge(box, side, thickness)
			var step := edge.size / (Vector2(1, 3) if vertical else Vector2(3, 1))
			for j in 3:
				var offset := Vector2(0, step.y) if vertical else Vector2(step.x, 0)
				var dash := Rect2((edge.position + offset * j).round(), (step - offset * 0.21).round())
				if not dash.intersects(avoid):
					draw_rect(dash, PAPER[ids[(side + j) % ids.size()]])
		if ids.size() > 1:
			_shared_symbols(rect, ids, stack, avoid)
		elif not rect.intersects(avoid) or avoid.position.y > rect.position.y + rect.size.y * 0.36:
			_goal_symbols(rect, ids)
		return
	var texture: Texture2D = GOAL_OVER[ids[0]] if covered else GOAL_TEX[ids[0]]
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


func themed_cutter() -> bool:
	return stage_art != null and stage_art.id in ["default", "forest", "ocean", "sky"]


func _draw_devices(entry: Vector2i) -> void:
	if state.cutter != Rules.NONE:
		if themed_cutter():
			if animation.is_empty() or animation_time < animation_landing or state.cutter not in animation.cuts:
				ThemeCutter.draw(self,state.cutter)
		else:
			draw_texture_rect(CUTTER_TEX, _cell_rect(state.cutter, tile() * 0.08), false)
			BoardFeedback.draw_cut_rim(self, state.cutter, Color("#843F3266"), Color("#FFF0D79E"))
	var idle := _portal_flow_visible()
	if state.exit != Rules.NONE:
		portal.draw_exit(self, state.exit, idle)
	if entry != Rules.NONE:
		portal.draw_entry(self, entry, idle)


func _draw_preview() -> void:
	if preview.is_empty() or preview.has("blocked_edge"):
		return
	var stroke := RED if preview.get("reason") == "one_side" else VIOLET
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
		if preview.has("wave"):
			continue
		if preview.has("turn") and paper in preview.turn.cargo.get(move.final, []):
			continue
		if not preview.valid:
			if preview.reason != "one_side" and Rules.Shape.can_land(state, move.to):
				draw_rect(_cell_rect(move.to,3),Color(PALE[paper],0.36))
			continue
		if paper >= 2:
			draw_rect(_cell_rect(move.to,2),Color(PALE[paper],0.65))
			draw_rect(_cell_rect(move.to,2),PAPER[paper],false,2)
		else:
			draw_texture_rect(GHOST_TEX[paper], _cell_rect(move.to, 0.0), false)
	if preview.has("wave"):
		preload("wave_art.gd").forecast(self,preview.wave)
	for cell: Vector2i in preview.cuts:
		draw_texture_rect(CUT_HIT_TEX, _cell_rect(cell), false)
	if preview.transfer_from != Rules.NONE:
		portal.draw_path(self, preview.transfer_from, preview.transfer_to)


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
	if portal.sky and fold.transfer_from != Rules.NONE:
		# Preserve the existing turn time, then give the clouds their full transfer.
		var travel := animation_duration * animation_landing
		animation_duration = travel + portal.SKY_DURATION
		animation_landing = travel / animation_duration
	elif themed_cutter() and not fold.cuts.is_empty() and fold.transfer_from == Rules.NONE:
		var travel := animation_duration * animation_landing
		animation_duration = travel + 0.34
		animation_landing = travel / animation_duration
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
		if fold.paper >= 2 and move.to not in fold.cuts:
			draw_rect(_cell_rect(move.to,2), Color(PALE[fold.paper],0.5))
			continue
		var texture: Texture2D = CUT_HIT_TEX if move.to in fold.cuts else GHOST_TEX[fold.paper]
		draw_texture_rect(texture, _cell_rect(move.to), false, Color(1.0, 1.0, 1.0, 0.65))


func _draw_fold(fold: Dictionary, angle: float, flatten := 0.0) -> void:
	moving_decal_bounds = FoldRenderer.draw(self, fold, angle, fold.buried, flatten,
		fold_profile, fold_projection, fold_crease_shadow)


func _draw_paper_outline(stacks: Dictionary, cell: Vector2i, id: int) -> void:
	var edge_width := maxf(2.0, roundf(tile() / 27.0))
	var rect := _cell_rect(cell)
	var exposed: Array[int] = []
	for side in EDGE_DIRECTIONS.size():
		if _top_at(stacks, cell + EDGE_DIRECTIONS[side]) != id:
			exposed.append(side)
	# Draw thickness before highlights and leave the dark silhouette on top at the corners.
	for side in exposed:
		if side == SIDE_RIGHT or side == SIDE_BOTTOM:
			draw_rect(_paper_edge(rect, side, edge_width + 3.0), PAPER_DEPTH[id])
	for side in exposed:
		if side == SIDE_LEFT or side == SIDE_TOP:
			draw_rect(_paper_edge(rect, side, edge_width + 2.0), PAPER_HIGHLIGHT[id])
	for side in exposed:
		draw_rect(_paper_edge(rect, side, edge_width), INK)


func _paper_edge(rect: Rect2, side: int, width: float) -> Rect2:
	match side:
		SIDE_LEFT:
			return Rect2(rect.position, Vector2(width, rect.size.y))
		SIDE_TOP:
			return Rect2(rect.position, Vector2(rect.size.x, width))
		SIDE_RIGHT:
			return Rect2(rect.end.x - width, rect.position.y, width, rect.size.y)
		_:
			return Rect2(rect.position.x, rect.end.y - width, rect.size.x, width)
