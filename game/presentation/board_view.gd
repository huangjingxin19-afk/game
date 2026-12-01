extends Control

const Rules = preload("res://board/fold_rules.gd")
const PAPER := [Color("#2d887c"), Color("#c4662d")]
const PALE := [Color("#9fcdc0"), Color("#f2b77f")]
const TARGET := [Color("#12483d"), Color("#813405")]
const INK := Color("#302c23")
const VIOLET := Color("#704892")
const RED := Color("#a83c3a")

var state: Dictionary = {}
var goals: Array = []
var selected := Rules.NONE
var direction := Vector2i.ZERO
var preview: Dictionary = {}
var animation: Dictionary = {}
var animation_time := 0.0
var paper := Rules.AUTO
var tutorial_cell := Rules.NONE
var help_cell := Rules.NONE
var help_paper := Rules.AUTO
var help_direction := Vector2i.ZERO


func tile() -> float:
	return minf((size.x - 16.0) / 7.0, (size.y - 16.0) / 6.0)


func board_rect() -> Rect2:
	var extent := Vector2(7, 6) * tile()
	return Rect2((size - extent) / 2.0, extent)


func _cell_rect(cell: Vector2i, inset: float = 0.0) -> Rect2:
	return Rect2(board_rect().position + Vector2(cell) * tile(), Vector2.ONE * tile()).grow(-inset)


func _center(cell: Vector2i) -> Vector2:
	return _cell_rect(cell).get_center()


func _draw() -> void:
	if state.is_empty() or tile() <= 0:
		return
	var board := board_rect()
	_panel(board.grow(8), Color("#e6dac2"), 14)
	for y in 6:
		for x in 7:
			_panel(_cell_rect(Vector2i(x, y), 2.0), Color("#f9f2e1"), 6)
	_draw_papers()
	_draw_goals()
	_draw_devices()
	if selected == Rules.NONE and animation.is_empty():
		if help_cell != Rules.NONE:
			_draw_guide(help_cell, TARGET[help_paper], help_direction)
		elif tutorial_cell != Rules.NONE:
			_draw_guide(tutorial_cell, TARGET[Rules.CYAN], Vector2i.RIGHT)
	if selected != Rules.NONE:
		_panel(_cell_rect(selected, 1.5), INK, 6, 1)
		_panel(_cell_rect(selected, 3.0), Color("#fffce1"), 6, 3)
	_draw_preview()
	_draw_animation()


func _draw_guide(cell: Vector2i, color: Color, direction: Vector2i) -> void:
	var guide := _cell_rect(cell, 2)
	_panel(guide.grow(-1), Color("#fffce1"), 6, 4)
	_panel(guide, color, 6, 2)
	if direction == Vector2i.ZERO:
		return
	var center := guide.get_center() + Vector2(0, -tile() * 0.24)
	var along := Vector2(direction)
	var across := along.orthogonal()
	var tip := center + along * 8
	var shoulder := center + along * 3
	draw_line(center - along * 8, tip, INK, 2.5, true)
	draw_polyline(PackedVector2Array([shoulder - across * 5, tip, shoulder + across * 5]), INK, 2.5, true)


func _draw_papers() -> void:
	for cell: Vector2i in state.stacks:
		var stack: Array = state.stacks[cell]
		var top: int = stack.back()
		var rect := _cell_rect(cell, 3)
		_panel(rect, PALE[top], 6)
		_panel(rect, PAPER[top], 6, 1.5)
		_symbol(rect.get_center(), top, PAPER[top], tile() * 0.085)
		if stack.size() == 2:
			var bottom: int = stack.front()
			var tab := Rect2(rect.end - Vector2(20, 13), Vector2(19, 12))
			_panel(tab, PAPER[bottom], 3)
			_symbol(tab.get_center(), bottom, Color.WHITE, 3.5)


func _draw_goals() -> void:
	for id in [Rules.CYAN, Rules.ORANGE]:
		for cell: Vector2i in goals[id]:
			var rect := _cell_rect(cell, 5)
			if goals[1 - id].has(cell):
				var inset := 4.0
				if id == Rules.CYAN:
					rect.size -= Vector2.ONE * inset
				else:
					rect.position += Vector2.ONE * inset
					rect.size -= Vector2.ONE * inset
			var points := [rect.position, Vector2(rect.end.x, rect.position.y),
				rect.end, Vector2(rect.position.x, rect.end.y), rect.position]
			for edge in range(4):
				draw_dashed_line(points[edge], points[edge + 1], TARGET[id], 2.0, 4.0)
			var position := rect.position + Vector2(6, 6)
			if id == Rules.ORANGE:
				position.x = rect.end.x - 6
			_symbol(position, id, TARGET[id], 3.3)


func _draw_devices() -> void:
	if state.cutter != Rules.NONE:
		_cross(_cell_rect(state.cutter, 10).get_center() + Vector2(-9, 0), RED, 5)
	if state.exit != Rules.NONE:
		draw_arc(_cell_rect(state.exit, 5).get_center() + Vector2(9, 0), 8, 0, TAU, 24, VIOLET, 2, true)
	if state.entry != Rules.NONE:
		var entry := _center(state.entry) + Vector2(0, -tile() * 0.24)
		if state.portal_owner == Rules.FIXED_PORTAL:
			entry = _center(state.entry)
		draw_circle(entry, 8, VIOLET, true, -1.0, true)
		draw_circle(entry, 3, Color.WHITE, false, 1.5, true)


func _draw_preview() -> void:
	if preview.is_empty():
		return
	var stroke := Color("#524378") if preview.valid else RED
	var center := _center(selected)
	var offset := Vector2(direction) * tile() * 0.5
	for move: Dictionary in preview.moves:
		var source := _cell_rect(move.from, 2)
		if direction.x != 0:
			var edge_x := source.end.x if direction.x > 0 else source.position.x
			if absf(edge_x - center.x - offset.x) <= 3:
				draw_line(Vector2(edge_x, source.position.y), Vector2(edge_x, source.end.y), stroke, 3, true)
		else:
			var edge_y := source.end.y if direction.y > 0 else source.position.y
			if absf(edge_y - center.y - offset.y) <= 3:
				draw_line(Vector2(source.position.x, edge_y), Vector2(source.end.x, edge_y), stroke, 3, true)
		if not Rect2i(Vector2i.ZERO, state.size).has_point(move.to):
			continue
		var ghost: Color = PALE[paper] if preview.valid else RED
		ghost.a = 0.50
		_panel(_cell_rect(move.to, 4), ghost, 5)
	for cell: Vector2i in preview.cuts:
		_cross(_center(cell), RED, 10)
	if preview.transfer_from != Rules.NONE:
		_transfer_line(preview.transfer_from, preview.transfer_to)


func _draw_animation() -> void:
	if animation.is_empty():
		return
	if animation_time < 0.70:
		var step := animation_time / 0.70
		for move: Dictionary in animation.moves:
			var center := _center(move.from).lerp(_center(move.to), step)
			var width := 0.38 + 0.62 * absf(cos(step * PI))
			var extent := Vector2.ONE * (tile() - 8)
			if animation.direction.x != 0:
				extent.x *= width
			else:
				extent.y *= width
			_panel(Rect2(center - extent / 2, extent), PALE[animation.paper].lightened(0.15 * sin(step * PI)), 6)
			if animation.get("entry_from", Rules.NONE) == move.from:
				draw_circle(center + Vector2(0, -extent.y * 0.24), 6, VIOLET, true, -1, true)
	else:
		for move: Dictionary in animation.moves:
			if move.final != Rules.NONE and move.to == move.final and move.to != animation.transfer_from:
				_panel(_cell_rect(move.final, 3), PALE[animation.paper], 6)
				_symbol(_center(move.final), animation.paper, PAPER[animation.paper], tile() * 0.085)
		if animation.get("entry_from", Rules.NONE) != Rules.NONE and animation.state.entry != Rules.NONE:
			draw_circle(_center(animation.state.entry) + Vector2(0, -tile() * 0.24), 7, VIOLET, true, -1, true)
		for cell: Vector2i in animation.cuts:
			_cross(_center(cell), RED, 10)
		if animation.transfer_from != Rules.NONE:
			_transfer_line(animation.transfer_from, animation.transfer_to)
			var jump := (animation_time - 0.70) / 0.30
			var center := _center(animation.transfer_from).lerp(_center(animation.transfer_to), jump)
			draw_circle(center, 8, PALE[animation.paper], true, -1.0, true)


func _transfer_line(from: Vector2i, to: Vector2i) -> void:
	draw_dashed_line(_center(from), _center(to), VIOLET, 2.5, 6)
	draw_circle(_center(from), 8, VIOLET, false, 2.5, true)
	draw_circle(_center(to), 12, VIOLET, false, 2.5, true)


func _cross(center: Vector2, color: Color, radius: float) -> void:
	for axis: Vector2 in [Vector2.ONE, Vector2(1, -1)]:
		draw_line(center - axis * radius, center + axis * radius, color, 2.5, true)


func _symbol(center: Vector2, id: int, color: Color, radius: float) -> void:
	if id == Rules.CYAN:
		draw_circle(center, radius, color, false, 1.6, true)
	else:
		draw_polyline(PackedVector2Array([center + Vector2(0, -radius), center + Vector2(radius, 0),
			center + Vector2(0, radius), center + Vector2(-radius, 0), center + Vector2(0, -radius)]), color, 1.6, true)


func _panel(rect: Rect2, color: Color, radius: int, border: float = 0) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color if border == 0 else Color.TRANSPARENT
	style.border_color = color
	style.set_border_width_all(int(ceilf(border)))
	style.set_corner_radius_all(radius)
	draw_style_box(style, rect)
