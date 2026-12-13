extends Control

const UI = preload("res://ui_pixel/components/pixel_ui.gd")
const Card = preload("res://tutorial/tutorial_card.gd")
const Player = preload("res://tutorial/tutorial_player.gd")
const Skins = preload("res://tutorial/themes/skin_resolver.gd")
const ART := [preload("res://themes/forest.tres"), preload("res://themes/ocean.tres"),
	preload("res://themes/sky.tres")]
const GUIDES := [preload("res://tutorial/guides/fold_goal.tres"),
	preload("res://tutorial/guides/wall.tres"), preload("res://tutorial/guides/cutter.tres"),
	preload("res://tutorial/guides/portal.tres")]

var card := Card.new()
var background := TextureRect.new()
var menu := CenterContainer.new()
var panel: PanelContainer
var tabs: Array[Button] = []
var buttons: Array[Button] = []
var play_all: Button
var heading: Label
var current := 0
var remaining: Array[int] = []


func _ready() -> void:
	UI.apply(self)
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(background)
	background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(menu)
	menu.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	panel = UI.panel(menu)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 304
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	heading = UI.label(column, "", 23, true)
	UI.display_font(heading)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	for i in ART.size():
		tabs.append(UI.button(row, ["森林", "海洋", "天空"][i], select_theme.bind(i), "", "", 44))
	for i in GUIDES.size():
		var b := UI.button(column, GUIDES[i].title, open_guide.bind(i))
		b.icon = GUIDES[i].icon
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 32)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		buttons.append(b)
	play_all = UI.button(column, "连续播放", start_series)
	add_child(card)
	card.build(advance, close)
	resized.connect(_resize_card)
	_resize_card()
	select_theme(0)


func _resize_card() -> void:
	card.apply_insets(Vector4.ZERO)


func select_theme(index: int) -> void:
	close()
	current = index
	var art: Resource = ART[index]
	var skin := Skins.resolve(art)
	background.texture = art.background
	heading.text = art.display_name + " · 教学预览"
	heading.add_theme_color_override("font_color", art.ink)
	panel.add_theme_stylebox_override("panel", skin.box(skin.paper, art.rim, 18, 6))
	for i in tabs.size():
		skin.style_button(tabs[i], art, i == index)
	for b in buttons:
		skin.style_button(b, art, false)
	skin.style_button(play_all, art, true)


func open_guide(index: int) -> void:
	remaining.assign([index])
	advance()


func start_series() -> void:
	remaining.assign([0, 1, 2] if current == 0 else range(GUIDES.size()))
	advance()


func advance() -> void:
	if remaining.is_empty():
		close()
		return
	var guide: Resource = GUIDES[remaining.pop_front()]
	var player := Player.new()
	if not player.prepare(guide):
		push_error("无法播放教学 " + guide.id)
		close()
		return
	menu.hide()
	card.present(player, ART[current], not remaining.is_empty(), false)
	if remaining.is_empty():
		card.continue_button.text = "返回预览"


func close() -> void:
	remaining.clear()
	card.dismiss()
	menu.show()


func _unhandled_input(event: InputEvent) -> void:
	if card.visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
