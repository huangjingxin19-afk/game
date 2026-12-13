extends ColorRect

const UI = preload("res://ui_pixel/components/pixel_ui.gd")
const Demo = preload("res://tutorial/tutorial_board.gd")
const Skins = preload("res://tutorial/themes/skin_resolver.gd")
const Decor = preload("res://tutorial/effects/theme_decor.gd")

var panel: PanelContainer
var stage: PanelContainer
var decor := Decor.new()
var ink := UI.INK

var inset := MarginContainer.new()
var close_button: Button
var status: Label
var check: TextureRect
var demo := Demo.new()
var title: Label
var note: Label
var icon: TextureRect
var continue_button: Button


func build(on_continue: Callable, on_close: Callable) -> void:
	color = Color("#39291E88")
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(inset)
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := VBoxContainer.new()
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	inset.add_child(center)
	panel = UI.panel(center)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	panel.add_child(body)
	var overlay := Control.new()
	panel.add_child(overlay)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(decor)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	body.add_child(header)
	icon = TextureRect.new()
	icon.custom_minimum_size = Vector2(50, 50)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	header.add_child(icon)
	title = UI.label(header, "", 23)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.display_font(title)
	close_button = UI.button(header, "", on_close, "", "close", 44)
	close_button.custom_minimum_size.x = 44
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_button.tooltip_text = "关闭教学"
	close_button.accessibility_name = "关闭教学"
	note = UI.label(body, "", 16, true)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stage = UI.panel(body, "PixelHintPanel")
	demo.custom_minimum_size.y = 224
	demo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(demo)
	demo.caption_changed.connect(_caption)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	body.add_child(row)
	check = UI.art(row, "icons/check.png", Vector2(18,18))
	status = UI.label(row, "", 17, true)
	UI.display_font(status)
	continue_button = UI.button(body, "开始折纸", on_continue, "PixelPrimary", "", 46)
	hide()


func apply_insets(safe: Vector4) -> void:
	inset.add_theme_constant_override("margin_left",22 + int(safe.x))
	inset.add_theme_constant_override("margin_right",22 + int(safe.z))
	inset.add_theme_constant_override("margin_top",int(safe.y))
	inset.add_theme_constant_override("margin_bottom",int(safe.w))
	demo.custom_minimum_size.y = clampf(size.y-safe.y-safe.w-275, 140, 224)


func _apply_skin(art: Resource) -> void:
	var skin := Skins.resolve(art)
	var original: bool = skin == Skins.DEFAULT
	color = skin.shade
	ink = UI.INK if original else art.ink
	for label in [title, note]:
		label.add_theme_color_override("font_color", ink)
	if original:
		panel.remove_theme_stylebox_override("panel")
		stage.remove_theme_stylebox_override("panel")
	else:
		panel.add_theme_stylebox_override("panel", skin.box(skin.paper, art.rim, 17, 6))
		stage.add_theme_stylebox_override("panel", skin.box(art.dark_cell, art.rim, 9))
	skin.style_button(continue_button, art, true)
	skin.style_button(close_button, art, false)
	decor.skin = skin
	_caption("", false)


func _caption(message: String, success: bool) -> void:
	status.text = message
	status.add_theme_color_override("font_color", decor.skin.accent if success else ink)
	check.visible = success
	decor.won = success
	decor.queue_redraw()


func present(player, art: Resource, has_next: bool, replay: bool) -> void:
	var guide = player.guide
	if not art:
		art = preload("res://themes/default.tres")
	_apply_skin(art)
	title.text = guide.title
	note.text = guide.note
	icon.texture = guide.icon
	continue_button.text = "下一条" if has_next else ("返回暂停" if replay else "开始折纸")
	demo.play(player, art)
	show()
	continue_button.grab_focus()


func dismiss() -> void:
	demo.stop()
	hide()
