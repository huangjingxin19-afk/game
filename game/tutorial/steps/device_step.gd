extends "res://tutorial/tutorial_step.gd"

const Level = preload("res://levels/level_data.gd")
const CONTACT := 2.76
const FEEDBACK_TIME := 0.84
const FADE := 0.25

@export var new_example: Level
@export var intro := ""
@export var folding_note := ""
@export var effect_note := ""
@export var fade_out := false
@export var show_success := false


func prepare(before: Dictionary, goals: Array) -> Dictionary:
	# Both portal examples share one card and the same empty goal lists.
	if new_example:
		var level := new_example.to_level()
		if level.is_empty() or level.goals != goals:
			return {}
		before = level.state
	var clip := super.prepare(before, goals)
	if clip.is_empty():
		return {}
	var fold: Dictionary = clip.fold
	if not (fold.has("entry_from") or fold.transfer_from != Rules.NONE or not fold.cuts.is_empty()):
		return {}
	clip.intro_time = 1.6 if new_example or before.portal_owner == Rules.FIXED_PORTAL else 0.8
	clip.length = clip.intro_time - 0.8 + CONTACT + FEEDBACK_TIME + hold
	return clip


func render(board, clip: Dictionary, time: float) -> void:
	board.help_cell = Rules.NONE
	var t: float = time - clip.intro_time + 0.8
	if time < clip.intro_time:
		_still(board, clip.before, intro, false)
		if clip.before.cutter != Rules.NONE:
			board.help_cell = clip.before.cutter
		elif clip.before.portal_owner == Rules.FIXED_PORTAL and time >= 0.8:
			board.help_cell = clip.before.exit
		else:
			board.help_cell = clip.before.entry
		if new_example:
			board.paper_opacity *= smoothstep(0.0, FADE, time)
	elif t < CONTACT:
		var instruction := folding_note if t >= 2.3 and not folding_note.is_empty() else prompt
		board.render_fold({"prompt": instruction, "start": start, "direction": direction},
			clip, maxf(0.8, t))
	elif t < CONTACT + FEEDBACK_TIME:
		# Stretch the short landing portion so the cut and the transfer remain legible.
		var progress := (t - CONTACT) / FEEDBACK_TIME
		_still(board, clip.during, effect_note, false)
		board.animation = clip.fold
		board.animation_duration = 1.5
		board.animation_landing = 0.85
		board.animation_time = lerpf(0.85, 1.0, progress)
	else:
		_still(board, clip.after, result_note, clip.fold.clear or show_success)
		if clip.fold.has("entry_from"):
			board.help_cell = clip.after.entry
		elif clip.fold.transfer_from != Rules.NONE:
			board.help_cell = clip.after.exit
		if fade_out:
			board.paper_opacity *= smoothstep(0.0, FADE, clip.length - time)


func _still(board, snapshot: Dictionary, message: String, won: bool) -> void:
	board.state = snapshot
	board.animation = {}
	board.pointer_time = -1.0
	board.glow = 0.0
	_caption(board, message, won)
	board.queue_redraw()


func _caption(board, message: String, won: bool) -> void:
	if board.caption != message or board.success != won:
		board.caption = message
		board.success = won
		board.caption_changed.emit(message, won)
