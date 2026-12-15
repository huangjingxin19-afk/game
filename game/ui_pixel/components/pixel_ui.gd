extends RefCounted
## Presentation-only helpers. No dependency on rules/session/hint solver.
const THEME = preload("res://ui_pixel/pixel_theme.tres")
const DISPLAY_FONT = preload("res://ui_pixel/fonts/fusion-pixel-12px-proportional-zh_hans.otf")
const ASSET := "res://ui_pixel/assets/"
const INK := Color("#59463D")
const MUTED := Color("#806A53")
const GREEN := Color("#4F896C")

static func display_font(node: Control) -> void:
	node.add_theme_font_override("font", DISPLAY_FONT)

static func texture(path: String) -> Texture2D:
	return load(ASSET + path) as Texture2D

static func apply(root: Control) -> void:
	root.theme = THEME
	# UI subtree only. Do not change project-wide filtering or the board.

static func button(parent: Container, title: String, callback: Callable, variant := "", icon_name := "", height := 54) -> Button:
	var b := Button.new()
	b.text = title
	b.custom_minimum_size.y = height
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.add_theme_font_size_override("font_size", 18)
	display_font(b)
	b.theme_type_variation = StringName(variant)
	if icon_name != "":
		b.icon = texture("icons/%s.png" % icon_name)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 24)
	if callback.is_valid():
		b.pressed.connect(callback)
	parent.add_child(b)
	return b

static func label(parent: Container, title: String, points := 18, centered := false, muted := false) -> Label:
	var n := Label.new()
	n.text = title
	n.add_theme_font_size_override("font_size", points)
	if centered:
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if muted:
		n.add_theme_color_override("font_color", MUTED)
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(n)
	return n

static func art(parent: Container, path: String, extent: Vector2) -> TextureRect:
	var n := TextureRect.new()
	n.texture = texture(path)
	n.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	n.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	n.custom_minimum_size = extent
	n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(n)
	return n

static func panel(parent: Container, variant := "") -> PanelContainer:
	var n := PanelContainer.new()
	n.theme_type_variation = StringName(variant)
	n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parent.add_child(n)
	return n

static func spacer(parent: Container, extent := 0, expand := false) -> Control:
	var n := Control.new()
	n.custom_minimum_size.y = extent
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if expand:
		n.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(n)
	return n

static func style_action(b: Button, variant: String, icon_name := "") -> void:
	b.theme_type_variation = StringName(variant)
	b.icon = texture("icons/%s.png" % icon_name) if icon_name != "" else null
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width", 24)


static func draw_book(atlas: Button, unseen: bool, offset := Vector2.ZERO, scale_factor := 1.0) -> void:
	var ink := Color("694b37")
	atlas.draw_set_transform(offset + Vector2(0,1 if atlas.button_pressed else 0),0,Vector2.ONE*scale_factor)
	for spec in [[2,4,22,19,ink],[3,3,20,21,ink],[4,4,18,19,Color("b77544")],
			[4,18,18,4,Color("e6b880")],[6,19,16,2,Color("fff0c6")],[4,4,18,14,Color("f4ca82")],
			[6,4,1,14,Color("b07d51")],[8,6,12,10,Color("ffeac1")],[15,17,3,6,Color("ba5340")]]:
		atlas.draw_rect(Rect2(spec[0],spec[1],spec[2],spec[3]),spec[4])
	for i in 6:
		atlas.draw_rect(Rect2(10+i,8+i,8-i,1),Color("658864"))
	if unseen:
		for y in 7:
			var w: int = [1,2,3,5,3,2,1][y]
			atlas.draw_rect(Rect2(21-w,1+y,w*2,1),Color("fff7db"))
			atlas.draw_rect(Rect2(22-w,1+y,w*2-1,1),Color("ef9545"))
	atlas.draw_set_transform(Vector2.ZERO)
