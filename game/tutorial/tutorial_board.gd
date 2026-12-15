extends "res://presentation/board_view.gd"

const Step = preload("res://tutorial/tutorial_step.gd")
const Pointer = preload("res://tutorial/effects/gesture_pointer.gd")
const Player = preload("res://tutorial/tutorial_player.gd")

signal grade_changed(grade: int)
var shown_grade := 0
signal caption_changed(message: String, success: bool)
var player: Player
var playback_rate := 1.0
var pointer := Pointer.make()
var pointer_at := Vector2i.ZERO
var swipe := Vector2i.ZERO
var pointer_time := -1.0
var paper_opacity := 1.0
var glow := 0.0
var success := false
var caption := ""
var transferred := -1.0


func set_rate(rate: float) -> void:
	playback_rate = rate


# A demo uses the chapter tiles but never the full-screen scenery margins.
func uses_scenery() -> bool:
	return false


func _ready() -> void:
	super._ready()
	stop()


func play(prepared: Player, art: Resource) -> void:
	stop()
	apply_art(art)
	player = prepared
	goals = player.goals
	player.seek(self, 0.0)
	show()
	set_process(true)


func stop() -> void:
	hide()
	set_process(false)
	player = null
	clear_push()
	rotor.finish()
	state = {}
	animation = {}
	caption = ""
	success = false


func _process(delta: float) -> void:
	if player:
		var advance := delta * playback_rate
		super._process(advance)
		player.seek(self, player.elapsed + advance)


func render_fold(step, clip: Dictionary, t: float, caption_override := "") -> void:
	animation = {}
	vine.reset()
	chosen_layer = Rules.AUTO
	var switch_layer: bool = Rules.paper_at(clip.before,step.start) != step.paper
	var valid: bool = clip.fold.valid
	var note: String = step.prompt
	transferred = t-clip.landing if clip.fold.transfer_from != Rules.NONE else -1.0
	var won := false
	state = clip.before
	if state.has("wave") and shown_grade != state.wave.grade:
		shown_grade = state.wave.grade
		grade_changed.emit(shown_grade)
	glow = 0.0
	pointer_time = -1
	pointer_at = step.start
	swipe = step.direction
	paper = step.paper
	direction = step.direction
	if t < Step.PRESS and clip.first:
		glow = sin(PI*t/Step.PRESS)
		note = clip.initial_prompt
	if switch_layer and t < Step.PRESS:
		swipe = Vector2i.ZERO
		pointer_time = t
	if switch_layer and t >= 0.6 and t < Step.RELEASE:
		chosen_layer = step.paper
		if t < Step.DRAG:
			note = Rules.LABELS[step.paper]+"已选中，再滑动"
	if Step.PRESS <= t and t < Step.RELEASE+0.22:
		pointer_time = t-Step.PRESS
	if Step.DRAG <= t and (t < Step.RELEASE or not valid):
		preview = clip.fold
		selected = step.start
		if valid:
			motion.shown = preview
			motion.angle = FoldRenderer.DRAG_ANGLE * smoothstep(Step.DRAG,Step.HELD,t)
	elif valid and Step.RELEASE <= t and t < clip.landing:
		state = clip.during
		animation = clip.fold
		animation_duration = clip.landing-Step.RELEASE
		animation_landing = 0.44/animation_duration
		animation_start_angle = FoldRenderer.DRAG_ANGLE
		animation_time = (t-Step.RELEASE)/animation_duration
	elif valid and t >= clip.landing:
		state = clip.after
		if t < clip.landing+0.86 and clip.fold.steps.back().kind == "vine":
			state = clip.fold.landed
			vine.active = clip.fold.steps.back().indices
			vine.phase = (t-clip.landing)/0.86
		note = step.prompt if vine.active else step.result_note
		won = clip.fold.clear and not vine.active
	if t>=Step.RELEASE and t<clip.landing and valid:
		if clip.fold.transfer_from!=Rules.NONE:
			note = "留意星光出口"
		elif clip.fold.has("entry_from"):
			note = "入口跟着纸张移动"
	if caption_override != "":
		note = caption_override
	if note != caption or won != success:
		caption = note
		success = won
		caption_changed.emit(note, won)
	queue_redraw()


# Only fade paper during the loop transition. The board and targets stay put.
func _draw_papers(stacks: Dictionary) -> void:
	super._draw_papers(stacks)
	if paper_opacity >= 1.0:
		return
	for cell: Vector2i in stacks:
		var tint: Color = cell_colors[(cell.x + cell.y) % 2]
		tint.a = 1.0 - paper_opacity
		draw_rect(_cell_rect(cell), tint)


func _draw_goals(stacks: Dictionary, entry: Vector2i) -> void:
	super._draw_goals({} if paper_opacity < 0.5 else stacks, entry)


func _draw() -> void:
	super._draw()
	if state.is_empty():
		return
	if glow > 0 or success:
		for color in goals.size():
			for cell: Vector2i in goals[color]:
				var ink: Color = PAPER[color]
				ink.a = 0.85 * paper_opacity if success else glow
				draw_rect(_cell_rect(cell).grow(-3), ink, false, 3)
	if transferred>=0.0 and transferred<0.9:
		var flash := Color(1.0,0.98,0.75,sin(PI*transferred/0.9))
		for cell in state.stacks:
			if paper in state.stacks[cell]:
				draw_rect(_cell_rect(cell,5),flash,false,3)
	if state.entry != Rules.NONE and animation.is_empty() and transferred<0.0:
		var pulse := 0.5+0.5*sin(player.elapsed*5.0)
		for cell in [state.entry,state.exit]:
			var focus := _cell_rect(cell,3)
			draw_rect(focus,Color(1,0.87,0.48,0.4+pulse*0.5),false,2)
	if player.guide.id in ["vine","helper"] and player.elapsed < Step.PRESS:
		draw_rect(_cell_rect(player.clips[0].step.start,2),Color(1,0.96,0.62,glow),false,3)
	if pointer_time < 0:
		return
	var start := _center(pointer_at)
	var axis := Vector2(swipe)
	var across := axis.orthogonal()
	var drag := smoothstep(Step.DRAG-Step.PRESS, Step.HELD-Step.PRESS, pointer_time)
	var target := start + axis * tile() * 0.92
	var pos := start.lerp(target, drag)
	pos.y += (1.0 - smoothstep(0.0,0.38,pointer_time)) * 22
	var press := clampf((pointer_time-0.32)/0.35, 0.0, 1.0)
	if press > 0 and press < 1:
		draw_arc(start, 6+press*14, 0, TAU, 24, Color(1,1,0.9,1-press), 3)
	if drag < 0.72 and swipe != Vector2i.ZERO:
		var neck := target-axis*9
		for width in [7,3]:
			var color := Color("#fff8df") if width == 7 else INK
			draw_line(start, target, color, width)
			draw_polyline(PackedVector2Array([neck+across*7,target,neck-across*7]),color,width)
	var release := smoothstep(Step.RELEASE-Step.PRESS,Step.RELEASE-Step.PRESS+0.22,pointer_time) if swipe!=Vector2i.ZERO else smoothstep(0.80,1.16,pointer_time)
	var scale_factor := 1.0-0.12*press*(1.0-release)
	pos.y += release*12
	if preview.get("reason","")=="one_side":
		pos.y += 14*drag
	draw_texture_rect(pointer,Rect2(pos.round()-Vector2(8,1),(Vector2(30,36)*scale_factor).round()),false,Color(1,1,1,1-release))
