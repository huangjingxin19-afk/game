extends RefCounted
## Both the classic motor and themed gusts use the same deformed paper mesh.


static func shadows(board, cells: Dictionary, offset: Vector2, lift: float, surface: Callable) -> void:
	# All shadow passes precede the wind and sheet.
	for cell: Vector2i in cells:
		var rect: Rect2 = board._cell_rect(cell)
		for layer in [2, 1]:
			var shadow := PackedVector2Array()
			for corner in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
				var point: Vector2 = rect.position + corner * board.tile()
				var shift: Vector2 = Vector2(layer * 2, layer * 2 + 1) + Vector2(1, 2) * lift * layer
				var projected: Vector2 = point.lerp(surface.call(point), 0.66) + offset + shift
				shadow.append(projected.round().clamp(board.board_rect().position, board.board_rect().end))
			board.draw_colored_polygon(shadow, board.PAPER_SHADOW.lerp(Color.TRANSPARENT, lift*0.4) if layer == 1 else board.PAPER_SHADOW_EDGE)


static func draw(board, cells: Dictionary, offset: Vector2, lift: float, surface: Callable,
		paper: int, axis: Vector2, contact_center: Vector2, moving: float) -> void:
	var pitch: float = board.tile()
	board.draw_set_transform(offset)
	for cell: Vector2i in cells:
		var rect: Rect2 = board._cell_rect(cell)
		var tex: Texture2D = board._paper_texture(paper, cell)
		var n := 8 if lift > 0 else 1
		for i in n:
			for j in n:
				var uv := PackedVector2Array()
				var vertices := PackedVector2Array()
				for corner in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
					var at: Vector2 = (Vector2(i,j) + corner) / float(n)
					uv.append(at)
					vertices.append(surface.call(rect.position + at * board.tile()))
				var u := (rect.get_center()-contact_center).dot(axis)/pitch
				var shade := (1.0 - (i+0.5)/n if axis.x < 0 else (i+0.5)/n)
				if axis.y != 0:
					shade = (1.0 - (j+0.5)/n if axis.y < 0 else (j+0.5)/n)
				var light := 1.0 + lift * (0.19 * exp(-5*maxf(0, u+shade)) - 0.055 * sin(4*(u+shade)-moving*6))
				board.draw_primitive(vertices, PackedColorArray([Color(light,light,light)]), uv, tex)
	var outlines: Array[PackedVector2Array] = []
	for cell: Vector2i in cells:
		for side in board.EDGE_DIRECTIONS:
			var normal := Vector2(side)
			var tangent := normal.orthogonal()
			var middle: Vector2 = board._center(cell) + normal * board.tile()*0.5
			var border := PackedVector2Array()
			for k in 9:
				border.append(surface.call(middle + tangent * board.tile() * (k/8.0-0.5)))
			if cells.has(cell+side):
				if side in [Vector2i.RIGHT, Vector2i.DOWN]:
					for k in range(0,8,2):
						board.draw_line(border[k], border[k+1], board.PAPER[paper].lerp(board.PALE[paper],0.82), 1)
				continue
			var width := (4.0 if side in [Vector2i.UP, Vector2i.LEFT] else 5.0) + (4*lift if normal == -axis else 0.0)
			var edge: Color = board.PAPER_HIGHLIGHT[paper] if side in [Vector2i.UP, Vector2i.LEFT] else board.PAPER_DEPTH[paper]
			if normal == -axis:
				edge = edge.lerp(Color("#f6f6cf"), lift)
			board.draw_polyline(Transform2D(0.0, -normal*width*0.5) * border, edge, width)
			outlines.append(Transform2D(0.0, -normal) * border)
	for outline in outlines:
		board.draw_polyline(outline, board.INK, 2)
	board.draw_set_transform(Vector2.ZERO)
