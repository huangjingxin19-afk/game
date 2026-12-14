extends RefCounted

const Rules = preload("res://board/fold_rules.gd")
const PortalArt = preload("res://presentation/portal_art.gd")
const FLASH := [Color("#408b64"), Color("#b9662f"), Color("#8967aa"), Color("#b58931")]
const CUT_CUES := {
	"default": &"cut_forest", "forest": &"cut_forest",
	"ocean": &"cut_ocean", "sky": &"cut_sky",
}
const BITE_PHASE := 0.30 # First fully closed frame in ThemeCutter.draw.
const EXIT_MATCH_PHASE := 0.84


# An existing stack at the hinge and a new overlap at landing are distinct.
static func fold_sound(before: Dictionary, fold: Dictionary) -> Dictionary:
	var layered := false
	var overlap := false
	for move in fold.moves:
		if before.stacks[move.from].size() > 1:
			layered = true
		if fold.landed.stacks.get(move.final, []).size() > 1:
			overlap = true
	var landing := &"paper_crease"
	if fold.transfer_from != Rules.NONE:
		landing = &"settle"
	elif overlap:
		landing = &"paper_overlap"
	elif layered:
		landing = &"" # The thick flip already includes its own landing.
	return {"lift": &"paper_stack_fold" if layered else &"paper_lift", "landing": landing}


static func play_feedback(audio: Node, fold: Dictionary, previous: float, current: float, landing: float, theme_id := "") -> void:
	var cue: StringName = fold.get("landing_cue", &"settle") if fold.cuts.is_empty() else CUT_CUES.get(theme_id, &"cut")
	var impact := landing
	if not fold.cuts.is_empty() and theme_id in CUT_CUES:
		impact = lerpf(landing, 1.0, BITE_PHASE)
	if cue != &"" and previous < impact and current >= impact:
		audio.play_cue(cue)
	if fold.transfer_from != Rules.NONE:
		var cue_time := lerpf(landing, 1.0, PortalArt.FLIGHT) if theme_id == "sky" else 0.77
		if previous < cue_time and current >= cue_time:
			audio.play_cue(&"portal")

	if theme_id == "sky":
		var arrival := lerpf(landing, 1.0, EXIT_MATCH_PHASE)
		if fold.transfer_from != Rules.NONE and previous < arrival and current >= arrival:
			audio.play_cue(&"portal_exit")
		if fold.has("entry_from") and previous < landing and current >= landing:
			audio.play_cue(&"portal_carry")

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
		board.portal.transfer(board, fold, progress)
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


static func _match(board: Control, cell: Vector2i, paper: int, phase: float) -> void:
	var tint: Color = FLASH[paper]
	tint.a = sin(phase * PI)
	var rect: Rect2 = board._cell_rect(cell, 4.0)
	var side := rect.position.x if paper == Rules.CYAN else rect.end.x
	for vertical: float in [rect.position.y, rect.end.y]:
		var point := Vector2(side, vertical).round()
		board.draw_rect(Rect2(point - Vector2(3, 1), Vector2(7, 3)), tint)
		board.draw_rect(Rect2(point - Vector2(1, 3), Vector2(3, 7)), tint)
