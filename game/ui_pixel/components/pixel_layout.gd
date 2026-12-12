extends RefCounted
## Optional layout factory for the 1.0.4 Game scene. Pass the ORIGINAL BoardView.
## UI references are returned by name for existing game.gd callbacks. No rules here.
const UI = preload("res://ui_pixel/components/pixel_ui.gd")
const TableDecor = preload("res://ui_pixel/components/table_decor.gd")

static func _page(parent: Control) -> VBoxContainer:
	var n := VBoxContainer.new()
	parent.add_child(n)
	n.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	n.add_theme_constant_override("separation", 8)
	n.mouse_filter = Control.MOUSE_FILTER_PASS
	return n

static func _v(parent: Container, separation := 8) -> VBoxContainer:
	var n := VBoxContainer.new()
	n.add_theme_constant_override("separation", separation)
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(n)
	return n

static func _h(parent: Container, separation := 8) -> HBoxContainer:
	var n := HBoxContainer.new()
	n.add_theme_constant_override("separation", separation)
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(n)
	return n

static func _progress(parent: Container, count: int) -> Array[PanelContainer]:
	if count > 6:
		var track := UI.panel(parent, "PixelTrack")
		track.custom_minimum_size = Vector2(220, 22)
		track.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.max_value = count
		bar.custom_minimum_size.y = 8
		bar.add_theme_stylebox_override("background", StyleBoxEmpty.new())
		var fill := StyleBoxFlat.new()
		fill.bg_color = UI.GREEN
		bar.add_theme_stylebox_override("fill", fill)
		track.add_child(bar)
		return [track]
	var row := _h(parent, 5)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var tiles: Array[PanelContainer] = []
	for i in count:
		var tile := UI.panel(row, "PixelTrack")
		tile.custom_minimum_size = Vector2(36, 36)
		var mark := UI.art(tile, "icons/check.png", Vector2(12, 12))
		mark.hide()
		tiles.append(tile)
	return tiles

static func _fill_progress(tiles: Array, cleared: int) -> void:
	if tiles.size() == 1 and tiles[0].get_child(0) is ProgressBar:
		tiles[0].get_child(0).value = cleared
		return
	for i in tiles.size():
		var tile: PanelContainer = tiles[i]
		_badge_style(tile, "PixelPrimary" if i < cleared else "")
		var mark: TextureRect = tile.get_child(0)
		mark.visible = i < cleared

static func update_home(u: Dictionary, cleared: int) -> void:
	_fill_progress(u.home_progress, cleared)


static func _badge_style(panel: PanelContainer, variant: String) -> void:
	if variant.is_empty():
		panel.remove_theme_stylebox_override("panel")
	else:
		panel.add_theme_stylebox_override("panel", UI.THEME.get_stylebox("normal", variant))


static func _center_width(node: Control, width: float) -> void:
	node.custom_minimum_size.x = width
	node.size_flags_horizontal = Control.SIZE_SHRINK_CENTER


static func _level_card(parent: Container, index: int, select_level: Callable) -> Dictionary:
	var button := UI.button(parent, "", select_level.bind(index), "", "", 90)
	var inset := MarginContainer.new()
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(inset)
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		inset.add_theme_constant_override("margin_" + side, 12 if side != "bottom" else 16)
	var row := _h(inset, 14)
	var badge := UI.panel(row, "PixelTrack")
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.custom_minimum_size = Vector2(62, 58)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UI.display_font(UI.label(badge, "%02d" % (index + 1), 24, true))
	var text := _v(row, 2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	var title := UI.label(text, "", 24)
	UI.display_font(title)
	var status := UI.label(text, "", 14, false, true)
	var mark := UI.art(row, "icons/next.png", Vector2(25, 25))
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return {"button": button, "badge": badge, "title": title, "status": status, "mark": mark}

static func build(root: Control, board: Control, levels: Array, cb: Dictionary) -> Dictionary:
	assert(board.get_parent() == null, "Supply the unparented original BoardView")
	UI.apply(root)
	var u := {}
	var bg := TextureRect.new()
	u.background = bg
	bg.texture = UI.texture("decor/background_tile.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_TILE
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	root.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	u.layout_margin = margin
	var pages := Control.new()
	margin.add_child(pages)

	var home := _page(pages)
	u.home_page = home
	UI.spacer(home, 28, true)
	var logo := UI.panel(home)
	_center_width(logo, 300)
	logo.custom_minimum_size.y = 84
	var logo_text := _v(logo, 0)
	logo_text.alignment = BoxContainer.ALIGNMENT_CENTER
	UI.display_font(UI.label(logo_text, "纸间折影", 36, true))
	UI.display_font(UI.label(logo_text, "PAPER FOLD", 12, true, true))
	UI.spacer(home, 14, true)
	UI.art(home, "decor/pair_idle.png", Vector2(258, 156))
	UI.label(home, "折一折，找到刚刚好的形状", 19, true, true)
	UI.spacer(home, 12, true)
	u.home_start = UI.button(home, "开始游戏", cb.start, "PixelPrimary", "next", 60)
	_center_width(u.home_start, 300)
	_center_width(UI.button(home, "选择关卡", cb.levels, "", "", 54), 300)
	UI.spacer(home, 14)
	u.home_progress = _progress(home, levels.size())
	u.home_status = UI.label(home, "", 16, true, true)
	u.home_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UI.spacer(home, 10, true)
	UI.label(home, "PIXEL PUZZLE  /  GAME JAM", 12, true, true)

	var lp := _page(pages)
	u.levels_page = lp
	var level_header := _h(lp)
	u.level_back = UI.button(level_header, "", cb.home, "", "back", 48)
	u.level_back.tooltip_text = "返回主菜单"
	u.level_back.accessibility_name = "返回主菜单"
	u.level_back.custom_minimum_size.x = 48
	u.level_back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var level_title := UI.label(level_header, "选择关卡", 28, true)
	UI.display_font(level_title)
	level_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var heading_balance := Control.new()
	heading_balance.custom_minimum_size.x = 48
	level_header.add_child(heading_balance)
	u.level_progress = UI.label(lp, "折纸手册", 16, true, true)
	u.level_tiles = _progress(lp, levels.size())
	UI.spacer(lp, 8)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lp.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 12)
	scroll.add_child(list)
	var tabs: Array[Button] = []
	var cards := []
	for i in levels.size():
		var card := _level_card(list, i, cb.select_level)
		tabs.append(card.button)
		cards.append(card)
	u.level_tabs = tabs
	u.level_cards = cards
	UI.label(lp, "完成当前关卡，解锁下一关", 15, true, true)
	UI.spacer(lp, 32)

	var g := _page(pages)
	u.game_page = g
	var header := _h(UI.panel(g))
	var title_col := _v(header, 2)
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	u.level_number = UI.label(title_col, "LEVEL", 12, false, true)
	UI.display_font(u.level_number)
	u.title_label = UI.label(title_col, "", 24)
	UI.display_font(u.title_label)
	u.difficulty = UI.label(header, "", 16, true)
	u.pause_button = UI.button(header, "", cb.pause, "", "pause", 48)
	u.pause_button.tooltip_text = "暂停"
	u.pause_button.accessibility_name = "暂停"
	u.pause_button.custom_minimum_size.x = 48
	u.pause_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	var status_panel := UI.panel(g, "PixelTrack")
	_center_width(status_panel, 150)
	var status_skin := status_panel.get_theme_stylebox("panel").duplicate() as StyleBox
	status_skin.content_margin_top = 3
	status_skin.content_margin_bottom = 7
	status_panel.add_theme_stylebox_override("panel", status_skin)
	var status_row := _h(status_panel)
	var steps_caption := UI.label(status_row, "步数", 14, true, true)
	steps_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	u.status_label = UI.label(status_row, "0", 24, true)
	u.status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.display_font(u.status_label)
	# The existing board is the only game area. No frame, sprites, filtering or rules changed.
	g.add_child(board)
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.custom_minimum_size.y = 276
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	u.guide_label = UI.label(g, "", 14, true, true)
	u.guide_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	u.guide_label.custom_minimum_size.y = 26
	var hint_panel := UI.panel(g)
	u.hint_panel = hint_panel
	var hint_row := _h(hint_panel)
	u.hint_mascot = UI.art(hint_row, "mascots/cyan_idle.png", Vector2(48, 48))
	# Reserve the same space for every hint so the touch grid stays in place.
	var hint_slot := Control.new()
	hint_slot.custom_minimum_size.y = 63
	hint_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_row.add_child(hint_slot)
	var hint_col := _page(hint_slot)
	hint_col.add_theme_constant_override("separation", 2)
	hint_col.alignment = BoxContainer.ALIGNMENT_CENTER
	u.hint_heading = UI.label(hint_col, "小纸片提醒", 12, false, true)
	UI.display_font(u.hint_heading)
	u.hint_label = UI.label(hint_col, "", 15)
	u.hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var paper_bar := _h(g, 4)
	u.paper_bar = paper_bar
	var paper_group := ButtonGroup.new()
	var paper_tabs := {}
	for entry in [["自动", -1, "PixelPrimary", ""], ["青纸", 0, "PixelCyan", "cyan"], ["橙纸", 1, "PixelOrange", "orange"]]:
		var b := UI.button(paper_bar, entry[0], cb.select_paper.bind(entry[1]), entry[2], entry[3], 48)
		b.toggle_mode = true
		b.button_group = paper_group
		paper_tabs[entry[1]] = b
	u.paper_tabs = paper_tabs
	u.paper_buttons = paper_group
	var actions := _h(g)
	u.undo_button = UI.button(actions, "撤销", cb.undo, "", "undo", 58)
	u.restart_button = UI.button(actions, "重来", cb.restart, "", "restart", 58)
	u.hint_button = UI.button(actions, "提示", cb.hint, "PixelHint", "hint", 58)
	UI.spacer(g, 26)
	var decor := TableDecor.new(g, status_panel, board, actions)
	g.add_child(decor)
	g.move_child(decor, 0)

	var overlay := ColorRect.new()
	overlay.color = Color(0.23, 0.17, 0.14, 0.48)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	u.overlay = overlay
	var center := CenterContainer.new()
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	u.dialog_center = center
	var frame := UI.panel(center)
	frame.custom_minimum_size.x = 320
	u.dialog_frame = frame
	var content := _v(frame, 10)
	var ribbon := UI.panel(content, "PixelHintPanel")
	u.dialog_ribbon = ribbon
	_center_width(ribbon, 268)
	u.overlay_title = UI.label(ribbon, "", 24, true)
	UI.display_font(u.overlay_title)
	u.overlay_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	u.dialog_hero = UI.art(content, "decor/pair_happy.png", Vector2(172, 104))
	u.overlay_note = UI.label(content, "", 16, true, true)
	u.overlay_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var stats := _h(content, 12)
	u.result_stats = stats
	for spec in [["本次步数", "actual_steps"], ["最少步数", "minimum_steps"]]:
		var c := _v(stats, 2)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UI.label(c, spec[0], 14, true, true)
		u[spec[1]] = UI.label(c, "0", 24, true)
		UI.display_font(u[spec[1]])
	stats.hide()
	u.result_progress = _h(content)
	u.result_progress.alignment = BoxContainer.ALIGNMENT_CENTER
	_fill_progress(_progress(u.result_progress, levels.size()), levels.size())
	u.result_progress.hide()
	u.overlay_actions = _v(content, 8)
	overlay.hide()
	lp.hide()
	g.hide()
	return u

static func inset_dialog(u: Dictionary, insets: Vector4) -> void:
	var center: Control = u.dialog_center
	center.offset_left = insets.x + 12
	center.offset_top = insets.y + 12
	center.offset_right = -insets.z - 12
	center.offset_bottom = -insets.w - 12

static func update_header(u: Dictionary, index: int, total: int, level: Dictionary, steps: int, save_failed: bool) -> void:
	u.level_number.text = "LEVEL %02d / %02d" % [index + 1, total]
	u.title_label.text = level.title
	u.difficulty.text = level.difficulty
	u.difficulty.add_theme_color_override("font_color", {
		"简单": UI.GREEN, "普通": Color("#935A38"), "困难": Color("#765399"),
	}.get(level.difficulty, UI.INK))
	u.status_label.text = "%d%s" % [steps, "  ·  未能自动保存" if save_failed else ""]
	u.status_label.add_theme_font_size_override("font_size", 15 if save_failed else 24)
	if save_failed:
		u.status_label.remove_theme_font_override("font")
	else:
		UI.display_font(u.status_label)

static func update_levels(u: Dictionary, nodes: Array, cleared: int) -> void:
	u.level_progress.text = "折纸手册 · 已完成 %d / %d" % [cleared, nodes.size()]
	_fill_progress(u.level_tiles, cleared)
	for i in nodes.size():
		var card: Dictionary = u.level_cards[i]
		var b: Button = card.button
		b.disabled = not nodes[i].unlocked
		var status := "未解锁" if b.disabled else ("已完成" if nodes[i].completed else "待挑战")
		card.title.text = nodes[i].title
		card.status.text = "%s · %s" % [nodes[i].difficulty, status]
		if nodes.size() > 6:
			card.status.text = nodes[i].chapter_title + " · " + status
		b.tooltip_text = "%02d %s · %s" % [i + 1, card.title.text, card.status.text]
		b.accessibility_name = b.tooltip_text
		card.mark.texture = UI.texture("icons/%s.png" % ("lock" if b.disabled else ("check" if nodes[i].completed else "next")))
		_badge_style(card.badge, "PixelPrimary" if nodes[i].completed else ("PixelHint" if nodes[i].unlocked else ""))

static func update_hint(u: Dictionary, hint: Dictionary, stage: int, selection: int, blocked: bool, won: bool, can_undo: bool, active_paper := -1, invalid_preview := false) -> void:
	var dead := hint.has("undo")
	var valid_hint := hint.has("paper")
	var complete := valid_hint and stage == 2
	u.hint_heading.text = "操作提醒" if invalid_preview else ("需要调整一下" if dead else ("提示 · %d/2" % stage if valid_hint else "小纸片提醒"))
	u.hint_panel.theme_type_variation = &"PixelDeadPanel" if dead or invalid_preview else (&"PixelHintPanel" if valid_hint else &"")
	var color := "orange" if (valid_hint and hint.paper == 1) else "cyan"
	u.hint_mascot.texture = UI.texture("mascots/%s_%s.png" % [color, "think" if dead or valid_hint or invalid_preview else "idle"])
	u.hint_button.text = "显示方向" if valid_hint and stage == 1 else ("已提示" if complete else "提示")
	UI.style_action(u.hint_button, "PixelHint", "" if stage == 1 else "hint")
	u.hint_button.disabled = blocked or won or dead or complete
	UI.style_action(u.undo_button, "PixelHint" if dead else "", "undo")
	u.undo_button.disabled = blocked or not can_undo
	for id in u.paper_tabs:
		var variant: String = "PixelPrimary" if id == selection else ""
		if valid_hint and active_paper != hint.paper and id == hint.paper:
			variant = "PixelHint"
		UI.style_action(u.paper_tabs[id], variant, "cyan" if id == 0 else ("orange" if id == 1 else ""))
		var tab: Button = u.paper_tabs[id]
		if id == selection:
			tab.add_theme_stylebox_override("pressed", UI.THEME.get_stylebox("normal", "PixelPrimary"))
		else:
			tab.remove_theme_stylebox_override("pressed")

static func decorate_dialog(u: Dictionary, kind: String) -> void:
	u.result_stats.hide()
	u.result_progress.hide()
	u.dialog_hero.texture = UI.texture("decor/pair_happy.png" if kind == "result" else "mascots/cyan_think.png")
	u.dialog_hero.custom_minimum_size = Vector2(172, 104) if kind == "result" else Vector2(72, 72)
	for i in u.overlay_actions.get_child_count():
		var b: Button = u.overlay_actions.get_child(i)
		var icon_name := "next" if i == 0 else ""
		if b.text.contains("保存并返回"):
			icon_name = "home"
		elif b.text.contains("保存"):
			icon_name = "save"
		elif b.text.contains("重玩"):
			icon_name = "restart"
		elif b.text.contains("返回") or b.text == "取消":
			icon_name = "back"
		UI.style_action(b, "PixelPrimary" if i == 0 else ("PixelHint" if kind == "switch" and i == 1 else ""), icon_name)

static func mark_dialog_warning(u: Dictionary, warning: bool) -> void:
	_badge_style(u.dialog_ribbon, "")
	u.dialog_ribbon.theme_type_variation = &"PixelDeadPanel" if warning else &"PixelHintPanel"
	u.overlay_note.add_theme_color_override("font_color", Color("#8C4B3D") if warning else UI.MUTED)

static func result_stats(u: Dictionary, actual: int, minimum: int, last: bool, save_failed: bool) -> void:
	# No score or reward system: appearance only. Preserve current-run stats, even on final level.
	u.overlay_title.text = "全部通关啦！" if last else ("完美折叠！" if actual == minimum else "折叠成功！")
	u.overlay_note.text = "所有关卡，全部完成！" if last else ("刚刚好的每一折！" if actual == minimum else "又完成了一道折纸谜题！")
	if not save_failed and not last and actual != minimum:
		_badge_style(u.dialog_ribbon, "PixelPrimary")
	if save_failed:
		u.overlay_note.text += "\n进度暂未写入存档，返回前会重试。"
	u.actual_steps.text = str(actual)
	u.minimum_steps.text = str(minimum)
	u.actual_steps.add_theme_color_override("font_color", UI.GREEN if actual == minimum else UI.INK)
	u.result_stats.show()
	if last:
		u.dialog_hero.texture = UI.texture("decor/trophy.png")
		u.result_progress.show()
		# Same callbacks, return to level list becomes primary on final clear.
		for child in u.overlay_actions.get_children():
			if child.text.contains("返回选关"):
				u.overlay_actions.move_child(child, 0)
				UI.style_action(child, "PixelPrimary", "next")
			elif child.text.contains("重玩"):
				child.text = "重玩本关"
				UI.style_action(child, "", "restart")
