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
	var header := _h(g, 8)
	u.banner = UI.panel(header)
	u.banner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title_col := _v(u.banner, 1)
	u.level_number = UI.label(title_col, "", 14, true)
	UI.display_font(u.level_number)
	u.title_label = UI.label(title_col, "", 22, true)
	UI.display_font(u.title_label)
	var status_panel := UI.panel(header)
	u.counter = status_panel
	status_panel.custom_minimum_size.x = 80
	var status_col := _v(status_panel, 1)
	u.steps_caption = UI.label(status_col, "步数", 14, true)
	UI.display_font(u.steps_caption)
	u.status_label = UI.label(status_col, "0", 22, true)
	UI.display_font(u.status_label)
	u.pause_button = UI.button(header, "", cb.pause, "", "pause", 52)
	u.pause_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	u.pause_button.tooltip_text = "暂停"
	u.pause_button.accessibility_name = "暂停"
	u.pause_button.custom_minimum_size.x = 56
	u.pause_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	g.add_child(board)
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.custom_minimum_size.y = 276
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# An overlay keeps notifications from changing gesture coordinates.
	u.toast = PanelContainer.new()
	board.add_child(u.toast)
	u.toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	u.hint_label = UI.label(u.toast, "", 16, true)
	u.toast.hide()
	UI.spacer(g, 36)
	var actions := _h(g)
	u.undo_button = UI.button(actions, "撤销", cb.undo, "", "undo", 58)
	u.restart_button = UI.button(actions, "重来", cb.restart, "", "restart", 58)
	u.hint_button = UI.button(actions, "提示", cb.hint, "PixelHint", "hint", 58)
	UI.spacer(g, 26)
	var decor := TableDecor.new(g, status_panel, board, actions)
	decor.bind_plaques([u.banner,u.counter,u.pause_button,u.undo_button,u.restart_button,u.hint_button])
	g.add_child(decor)
	g.move_child(decor, 0)
	u.decor = decor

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
	var art = level.art
	u.level_number.text = "%s  ·  %02d / %02d" % [art.display_name, index+1, total]
	u.title_label.text = level.title
	u.steps_caption.text = "存档失败" if save_failed else "步数"
	u.status_label.text = str(steps)
	if u.get("art") != art:
		u.art = art
		u.decor.queue_redraw()
		for item in [u.banner,u.counter,u.toast]:
			item.add_theme_stylebox_override("panel", _skin(art,art.panel,false,item != u.toast))
		for item in [u.title_label,u.level_number,u.status_label,u.steps_caption,u.hint_label]:
			item.add_theme_color_override("font_color",art.ink)
		for button in [u.pause_button,u.undo_button,u.restart_button,u.hint_button]:
			var fill: Color = Color("#ffe078") if button == u.hint_button else art.panel
			for key in ["normal","hover","pressed","hover_pressed","disabled"]:
				var tint := fill
				if key == "disabled":
					tint = fill.lerp(art.rim,0.21)
				elif key == "hover":
					tint = fill.lightened(0.18)
				button.add_theme_stylebox_override(key, _skin(art,tint,key.contains("pressed")))
			button.add_theme_color_override("font_color",art.ink)
			button.add_theme_color_override("font_disabled_color",art.ink.lightened(0.23))


static func _skin(art: Resource, fill: Color, pressed := false, plaque := true) -> StyleBox:
	if plaque and art.has_scenery():
		var blank := StyleBoxEmpty.new()
		var margins := [9, 7 if pressed else 5, 9, 7 if pressed else 9]
		for side in 4:
			blank.set_content_margin(side, margins[side])
		return blank
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = art.rim
	style.set_border_width_all(3)
	style.border_width_bottom = 2 if pressed else 6
	style.set_corner_radius_all(10 if art.id == "sky" else 5)
	style.corner_detail = 2
	style.anti_aliasing = false
	style.shadow_color = Color(art.ink,0.55)
	style.shadow_size = 1
	style.shadow_offset = Vector2(0,1 if pressed else 3)
	style.content_margin_left = 9
	style.content_margin_right = 9
	style.content_margin_top = 8 if pressed else 5
	style.content_margin_bottom = 6 if pressed else 9
	return style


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

static func update_hint(u: Dictionary, hint: Dictionary, stage: int, blocked: bool, won: bool, can_undo: bool) -> void:
	var dead := hint.has("undo")
	var complete := hint.has("paper") and stage == 2
	u.hint_button.text = "方向" if stage == 1 else ("已提示" if complete else "提示")
	u.hint_button.disabled = blocked or won or dead or complete
	u.undo_button.disabled = blocked or not can_undo


static func decorate_dialog(u: Dictionary, kind: String) -> void:
	u.result_stats.hide()
	u.result_progress.hide()
	u.dialog_hero.texture = UI.texture("decor/pair_happy.png" if kind == "result" else "mascots/cyan_think.png")
	u.dialog_hero.custom_minimum_size = Vector2(172, 104) if kind == "result" else Vector2(72, 72)
	for i in u.overlay_actions.get_child_count():
		var b: Button = u.overlay_actions.get_child(i)
		var icon_name := "next" if i == 0 else ""
		if b.text == "查看教学":
			icon_name = "hint"
		elif b.text.contains("保存并返回"):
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
