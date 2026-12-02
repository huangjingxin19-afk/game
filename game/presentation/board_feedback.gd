extends RefCounted

const Rules = preload("res://board/fold_rules.gd")
const PORTAL := Color("#765399")
const FLASH := [Color("#408b64"), Color("#b9662f")]
const SETTLE_SOUND = preload("res://assets/fold_audio/paper_settle.wav")
const CUT_SOUND = preload("res://assets/fold_audio/paper_cut.wav")
const PORTAL_SOUND = preload("res://assets/fold_audio/portal.wav")


static func play_feedback(scene: Node, fold: Dictionary, previous: float, current: float, landing: float) -> void:
	if previous < landing and current >= landing:
		_play_sound(scene, SETTLE_SOUND if fold.cuts.is_empty() else CUT_SOUND)
	if fold.transfer_from != Rules.NONE and previous < 0.77 and current >= 0.77:
		_play_sound(scene, PORTAL_SOUND)


static func _play_sound(scene: Node, stream: AudioStream) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = -11.0
	scene.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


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
		var arrival := 0.84 if fold.transfer_from != Rules.NONE and cell == fold.transfer_to else 0.0
		if progress > arrival:
			_match(board, cell, paper, (progress - arrival) / (1.0 - arrival))


static func _cut(board: Control, cell: Vector2i, paper: int, phase: float) -> void:
	var center: Vector2 = board._center(cell)
	var tile: float = board.tile()
	if phase < 0.22:
		var extent := Vector2.ONE * tile * lerpf(1.0, 0.16, phase / 0.22)
		board.draw_texture_rect(board._paper_texture(paper, cell), Rect2(center - extent / 2.0, extent), false)
	board.draw_texture_rect(board.CUT_HIT_TEX, board._cell_rect(cell), false,
		Color(1.0, 1.0, 1.0, 1.0 - phase))
	var tint: Color = board.PALE[paper]
	tint.a = 1.0 - phase
	for i in 6:
		var drift := Vector2.RIGHT.rotated(TAU * i / 6.0 + 0.35) * tile * phase * 0.45
		var point := (center + drift).round()
		board.draw_rect(Rect2(point, Vector2.ONE * (3 + i % 2)), tint)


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
