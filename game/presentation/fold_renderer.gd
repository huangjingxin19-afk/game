extends RefCounted

const Rules = preload("res://board/fold_rules.gd")
const FOLD_END := 0.70
const DRAG_ANGLE := PI * 65.0 / 180.0
const BASE_TIME := 0.28
const CUT_TIME := 0.39
const PORTAL_TIME := 0.46
const UV := [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]
const EDGE := Color("#59463d")
const CREASE_LIGHT := Color("#fff4cb")


static func duration(fold: Dictionary) -> float:
	if fold.transfer_from != Rules.NONE:
		return PORTAL_TIME
	return BASE_TIME if fold.cuts.is_empty() else CUT_TIME


static func hinge(from: Vector2, to: Vector2) -> Vector2:
	return (from + to) / 2.0


static func pose(hinge_point: Vector2, direction: Vector2, angle: float, projected_height: Vector2) -> Transform2D:
	var displacement := direction * (cos(angle) - 1.0) - projected_height * sin(angle)
	var transform := Transform2D(Vector2.RIGHT + displacement * direction.x,
		Vector2.DOWN + displacement * direction.y, Vector2.ZERO)
	transform.origin = hinge_point - transform * hinge_point
	return transform


static func corners(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y),
		rect.end, Vector2(rect.position.x, rect.end.y)])


static func lift_stacks(stacks: Dictionary, fold: Dictionary) -> Dictionary:
	var showing := stacks.duplicate()
	for move: Dictionary in fold.moves:
		var cell: Vector2i = move.from
		var stack: Array = showing[cell].duplicate()
		stack.erase(fold.paper)
		if stack.is_empty():
			showing.erase(cell)
		else:
			showing[cell] = stack
	return showing


static func buried_cells(state: Dictionary, fold: Dictionary) -> Dictionary:
	var buried := {}
	for move: Dictionary in fold.moves:
		if Rules.paper_at(state, move.from) != fold.paper:
			buried[move.from] = true
	return buried


static func draw(board: Control, fold: Dictionary, angle: float, buried: Dictionary) -> void:
	if fold.moves.is_empty():
		return
	var turn := Vector2(fold.direction)
	var first: Dictionary = fold.moves.front()
	var axis := hinge(board._center(first.from), board._center(first.to))
	var raised := Vector2(0.0, -0.32) if turn.x != 0 else Vector2(-0.32, 0.0)
	var paper_pose := pose(axis, turn, angle, raised)
	var shadow_strength := sin(angle)
	if shadow_strength > 0.01:
		_draw_shadow(board, fold.moves, pose(axis, turn, angle, Vector2(0.18, 0.24)), 0.15 * shadow_strength)
		_draw_shadow(board, fold.moves, pose(axis, turn, angle, Vector2(0.08, 0.12)), 0.16 * shadow_strength)
	var exposed := {}
	for move: Dictionary in fold.moves:
		exposed[move.from] = true
	for move: Dictionary in fold.moves:
		var source: Vector2i = move.from
		var rect: Rect2 = board._cell_rect(source)
		var flat := corners(rect)
		var quad := paper_pose * flat
		var blocked: bool = angle < PI / 2.0 and buried.has(source)
		var texture: Texture2D = board._paper_texture(fold.paper, source)
		var back := angle > PI / 2.0
		_draw_face(board, quad, texture, back, rect if blocked else Rect2())
		for i in 4:
			var neighbour: Vector2i = source + [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT][i]
			if exposed.has(neighbour):
				continue
			var start := quad[i]
			var end := quad[(i + 1) % 4]
			var crease := is_zero_approx((flat[i] - axis).dot(turn)) \
				and is_zero_approx((flat[(i + 1) % 4] - axis).dot(turn))
			if not blocked:
				board.draw_line(start, end, EDGE, 2.0)
				if crease:
					board.draw_line(start + turn, end + turn, CREASE_LIGHT, 1.0)
		if fold.get("entry_from", Rules.NONE) == source:
			var center := paper_pose * rect.get_center()
			var icon_size: float = board.tile() * lerpf(0.30, 0.60, absf(cos(angle)))
			if not blocked or not rect.has_point(center):
				board.draw_texture_rect(board.MOVING_TEX,
					Rect2(center - Vector2.ONE * icon_size / 2.0, Vector2.ONE * icon_size), false)


static func _draw_shadow(board: Control, moves: Array, shadow_pose: Transform2D, alpha: float) -> void:
	if absf(shadow_pose.determinant()) < 0.015:
		return
	for move: Dictionary in moves:
		board.draw_colored_polygon(shadow_pose * corners(board._cell_rect(move.from)),
			Color(0.26, 0.18, 0.15, alpha))


static func _draw_face(board: Control, quad: PackedVector2Array, texture: Texture2D, back: bool, occluder: Rect2) -> void:
	var surface := Transform2D(quad[1] - quad[0], quad[3] - quad[0], quad[0])
	if absf(surface.determinant()) < 0.5:
		return
	if not occluder.has_area():
		_draw_textured_face(board, quad, PackedVector2Array(UV), texture, back)
		return
	var to_uv := surface.affine_inverse()
	for face: PackedVector2Array in Geometry2D.clip_polygons(quad, corners(occluder)):
		if not Geometry2D.triangulate_polygon(face).is_empty():
			_draw_textured_face(board, face, to_uv * face, texture, back)


static func _draw_textured_face(board: Control, face: PackedVector2Array, uv: PackedVector2Array,
		texture: Texture2D, back: bool) -> void:
	board.draw_colored_polygon(face, Color.WHITE, uv, texture)
	if back:
		board.draw_colored_polygon(face, Color(1.0, 0.98, 0.88, 0.54))
