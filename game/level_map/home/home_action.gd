extends Button
## The map owns pointer capture, including drags starting on the sign.
const UI = preload("res://ui_pixel/components/pixel_ui.gd")
const SIGNS = [preload("../assets/home/wood.png"), preload("../assets/home/ship.png"), preload("../assets/home/puff.png")]
const ARROW = preload("../assets/home/arrow.png")
var chapter := 0
var label := ""
var destination := ""
var held := false
var shade := 0.0

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(125,48)
	flat = true
	for state in ["normal","pressed","hover","disabled","hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())

func configure(title: String, slot: int) -> void:
	label = title
	destination = "%s %02d" % [["森林","浅海","云端"][slot/10],slot%10+1]
	accessibility_name = label + " " + destination
	queue_redraw()

func tick(delta: float) -> void:
	var value := move_toward(shade,1.0 if held or button_pressed else 0.0,delta*(12 if held else 7))
	if value != shade:
		shade = value
		queue_redraw()

func _draw() -> void:
	draw_texture_rect(SIGNS[chapter],Rect2(-1,-5,127,56),false,Color.WHITE.darkened(shade*0.13))
	draw_texture(ARROW,Vector2(29,12))
	draw_string(UI.DISPLAY_FONT,Vector2(32,22),label,HORIZONTAL_ALIGNMENT_CENTER,70,12,Color(["584333","41575d","574e69"][chapter]))
	draw_string(UI.DISPLAY_FONT,Vector2(25,35),destination,HORIZONTAL_ALIGNMENT_CENTER,76,12,Color(["715a43","526c70","706985"][chapter]))
