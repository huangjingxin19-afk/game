extends Resource

@export_enum("default", "forest", "ocean", "sky") var motif := "default"
@export var accent := Color("#487052")
@export var button := Color("#b3dac2")
@export var paper := Color("#fffbee")
@export var shade := Color("#39291E88")


func box(fill: Color, outline: Color, padding: int, depth := 3) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = outline
	style.set_border_width_all(2)
	style.border_width_bottom += depth
	style.set_corner_radius_all(5)
	style.corner_detail = 1
	style.anti_aliasing = false
	style.set_content_margin_all(padding)
	return style


func style_button(node: Button, art: Resource, primary: bool) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		node.remove_theme_stylebox_override(state)
		var key: String = "font_color" if state == "normal" else "font_" + state + "_color"
		node.remove_theme_color_override(key)
		if motif == "default":
			continue
		node.add_theme_color_override(key, art.ink)
		var fill := button if primary else paper
		var pressed: bool = state in ["pressed", "hover_pressed"]
		if state == "hover":
			fill = fill.lightened(0.2)
		elif pressed:
			fill = fill.darkened(0.1)
		var style := box(fill, art.rim, 5, 1 if pressed else 4)
		if state == "focus":
			style = box(Color.TRANSPARENT, accent, 0, 0)
			style.draw_center = false
			style.set_expand_margin_all(2)
		node.add_theme_stylebox_override(state, style)
