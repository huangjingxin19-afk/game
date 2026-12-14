extends Node2D
## Drawn behind the gameplay controls and outside the board, with no input handling.

const CYAN = preload("res://ui_pixel/assets/mascots/cyan_idle.png")
const ORANGE = preload("res://ui_pixel/assets/mascots/orange_idle.png")
const SHADOW := Color("#BA7B494F")
const PAPER := Color("#FFEDC9")
const PAPER_SHADE := Color("#E8B986")
const PAPER_LIGHT := Color("#FFF7E0")
const EDGE := Color("#A87853")
const FAINT_EDGE := Color("#CCA474")
const CORNER_INK := Color("#82AA9166")
const VIGNETTE_SIZE := Vector2(92, 54)

const Painter = preload("res://presentation/platform_art.gd")
const FRIENDS := {
	"forest": preload("res://themes/forest_friends.png"),
	"ocean": preload("res://themes/ocean_friends.png"),
	"sky": preload("res://themes/sky_friends.png"),
}
var suggest_undo := false
var cast := 0
var painter := Painter.new()
var plaques: Array[Control] = []
var page: Control
var counter: Control
var board: Control
var actions: Control


func _init(game_page: Control, step_panel: Control, board_view: Control, action_row: Control) -> void:
	page = game_page
	counter = step_panel
	board = board_view
	actions = action_row


func _ready() -> void:
	name = "TableDecor"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for control: Control in [page, board, actions]:
		control.item_rect_changed.connect(queue_redraw)


func bind_plaques(nodes: Array[Control]) -> void:
	plaques = nodes
	for c in plaques:
		c.item_rect_changed.connect(queue_redraw)
		if c is BaseButton:
			c.button_down.connect(queue_redraw)
			c.button_up.connect(queue_redraw)


# Keep the cast stable when a piece is clipped, split or temporarily hidden.
func set_cast(initial: Dictionary) -> void:
	var mask := 0
	for stack in initial.stacks.values():
		for color in stack:
			mask |= 1 << int(color)
	if cast != mask:
		cast = mask
		queue_redraw()


# The two strips with characters scale uniformly. Extend only the outermost
# background pixels to the sides, leaving characters and landing places intact.
func _band(tex: Texture2D, src_y: float, rows: float, y: float, height: float,
		width: float, keep_ratio := false) -> void:
	if height <= 0:
		return
	var span := minf(width, roundf(215.0 * height / rows)) if keep_ratio else width
	var pad := floorf((width - span) * 0.5)
	if pad > 0:
		draw_texture_rect_region(tex, Rect2(0,y,pad,height), Rect2(0,src_y,1,rows))
		draw_texture_rect_region(tex, Rect2(pad+span,y,width-pad-span,height), Rect2(214,src_y,1,rows))
	draw_texture_rect_region(tex, Rect2(pad,y,span,height), Rect2(0,src_y,215,rows))


func _scene(art: Resource) -> void:
	var tex: Texture2D = art.background
	var viewport := get_viewport_rect().size
	var face: Rect2 = board.board_rect()
	face.position += board.global_position
	var header_end := plaques[0].get_global_rect().end.y + 6
	var controls_y := actions.global_position.y - 6
	var upper_end := minf(floorf(face.position.y - 8), header_end + 114)
	var lower_start := ceilf(face.end.y + 16)
	lower_start += clampf(controls_y - lower_start - 146, 0, 26)
	var unit := minf(2, viewport.x / 215.0)
	var upper_start := maxf(header_end, upper_end - 50 * unit)
	var lower_end := minf(controls_y, lower_start + 73 * unit)
	draw_set_transform(-global_position, 0)
	_band(tex, 0, 50, 0, upper_start, viewport.x)
	_band(tex, 50, 50, upper_start, upper_end-upper_start, viewport.x, art.id == "sky")
	_band(tex, 100, 177, upper_end, lower_start-upper_end, viewport.x)
	_band(tex, 277, 73, lower_start, lower_end-lower_start, viewport.x, true)
	_band(tex, 350, 60, lower_end, viewport.y-lower_end, viewport.x)
	# Reuse the scenery transform so the foreground stays registered on short screens.
	if FRIENDS.has(art.id):
		var friends: Texture2D = FRIENDS[art.id]
		if art.id == "sky" and cast & 1:
			_band(friends, 292, 50, upper_start, upper_end-upper_start, viewport.x, true)
		for color in 4:
			if cast & (1 << color):
				_band(friends, color * 73, 73, lower_start, lower_end-lower_start, viewport.x, true)
	draw_set_transform(-global_position, 0, Vector2(2,2))
	painter.setup(self, art)
	for i in plaques.size():
		var c := plaques[i]
		var rect := c.get_global_rect()
		var pressed := c is BaseButton and (c as BaseButton).button_pressed
		painter.plaque(roundi(rect.position.x/2), roundi(rect.position.y/2)+int(pressed),
				roundi(rect.size.x/2), roundi(rect.size.y/2)-int(pressed), i, suggest_undo)
	draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	if board.uses_scenery():
		_scene(board.stage_art)
		return
	var step_rect := counter.get_rect()
	var board_top: float = board.position.y + board.board_rect().position.y - 8.0
	var floor_y := floorf(board_top - 5.0)
	var right_side := page.size.x - step_rect.end.x
	var available_width := minf(step_rect.position.x, right_side) - 8.0
	var available_height := floor_y - step_rect.position.y
	var group_scale := minf(1.0, minf(available_width / VIGNETTE_SIZE.x,
		available_height / VIGNETTE_SIZE.y))
	if group_scale > 0.0:
		_draw_vignette(Vector2(step_rect.position.x * 0.5, floor_y), group_scale, CYAN)
		_draw_vignette(Vector2(step_rect.end.x + right_side * 0.5, floor_y), group_scale, ORANGE)

	var footer_height := page.size.y - actions.get_rect().end.y
	var boat_scale := minf(1.0, (footer_height - 5.0) / 22.0)
	if boat_scale > 0.0:
		draw_set_transform(Vector2(page.size.x - 46.0, page.size.y - 3.0).round(),
			0.0, Vector2.ONE * boat_scale)
		_draw_shadow(Vector2(0, -3), Vector2(24, 3))
		_draw_boat()
		draw_set_transform(Vector2(page.size.x + 9.0, page.size.y + 6.0).round(), PI * 0.75)
		_draw_offcut()

	if floor_y > step_rect.position.y:
		draw_set_transform(Vector2(-13, step_rect.position.y + 13.0).round())
		_draw_offcut()

	draw_set_transform(Vector2(page.size.x + 2.0, -9.0).round())
	_draw_corner_pixels()
	draw_set_transform(Vector2(-3.0, page.size.y + 9.0).round(), PI)
	_draw_corner_pixels()
	draw_set_transform(Vector2.ZERO)


func _draw_vignette(origin: Vector2, scale_factor: float, mascot: Texture2D) -> void:
	draw_set_transform(origin.round(), 0.0, Vector2.ONE * scale_factor)
	_draw_shadow(Vector2(0, -6), Vector2(43, 6))
	if mascot == CYAN:
		_draw_scrap()
	else:
		_draw_crane()
	draw_texture_rect(mascot, Rect2(-39, -54, 53, 53), false)
	draw_set_transform(Vector2.ZERO)


func _draw_shadow(center: Vector2, radius: Vector2) -> void:
	var wide := Rect2(center - Vector2(radius.x, radius.y * 0.58),
		Vector2(radius.x * 2.0, radius.y * 1.16))
	var middle := Rect2(center - Vector2(radius.x * 0.83, radius.y),
		Vector2(radius.x * 1.66, radius.y * 2.0))
	var vertices := PackedVector2Array([Vector2(middle.position.x, middle.position.y),
		Vector2(middle.end.x, middle.position.y), Vector2(wide.end.x, wide.position.y),
		Vector2(wide.end.x, wide.end.y), Vector2(middle.end.x, middle.end.y),
		Vector2(middle.position.x, middle.end.y), Vector2(wide.position.x, wide.end.y),
		Vector2(wide.position.x, wide.position.y)])
	draw_colored_polygon(vertices, SHADOW)


func _draw_scrap() -> void:
	_paper_polygon([Vector2(5, -7), Vector2(9, -18), Vector2(31, -24),
		Vector2(39, -11), Vector2(36, -5)], PAPER)
	_paper_polygon([Vector2(20, -10), Vector2(31, -24), Vector2(39, -11)], PAPER_LIGHT)


func _draw_crane() -> void:
	_paper_polygon([Vector2(14, -21), Vector2(18, -27), Vector2(22, -27), Vector2(25, -24),
		Vector2(26, -16), Vector2(40, -30), Vector2(37, -17), Vector2(44, -19),
		Vector2(38, -10), Vector2(34, -5), Vector2(25, -6), Vector2(23, -14),
		Vector2(21, -23), Vector2(18, -24)], PAPER)
	_paper_polygon([Vector2(26, -16), Vector2(40, -30), Vector2(35, -12),
		Vector2(25, -6)], PAPER_LIGHT)
	_paper_polygon([Vector2(35, -12), Vector2(44, -19), Vector2(34, -5),
		Vector2(25, -6)], PAPER_SHADE)


func _draw_boat() -> void:
	_paper_polygon([Vector2(-20, -14), Vector2(0, -10), Vector2(20, -14),
		Vector2(12, -4), Vector2(-12, -4)], PAPER_SHADE)
	_paper_polygon([Vector2(-12, -8), Vector2(-2, -19), Vector2(7, -12),
		Vector2(13, -9)], PAPER_LIGHT)
	_paper_polygon([Vector2(-20, -14), Vector2(0, -10), Vector2(20, -14),
		Vector2(12, -8), Vector2(0, -6), Vector2(-12, -8)], PAPER)


func _draw_offcut() -> void:
	var shape := [Vector2(-13, -6), Vector2(3, -7), Vector2(3, -5), Vector2(9, -5),
		Vector2(9, -3), Vector2(17, -3), Vector2(17, -1), Vector2(23, -1),
		Vector2(20, 2), Vector2(14, 3), Vector2(14, 5), Vector2(8, 6), Vector2(-13, 12)]
	draw_colored_polygon(PackedVector2Array(shape), PAPER_LIGHT)
	draw_polyline(PackedVector2Array(shape.slice(1, 12)), FAINT_EDGE, 1.0)


func _draw_corner_pixels() -> void:
	for point: Vector2 in [Vector2(-10, 0), Vector2(-5, 0), Vector2(0, 0),
			Vector2(-5, 5), Vector2(0, 10)]:
		draw_rect(Rect2(point, Vector2(3, 3)), CORNER_INK)


func _paper_polygon(points: Array, fill: Color) -> void:
	var vertices := PackedVector2Array(points)
	draw_colored_polygon(vertices, fill)
	vertices.append(vertices[0])
	draw_polyline(vertices, EDGE, 1.5)
