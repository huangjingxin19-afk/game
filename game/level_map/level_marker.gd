extends Button

const UI = preload("res://ui_pixel/components/pixel_ui.gd")
const LOCK = preload("res://ui_pixel/assets/icons/lock.png")
const CHECK = preload("res://ui_pixel/assets/icons/check.png")
const DONE = preload("res://ui_pixel/assets/skins/cyan.png")
const ACTIVE = preload("res://ui_pixel/assets/skins/hint.png")
const OPEN = preload("res://ui_pixel/assets/skins/primary.png")
const LOCKED = preload("res://ui_pixel/assets/skins/card_locked.png")

var number: int
var data: Dictionary
var current: bool
var flash := 0.0

func highlight() -> void:
	flash = 0.55
	set_process(true)

func _process(delta: float) -> void:
	flash = maxf(0, flash-delta)
	queue_redraw()
	if flash == 0:
		set_process(false)

func _init() -> void:
	# The map owns pointer capture so a drag can start on any marker.
	set_process(false)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	flat = true
	size = Vector2(30,30)

func configure(slot: int, node: Dictionary, selected: bool) -> void:
	number = slot + 1
	data = node
	current = selected
	disabled = not node.get("unlocked", false)
	var status := "未解锁" if disabled else "可挑战"
	if data.is_empty():
		status = "敬请期待"
	elif data.completed:
		status = "已完成"
	accessibility_name = "%02d %s %s %s" % [number,node.get("title",""),node.get("difficulty",""),status]
	queue_redraw()

func _draw() -> void:
	var done: bool = data.get("completed",false)
	var skin := LOCKED if disabled else (ACTIVE if current else (DONE if done else OPEN))
	var color := Color("82765e") if disabled else (Color("794b27") if current else Color("385942"))
	draw_texture_rect(skin,Rect2(1,1,28,29),false,Color("fff7e9") if data.is_empty() else Color.WHITE)
	draw_string(UI.DISPLAY_FONT,Vector2(0,19),"%02d" % number,HORIZONTAL_ALIGNMENT_CENTER,30,12,color)
	if done or disabled:
		draw_circle(Vector2(26,25),6,Color("faf3d8"))
		draw_texture_rect(CHECK if done else LOCK,Rect2(19,18,14,14),false)
	if flash > 0:
		draw_rect(Rect2(0,0,30,30),Color("ffda71",minf(1,flash*4)),false,2)
	if has_focus():
		draw_rect(Rect2(0,0,30,30),UI.INK,false,1)
