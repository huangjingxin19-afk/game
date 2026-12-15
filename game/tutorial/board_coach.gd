extends Control
## Non-interactive overlay. Only the real gesture handler can commit a move.
const UI = preload("res://ui_pixel/components/pixel_ui.gd")
const Rules = preload("res://board/fold_rules.gd")
const HAND = preload("res://tutorial/effects/gesture_pointer.gd")
const LESSONS := ["forest_001","forest_002","forest_003"]
var game
var board: Control
var panel := PanelContainer.new()
var text: Label
var hand := HAND.make()
var lesson := -1
var elapsed := 0.0
var action := {}
var pointing := false
var highlight := -1
var guiding_goals := false
var touched := false
var history_size := -1


func attach(root) -> void:
	game = root
	board = game.board
	board.add_child(self)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(panel)
	text = UI.label(panel,"",16,true)
	text.mouse_filter = MOUSE_FILTER_IGNORE
	hide()
	set_process(false)


func begin(level_id: String, show_goals := true) -> void:
	lesson = LESSONS.find(level_id) if not game.completed_ids.has(level_id) else -1
	guiding_goals = show_goals and lesson >= 0
	history_size = -1
	hide()
	set_process(lesson >= 0)
	if lesson >= 0:
		panel.add_theme_stylebox_override("panel",game.pixel_nodes.toast.get_theme_stylebox("panel"))
		_reset()


func _reset() -> void:
	history_size = game.session.history.size()
	elapsed = 0.0
	touched = false
	action = game.hint_table.suggest(game.level_index,game.session.state,game.session.history)


func _process(delta: float) -> void:
	if not game.game_page.visible or game.modal!="" or game.animating or game.session == null:
		hide()
		return
	if game.completed_ids.has(game.levels[game.level_index].id):
		hide()
		set_process(false)
		return
	if history_size != game.session.history.size():
		_reset()
	if not game.hint_result.is_empty() or game.pixel_nodes.toast.visible:
		hide()
		return
	pointing = false
	highlight = -1
	if game.gesture.active:
		touched = true
		elapsed = 0.0
		if lesson==0 and game.gesture.cell==action.get("cell",Rules.NONE):
			if game.gesture.direction==Vector2i.ZERO:
				var words := {Vector2i.RIGHT:"向右",Vector2i.LEFT:"向左",Vector2i.UP:"向上",Vector2i.DOWN:"向下"}
				_say(words[action.direction]+"滑动")
				return
			if game.candidate.get("valid",false) and game.gesture.direction==action.direction:
				_say("松开手指，完成折叠")
				return
		hide()
		return
	elapsed += delta
	if touched and elapsed<1.5:
		hide()
		return
	match lesson:
		0:
			if elapsed<1.6 and not touched and history_size==0:
				highlight = 0
				_say("把青纸折进虚线框里")
			else:
				_point()
		1:
			if not touched and elapsed<3.3 and history_size==0:
				highlight = 0
				_say("换个起点，折痕也会变")
			else:
				hide()
		2:
			if history_size==0 and not touched and elapsed<5.0:
				highlight = 0 if elapsed<2.5 else 1
				_say("青纸盖住圆圈" if highlight==0 else "橙纸盖住菱形")
			else:
				hide()


func _point() -> void:
	if action.has("undo"):
		_say("点「撤销」，再试一次")
	elif action.has("cell"):
		pointing = true
		_say("按住亮起的纸格，向右滑动" if lesson==0 and history_size==0 else "从亮起的纸格沿箭头滑动")
	else:
		hide()


func _say(message: String) -> void:
	if text.text!=message:
		text.text = message
		panel.reset_size()
	panel.position = Vector2((size.x-panel.size.x)/2,minf(size.y-panel.size.y-6,board.board_rect().end.y+28)).round()
	show()
	queue_redraw()


func _draw() -> void:
	if highlight>=0 and guiding_goals:
		var local := elapsed - (2.5 if lesson==2 and highlight==1 else 0.0)
		var alpha := pow(sin(PI * minf(1, local / 1.15) * 2),2)
		var ink: Color = board.TARGET[highlight]
		if lesson==2:
			for cell in board.state.stacks:
				if highlight in board.state.stacks[cell]:
					draw_rect(board._cell_rect(cell,3),Color(ink,0.15*alpha))
		for cell in board.goals[highlight]:
			var done: bool = highlight in board.state.stacks.get(cell,[])
			if not done or local < 0.575:
				board.cues.goal_frame(self, board._marker_rect(cell), ink, alpha * (0.34 if done else 1.0))
	if not pointing:
		return
	var cell: Vector2i = action.cell
	var axis := Vector2(action.direction)
	var r: Rect2 = board._cell_rect(cell,2)
	draw_texture_rect(board.HINT_TEX,r,false)
	var origin := r.get_center()
	var tip: Vector2 = origin+axis*board.tile()*0.77
	var across := axis.orthogonal()
	for width in [7,3]:
		var ink: Color = board.INK if width==3 else Color("fff8df")
		draw_line(origin,tip,ink,width)
		draw_polyline(PackedVector2Array([tip-axis*8+across*7,tip,tip-axis*8-across*7]),ink,width)
	var delay := 5.0 if lesson==1 else (1.5 if touched else 1.6)
	var phase := fposmod(maxf(0,elapsed-delay),2.65)
	var fade := smoothstep(0.0,0.28,phase)*(1.0-smoothstep(1.92,2.25,phase))
	var press := smoothstep(0.25,0.52,phase)*(1.0-smoothstep(1.74,2.05,phase))
	var pos := origin.lerp(tip,smoothstep(0.68,1.55,phase))
	pos.y += 4+(1-press)*10
	draw_texture_rect(hand,Rect2(pos.round()-Vector2(8,1),(Vector2(30,36)*(1-0.12*press)).round()),false,Color(1,1,1,fade))
