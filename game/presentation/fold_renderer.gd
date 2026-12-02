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


const ARC_SEGMENTS := 6
const PROJECTION := 0.12
const CREASE_SHADOW := 0.10
const NEIGHBOURS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]


static func landing_angle(start: float, velocity: float, step: float, seconds: float) -> float:
	var span := PI - start
	var rate := clampf(velocity * seconds / maxf(span, 0.001), 0.0, 2.0)
	var travel := step * step * (3.0 - 2.0 * step) + rate * step * pow(1.0 - step, 2)
	return start + span * travel


static func local_surface(tile: float, cell_count: int, angle: float) -> Dictionary:
	var radius := tile * 0.12 * (1.0 - smoothstep(deg_to_rad(150.0), PI, angle))
	var bend_depth := radius * angle
	var cuts := PackedFloat64Array([0.0])
	if bend_depth > 0.0:
		for i in range(1, ARC_SEGMENTS + 1):
			cuts.append(bend_depth * i / ARC_SEGMENTS)
	for i in range(1, cell_count + 1):
		cuts.append(i * tile)
	var sample := func(depth: float) -> Vector2:
		if radius <= 0.0:
			return Vector2(-depth, 0.0)
		var theta := minf(depth / radius, angle)
		return Vector2(sin(theta), 1.0 - cos(theta)) * radius \
			+ Vector2(cos(angle), sin(angle)) * maxf(0.0, depth - bend_depth)
	return {"cuts": cuts, "sample": sample, "bend_depth": bend_depth}


static func _project(flat: Vector2, axis: Vector2, turn: Vector2, raised: Vector2,
		sample: Callable) -> Vector2:
	var depth := maxf(0.0, (axis - flat).dot(turn))
	var section: Vector2 = sample.call(depth)
	return flat + turn * (depth - section.x) + raised * section.y


static func _pieces(rect: Rect2, axis: Vector2, turn: Vector2, cuts: PackedFloat64Array) -> Array:
	var pieces := []
	var horizontal := turn.x != 0.0
	var start := rect.position.x if horizontal else rect.position.y
	var finish := rect.end.x if horizontal else rect.end.y
	var origin := axis.dot(turn.abs())
	var sign := turn.x + turn.y
	var left := start
	for i in range(cuts.size() + 1):
		var right := finish
		if i < cuts.size():
			var index := cuts.size() - 1 - i if sign > 0.0 else i
			right = origin - sign * cuts[index]
			if right <= start + 0.001 or right >= finish - 0.001:
				continue
		var strip := Rect2(left, rect.position.y, right - left, rect.size.y) if horizontal \
			else Rect2(rect.position.x, left, rect.size.x, right - left)
		pieces.append(corners(strip))
		left = right
	return pieces


static func draw(board: Control, fold: Dictionary, angle: float, buried: Dictionary,
		flatten := 0.0, profile := Callable(), projection := PROJECTION,
		crease_shadow := CREASE_SHADOW) -> Rect2:
	if fold.moves.is_empty():
		return Rect2()
	var turn := Vector2(fold.direction)
	var first: Dictionary = fold.moves.front()
	var axis := hinge(board._center(first.from), board._center(first.to))
	var raised := Vector2(0.0, -projection) if turn.x != 0 else Vector2(-projection, 0.0)
	var tile: float = board.tile()
	var count := 1
	var occupied := {}
	for move: Dictionary in fold.moves:
		occupied[move.from] = true
		var depth: float = (axis - board._center(move.from)).dot(turn) + tile * 0.5
		count = maxi(count, roundi(depth / tile))
	var surface: Dictionary = profile.call(tile, count, angle) if profile.is_valid() \
		else local_surface(tile, count, angle)
	var pieces: Array[Dictionary] = []
	for move: Dictionary in fold.moves:
		var source: Vector2i = move.from
		var rect: Rect2 = board._cell_rect(source)
		var face: Texture2D = board._paper_texture(fold.paper, source)
		var occluder := rect if angle < PI / 2.0 and buried.has(source) else Rect2()
		var landing: Texture2D
		if flatten > 0.0 and move.final == move.to:
			landing = board._paper_texture(fold.paper, move.final)
		_append_pieces(pieces, {"rect": rect, "source": source, "face": face, "landing": landing,
			"occluder": occluder, "decal": false}, axis, turn, surface)
		if fold.get("entry_from", Rules.NONE) == source:
			var portal: Texture2D = board.MOVING_TEX
			_append_pieces(pieces, {"rect": rect.grow(-tile * 0.20), "face": portal,
				"landing": null, "occluder": occluder, "decal": true},
				axis, turn, surface)
	pieces.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.height == b.height:
			return not a.decal and b.decal
		return a.height < b.height)
	for piece in pieces:
		if not piece.decal and piece.height > 0.01:
			var shadow := _project_quad(piece.flat, axis, turn, Vector2(0.16, 0.23), surface.sample)
			if not is_zero_approx((shadow[1] - shadow[0]).cross(shadow[3] - shadow[0])):
				var opacity := 0.23 * clampf(piece.height / (tile * 0.85), 0.0, 1.0)
				board.draw_colored_polygon(shadow, Color(0.26, 0.18, 0.15, opacity))
	var decal_bounds := Rect2()
	for piece in pieces:
		var quad := _project_quad(piece.flat, axis, turn, raised, surface.sample)
		var back := 0.0
		if not piece.decal:
			back = smoothstep(0.12, 0.48, -piece.facing) if profile.is_valid() \
				else smoothstep(0.0, 0.38, -piece.facing)
		var shade := Color.WHITE.lerp(Color("#f7e6c8"), back * 0.55)
		if not piece.decal:
			var crease := crease_shadow * sin(angle) if piece.in_bend else 0.0
			shade = shade.darkened(crease + 0.07 * sin(angle) * (1.0 - absf(piece.facing)))
		_draw_face(board, quad, piece.flat, piece.rect, piece.face, shade, piece.occluder)
		if piece.decal and absf((quad[1] - quad[0]).cross(quad[3] - quad[0])) >= 0.1:
			var bounds := Rect2(quad[0], Vector2.ZERO)
			for point in quad:
				bounds = bounds.expand(point)
			decal_bounds = decal_bounds.merge(bounds) if decal_bounds.has_area() else bounds
		if piece.landing and not piece.decal:
			_draw_face(board, quad, piece.flat, piece.rect, piece.landing,
				Color(1.0, 1.0, 1.0, flatten), piece.occluder, turn.abs())
		if not piece.decal and not piece.occluder.has_area():
			_draw_outline(board, piece, quad, occupied, axis, turn)
	return decal_bounds


static func _append_pieces(pieces: Array[Dictionary], material: Dictionary, axis: Vector2,
		turn: Vector2, surface: Dictionary) -> void:
	var cuts: PackedFloat64Array = surface.cuts
	var sample: Callable = surface.sample
	for flat: PackedVector2Array in _pieces(material.rect, axis, turn, cuts):
		var centre := (flat[0] + flat[2]) * 0.5
		var depth := (axis - centre).dot(turn)
		var index := clampi(cuts.bsearch(depth) - 1, 0, cuts.size() - 2)
		var near: Vector2 = sample.call(cuts[index])
		var far: Vector2 = sample.call(cuts[index + 1])
		var piece := material.duplicate()
		piece.flat = flat
		# Decals sort with their underlying strip, even when they occupy only part of it.
		piece.height = (near.y + far.y) * 0.5
		piece.facing = (far.x - near.x) / (cuts[index + 1] - cuts[index])
		piece.in_bend = depth < surface.bend_depth
		pieces.append(piece)


static func _project_quad(flat: PackedVector2Array, axis: Vector2, turn: Vector2, raised: Vector2,
		sample: Callable) -> PackedVector2Array:
	var quad := PackedVector2Array()
	for point in flat:
		quad.append(_project(point, axis, turn, raised, sample))
	return quad


static func _draw_outline(board: Control, piece: Dictionary, quad: PackedVector2Array,
		occupied: Dictionary, axis: Vector2, turn: Vector2) -> void:
	var border := corners(piece.rect)
	for i in 4:
		var next := (i + 1) % 4
		var outward := Vector2(NEIGHBOURS[i])
		var edge: float = (border[i] - piece.flat[i]).dot(outward)
		if absf(edge) > 0.01 or occupied.has(piece.source + NEIGHBOURS[i]):
			continue
		board.draw_line(quad[i], quad[next], EDGE, 2.0)
		if absf((piece.flat[i] - axis).dot(turn)) < 0.01 \
				and absf((piece.flat[next] - axis).dot(turn)) < 0.01:
			board.draw_line(quad[i] + turn, quad[next] + turn, CREASE_LIGHT, 1.0)


static func _draw_face(board: Control, quad: PackedVector2Array, flat: PackedVector2Array,
		rect: Rect2, texture: Texture2D, tint: Color, occluder: Rect2, mirrored := Vector2.ZERO) -> void:
	var surface := Transform2D(quad[1] - quad[0], quad[3] - quad[0], quad[0])
	if absf(surface.determinant()) < 0.1:
		return
	var uv_start := (flat[0] - rect.position) / rect.size
	var uv_span := (flat[2] - flat[0]) / rect.size
	var uv_direction := Vector2.ONE - 2.0 * mirrored
	uv_start = mirrored + uv_start * uv_direction
	uv_span *= uv_direction
	if not occluder.has_area():
		var uv := PackedVector2Array()
		for corner: Vector2 in UV:
			uv.append(uv_start + corner * uv_span)
		board.draw_colored_polygon(quad, tint, uv, texture)
		return
	var to_uv := surface.affine_inverse()
	for face: PackedVector2Array in Geometry2D.clip_polygons(quad, corners(occluder)):
		if not Geometry2D.triangulate_polygon(face).is_empty():
			var uv := PackedVector2Array()
			for point in face:
				uv.append(uv_start + (to_uv * point) * uv_span)
			board.draw_colored_polygon(face, tint, uv, texture)
