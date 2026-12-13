extends RefCounted

const Rules = preload("res://board/fold_rules.gd")
const PORTAL := Color("#765399")
const FLASH := [Color("#408b64"), Color("#b9662f"), Color("#8967aa"), Color("#b58931")]
const CUT_CUES := {
	"default": &"cut_forest", "forest": &"cut_forest",
	"ocean": &"cut_ocean", "sky": &"cut_sky",
}
const BITE_PHASE := 0.30 # First fully closed frame in ThemeCutter.draw.
const EXIT_MATCH_PHASE := 0.84


static func play_feedback(audio: Node, fold: Dictionary, previous: float, current: float, landing: float, theme_id := "") -> void:
	var cue: StringName = &"settle" if fold.cuts.is_empty() else CUT_CUES.get(theme_id, &"cut")
	var impact := landing
	if not fold.cuts.is_empty() and theme_id in CUT_CUES:
		impact = lerpf(landing, 1.0, BITE_PHASE)
	if previous < impact and current >= impact:
		audio.play_cue(cue)
	if fold.transfer_from != Rules.NONE and previous < 0.77 and current >= 0.77:
		audio.play_cue(&"portal")

	var matches: Array = fold.get("new_matches", [])
	if matches.is_empty() or fold.get("clear", false):
		return
	var goal_time := landing
	if fold.transfer_from != Rules.NONE and fold.transfer_to in matches:
		goal_time = lerpf(landing, 1.0, EXIT_MATCH_PHASE)
	if previous < goal_time and current >= goal_time:
		audio.play_cue(&"goal")


static func new_matches(before: Dictionary, fold: Dictionary, goals: Array) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var paper: int = fold.paper
	for cell: Vector2i in goals[paper]:
		if Rules.paper_at(before, cell, paper) == Rules.AUTO \
			and Rules.paper_at(fold.state, cell, paper) == paper:
			cells.append(cell)
	return cells


static func draw(board: Control, fold: Dictionary, progress: float) -> void:
	var paper: int = fold.paper
	var impact := sin(minf(1.0, progress * 1.55) * PI)
	if impact > 0.01:
		for move: Dictionary in fold.moves:
			if move.final != Rules.NONE and move.final == move.to and move.to != fold.transfer_from:
				var edge: Rect2 = board._cell_rect(move.final, 5.0 + impact * 2.0)
				board.draw_line(Vector2(edge.position.x, edge.end.y), edge.end,
					Color(1.0, 0.96, 0.77, impact * 0.75), 2.0)
	for cell: Vector2i in fold.cuts:
		_cut(board, cell, paper, progress)
	if fold.transfer_from != Rules.NONE:
		_portal(board, fold, progress)
	for cell: Vector2i in fold.get("new_matches", []):
		var arrival := EXIT_MATCH_PHASE if fold.transfer_from != Rules.NONE and cell == fold.transfer_to else 0.0
		if progress > arrival:
			_match(board, cell, paper, (progress - arrival) / (1.0 - arrival))


static func _cut(board: Control, cell: Vector2i, paper: int, phase: float) -> void:
	if board.themed_cutter():
		board.ThemeCutter.draw(board, cell, phase, paper)
		return
	var center: Vector2 = board._center(cell)
	var tile: float = board.tile()
	if phase < 0.22:
		var extent := Vector2.ONE * tile * lerpf(1.0, 0.16, phase / 0.22)
		board.draw_texture_rect(board._paper_texture(paper, cell), Rect2(center - extent / 2.0, extent), false)
	board.draw_texture_rect(board.CUT_HIT_TEX, board._cell_rect(cell), false,
		Color(1.0, 1.0, 1.0, 1.0 - phase))
	var rim_flash := 1.0 - smoothstep(0.04, 0.48, phase)
	if rim_flash > 0.0:
		draw_cut_rim(board, cell, Color(1.0, 0.72, 0.48, rim_flash * 0.72),
			Color(1.0, 0.97, 0.83, rim_flash))
	var tint: Color = board.PALE[paper]
	tint.a = 1.0 - phase
	for i in 6:
		var drift := Vector2.RIGHT.rotated(TAU * i / 6.0 + 0.35) * tile * phase * 0.45
		var point := (center + drift).round()
		board.draw_rect(Rect2(point, Vector2.ONE * (3 + i % 2)), tint)


static func draw_cut_rim(board: Control, cell: Vector2i, dark: Color, light: Color) -> void:
	var rect: Rect2 = board._cell_rect(cell, board.tile() * 0.08)
	var pixel := rect.size.x / 24.0
	var line_width := maxf(1.0, roundf(pixel))
	# Follow the cutter's outer brackets and keep its center symbol unobstructed.
	for corner: Vector2 in [Vector2(4, 4), Vector2(20, 4), Vector2(4, 20), Vector2(20, 20)]:
		var origin := (rect.position + corner * pixel).round()
		var along := Vector2(signf(12.0 - corner.x), 0.0) * roundf(3.0 * pixel)
		var down := Vector2(0.0, signf(12.0 - corner.y)) * roundf(3.0 * pixel)
		var inset := (along + down).sign() * line_width
		board.draw_line(origin, origin + along, dark, line_width)
		board.draw_line(origin, origin + down, dark, line_width)
		board.draw_line(origin + inset, origin + along + inset, light, line_width)
		board.draw_line(origin + inset, origin + down + inset, light, line_width)


static func _portal(board: Control, fold: Dictionary, phase: float) -> void:
	var from: Vector2 = board._center(fold.transfer_from)
	var to: Vector2 = board._center(fold.transfer_to)
	var tile: float = board.tile()
	if phase < 0.33:
		var amount := phase / 0.33
		_packet(board, from, tile * (1.0 - amount), fold)
		_pulse(board, from, tile * (0.30 - 0.12 * sin(amount * PI)), amount * 1.55,
			board.ENTRY_TEX if board.state.portal_owner == Rules.FIXED_PORTAL else board.MOVING_TEX)
	elif phase < 0.65:
		var amount := (phase - 0.33) / 0.32
		for i in 6:
			var t := clampf(amount + (i - 4) * 0.065, 0.0, 1.0)
			var point := (from.lerp(to, t) + Vector2(i % 2 * 3, 0)).round()
			board.draw_rect(Rect2(point, Vector2.ONE * (3 + i % 2)), PORTAL)
	else:
		var amount := (phase - 0.65) / 0.35
		var scale := sqrt(amount) * (1.0 + 0.13 * sin(amount * PI))
		_packet(board, to, tile * scale, fold)
		board._draw_goal_cell(fold.transfer_to, true)
		_pulse(board, to, tile * (0.32 + 0.10 * sin(amount * PI)), -amount * 0.65, board.EXIT_TEX)


static func _packet(board: Control, center: Vector2, size: float, fold: Dictionary) -> void:
	if size < 1.0:
		return
	var extent := Vector2.ONE * size
	board.draw_texture_rect(board._paper_texture(fold.paper, fold.transfer_to),
		Rect2(center - extent / 2.0, extent), false)


static func _pulse(board: Control, center: Vector2, radius: float, rotation: float, texture: Texture2D) -> void:
	board.draw_set_transform(center, rotation)
	board.draw_texture_rect(texture, Rect2(-Vector2.ONE * radius, Vector2.ONE * radius * 2.0),
		false, Color(1.0, 1.0, 1.0, 0.75))
	board.draw_set_transform(Vector2.ZERO)


static func _match(board: Control, cell: Vector2i, paper: int, phase: float) -> void:
	var tint: Color = FLASH[paper]
	tint.a = sin(phase * PI)
	var rect: Rect2 = board._cell_rect(cell, 4.0)
	var side := rect.position.x if paper == Rules.CYAN else rect.end.x
	for vertical: float in [rect.position.y, rect.end.y]:
		var point := Vector2(side, vertical).round()
		board.draw_rect(Rect2(point - Vector2(3, 1), Vector2(7, 3)), tint)
		board.draw_rect(Rect2(point - Vector2(1, 3), Vector2(3, 7)), tint)
