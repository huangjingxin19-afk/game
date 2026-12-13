extends Control

const Preview = preload("res://presentation/blower_preview.gd")
const BROWN := Color("#59463d")
const TEAL := Color("#226e67")
const DIRECTIONS := ["向右", "向下", "向左", "向上"]
const SHAPES := ["凸形纸", "单格纸", "缺角纸", "剪开双片"]
var board := Preview.new()
var choices := []
var status := Label.new()
var phase := Label.new()
var paused := false
var cue_button: Button
var theme_choice: OptionButton
var column := VBoxContainer.new()


func _ready() -> void:
	add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 24)
	column.add_theme_constant_override("separation", 10)
	_label("纸间折影    /    道具试验台", 16, TEAL)
	var skins := _row()
	theme_choice = OptionButton.new()
	for label in ["海洋 · 潮涌", "天空 · 阵风"]:
		theme_choice.add_item(label)
	_style(theme_choice)
	theme_choice.add_theme_color_override("font_focus_color", BROWN)
	skins.add_child(theme_choice)
	theme_choice.item_selected.connect(func(_i): _reset())
	cue_button = Button.new()
	cue_button.text = "预告"
	_style(cue_button, true)
	skins.add_child(cue_button)
	cue_button.pressed.connect(_toggle_cue)
	column.add_child(status)
	status.add_theme_color_override("font_color", BROWN)
	board.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(board)
	column.add_child(phase)
	phase.add_theme_color_override("font_color", TEAL)
	var headings := _row()
	for item in ["风向", "风力"]:
		var label := Label.new()
		label.text = item
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		label.add_theme_font_size_override("font_size", 15)
		label.add_theme_color_override("font_color", BROWN)
		headings.add_child(label)
	var row := _row()
	_choice(row, DIRECTIONS, 1)
	_choice(row, ["1 档","2 档","3 档"], 1)
	row = _row()
	_choice(row, SHAPES, 0)
	_choice(row, ["紧邻","间隔 1 格","间隔 2 格","间隔 3 格"], 1)
	_choice(row, ["常速","半速","¼ 速"], 0)
	row = _row()
	for caption in ["吹风","暂停 / 继续","单帧","重置"]:
		var button := Button.new()
		button.text = caption
		_style(button, caption == "吹风")
		row.add_child(button)
		button.pressed.connect(_action.bind(caption))
	_reset()


func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	return row


func _label(caption: String, pixels: int, color: Color) -> void:
	var label := Label.new()
	label.text = caption
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", pixels)
	column.add_child(label)


func _style(button: Button, accent := false) -> void:
	button.custom_minimum_size.y = 42
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 15)
	for key in ["normal","hover","pressed","focus","hover_pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = TEAL if accent else Color("#ead9bb")
		if key in ["hover","pressed","hover_pressed"]:
			style.bg_color = style.bg_color.darkened(0.09)
		style.set_corner_radius_all(5)
		style.content_margin_left = 9
		if key == "focus":
			style.draw_center = false
			style.border_color = Color("#d58540")
			style.set_border_width_all(2)
		button.add_theme_stylebox_override(key, style)
		var field: String = "font_color" if key == "normal" else "font_" + key + "_color"
		button.add_theme_color_override(field, Color.WHITE if accent else BROWN)


func _choice(row: Control, items: Array, initial: int) -> void:
	var option := OptionButton.new()
	for item in items:
		option.add_item(item)
	option.select(initial)
	_style(option)
	option.add_theme_color_override("font_focus_color", BROWN)
	row.add_child(option)
	if choices.size() < 4:
		option.item_selected.connect(func(_i): _reset())
	choices.append(option)


func _toggle_cue() -> void:
	if board.elapsed >= 0:
		return
	board.push.armed = not board.push.armed
	cue_button.text = "取消预告" if board.push.armed else "预告"
	_show_phase()


func _reset() -> void:
	paused = false
	cue_button.text = "预告"
	board.setup(choices[0].selected, choices[1].selected+1, choices[2].selected, choices[3].selected, theme_choice.selected)
	var cells_along_axis := 7 if board.facing % 2 == 0 else 6
	var limit: int = cells_along_axis - board.power - board.depth
	for i in choices[3].item_count:
		choices[3].set_item_disabled(i, i > limit)
	choices[3].select(board.gap)
	board.sample_time(-1)
	status.text = "%s吹动 %d 格    ·    %s" % [DIRECTIONS[board.facing], board.power, SHAPES[choices[2].selected]]
	_show_phase()


func _show_phase() -> void:
	var t := board.elapsed
	cue_button.disabled = t >= 0
	if t >= 0:
		cue_button.text = "预告"
	if t < 0:
		phase.text = "预告中" if board.push.armed else "待机"
	elif t < board.contact():
		phase.text = "起浪" if theme_choice.selected == 0 else "送风"
	elif board.moving == 0:
		phase.text = "纸边抬起"
	elif board.moving < 1:
		phase.text = "随浪移动" if theme_choice.selected == 0 else "随风移动"
	elif t < board.duration():
		phase.text = "纸张落下"
	else:
		phase.text = "已落稳"


func _action(caption: String) -> void:
	match caption:
		"吹风":
			paused = false
			board.sample_time(0)
		"暂停 / 继续":
			paused = not paused
		"单帧":
			paused = true
			if board.elapsed < 0:
				board.push.time += 1.0/24
				board.push.light = move_toward(board.push.light, float(board.push.armed), 5.0/24)
				board.queue_redraw()
			else:
				board.sample_time(maxf(board.elapsed, 0) + 1.0/24)
		"重置":
			_reset()
	_show_phase()


func _process(delta: float) -> void:
	if paused or board.push == null:
		return
	var step: float = delta * [1.0, 0.5, 0.25][choices[4].selected]
	if board.elapsed < 0.24:
		board.push.time += step
		board.push.light = move_toward(board.push.light, float(board.push.armed), step*5)
		board.queue_redraw()
	if board.elapsed >= 0 and board.elapsed < board.duration():
		board.sample_time(board.elapsed + step)
		_show_phase()
