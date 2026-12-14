extends HBoxContainer
## Shared by the automatic tutorial card and the atlas. Never changes Engine.time_scale.
const UI = preload("res://ui_pixel/components/pixel_ui.gd")
const Settings = preload("res://level_map/home/home_settings.gd")
var buttons: Array[Button] = []


func bind_settings(settings: Settings, demo: Control) -> void:
	add_theme_constant_override("separation",4)
	custom_minimum_size.y = 42
	var label := UI.label(self,"倍速",15,true)
	UI.display_font(label)
	label.custom_minimum_size.x = 44
	var group := ButtonGroup.new()
	for rate: float in Settings.DEMO_SPEEDS:
		var b := UI.button(self,str(rate).trim_suffix(".0")+"×",settings.select_demo_speed.bind(rate),"","",42)
		b.accessibility_name = "演示速度 "+b.text
		b.toggle_mode = true
		b.button_group = group
		b.add_theme_font_size_override("font_size",16)
		for state in ["normal","hover","pressed","hover_pressed","focus"]:
			var box := StyleBoxFlat.new()
			var selected: bool = state in ["pressed","hover_pressed"]
			box.bg_color = Color("a9d9b9") if selected else Color("fffaf0")
			box.border_color = Color("48765c") if selected else Color("a38262")
			box.set_border_width_all(2)
			box.border_width_bottom = 2 if selected else 4
			box.set_corner_radius_all(3)
			box.corner_detail = 1
			box.anti_aliasing = false
			if state=="focus":
				box.draw_center = false
				box.border_color = Color("bc863d")
				box.set_border_width_all(1)
			b.add_theme_stylebox_override(state,box)
		for color in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
			b.add_theme_color_override(color,UI.INK)
		buttons.append(b)
	settings.demo_speed_changed.connect(_sync)
	settings.demo_speed_changed.connect(demo.set_rate)
	demo.set_rate(settings.demo_speed)
	_sync(settings.demo_speed)


func _sync(rate: float) -> void:
	buttons[Settings.DEMO_SPEEDS.find(rate)].button_pressed = true
