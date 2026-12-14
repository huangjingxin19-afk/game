extends "res://presentation/board_view.gd"

const Pointer = preload("res://tutorial/effects/gesture_pointer.gd")
const Player = preload("res://tutorial/tutorial_player.gd")

signal caption_changed(message: String, success: bool)
var player: Player
var pointer := Pointer.make()
var pointer_at := Vector2i.ZERO
var swipe := Vector2i.ZERO
var pointer_time := -1.0
var paper_opacity := 1.0
var glow := 0.0
var success := false
var caption := ""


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
		super._process(delta)
		player.seek(self, player.elapsed + delta)


func render_fold(step, clip: Dictionary, t: float, caption_override := "") -> void:
	animation = {}
	vine.reset()
	chosen_layer = Rules.AUTO
	var switch_layer: bool = Rules.paper_at(clip.before,step.start) != step.paper
	if switch_layer and t >= 0.55 and t < 1.4:
		chosen_layer = step.paper
	pointer_time = -1
	glow = 0.0
	var note: String = step.prompt
	var won := false
	if t < 1.4:
		state = clip.before
		if t < 0.8:
			glow = sin(PI*t/0.8)
			note = player.guide.initial_prompt if clip.first else step.prompt
	elif t < 2.9:
		state = clip.during
		animation = clip.fold
		animation_duration = 1.5
		animation_landing = 0.85
		# Map the held drag into the first part of the real fold arc.
		var progress := (t-1.4)/1.5
		animation_time = 0.25 * progress + 0.75 * progress * progress
	else:
		state = clip.after
		if t < 3.76 and clip.fold.steps.back().kind == "vine":
			state = clip.fold.landed
			vine.active = clip.fold.steps.back().indices
			vine.phase = (t-2.9)/0.86
		note = step.prompt if vine.active else step.result_note
		won = clip.fold.clear
	if switch_layer and t < 0.8:
		pointer_at = step.start
		swipe = Vector2i.ZERO
		pointer_time = t
	if t >= 0.8 and t < 2.3:
		pointer_at = step.start
		swipe = step.direction
		pointer_time = t - 0.8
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
	if pointer_time < 0:
		return
	var start := _center(pointer_at)
	var axis := Vector2(swipe)
	var across := axis.orthogonal()
	var drag := smoothstep(0.60, 1.50, pointer_time)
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
	draw_texture_rect(pointer,Rect2(pos.round()-Vector2(8,1), Vector2(30,36)),false)
