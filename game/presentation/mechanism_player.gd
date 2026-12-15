extends RefCounted
## Presentation only. No Session, persistence or rule callbacks.
const Renderer = preload("res://presentation/fold_renderer.gd")
var playing := false
var _generation := 0


func cancel(board: Control, final_state: Dictionary) -> void:
	_generation += 1
	board.cues.clear()
	playing = false
	board.animation = {}
	board.pending_fold = {}
	board.motion.reset()
	board.clear_push()
	board.rotor.finish()
	board.vine.reset()
	board.scissors.park(final_state)
	board.state = final_state
	board.queue_redraw()


func play(board: Control, steps: Array, during: Dictionary, fold: Dictionary, frame: Callable,
		release := {}, on_lock := Callable(), on_cue := Callable()) -> bool:
	_generation += 1
	var token := _generation
	playing = true
	var tree := board.get_tree()
	if on_lock.is_valid():
		on_lock.call()
	if not release.is_empty():
		board.animation_start_angle = release.angle if release.matching else 0.0
		board.animation_start_velocity = release.velocity if release.matching else 0.0
		if not release.matching and release.angle > 0.0:
			# Let the previously lifted flap return before showing the committed one.
			board.state = release.before
			board.pending_fold = fold
			board.motion.shown = release.shown
			board.motion.angle = release.angle
			board.motion.period_override = board.motion.TURN_TIME
			var remaining: float = release.angle / Renderer.DRAG_ANGLE * board.motion.TURN_TIME
			while remaining > 0:
				await tree.process_frame
				if not is_instance_valid(board) or token != _generation:
					return false
				remaining -= board.get_process_delta_time()
			board.pending_fold = {}
			board.motion.reset()
	# Use the turn's built-in windup. Briefly show the next trigger on the
	# settled sheet only when two or more mechanisms chain together.
	for step: Dictionary in steps:
		var crab_cut: bool = step.kind == "scissors" and board.scissors.ocean and step.bites.any(func(bite): return not bite.colors.is_empty())
		if steps.size() >= 3 and (step.kind == "wave" or crab_cut):
			board.cues.preparing = step.kind
			board.cues.bites = step.get("bites", [])
			var lead := 0.14
			while lead > 0:
				board.queue_redraw()
				await tree.process_frame
				if not is_instance_valid(board) or token != _generation:
					return false
				lead -= board.get_process_delta_time()
			board.cues.preparing = ""
			board.cues.bites = []
		match step.kind:
			"fold":
				board.state = during
				board.animation = fold
				board.configure_fold_timing(fold)
				frame.call(0.0)
				var elapsed := 0.0
				while elapsed < board.animation_duration:
					await tree.process_frame
					if not is_instance_valid(board) or token != _generation:
						return false
					elapsed += board.get_process_delta_time()
					frame.call(minf(1.0, elapsed/board.animation_duration))
				board.animation = {}
			"wave":
				var w: Dictionary = board.state.wave
				var motion := preload("blower/push_motion.gd").new()
				motion.prepare_plan(board.state, "sky" if board.stage_art != null and board.stage_art.id == "sky" else "ocean", w.cell, w.direction, w.grade, step.data)
				board.push = motion
				motion.speed = 1.6
				motion.start()
				var sky: bool = board.stage_art != null and board.stage_art.id == "sky"
				var impacted := false
				if on_cue.is_valid():
					on_cue.call(&"gust_push" if sky else &"tide_push")
				while board.push == motion and motion.flow.elapsed < motion.flow.duration():
					await tree.process_frame
					if not is_instance_valid(board) or token != _generation:
						return false
					if not impacted and motion.impact_time >= 0 and on_cue.is_valid():
						impacted = true
						on_cue.call(&"gust_impact" if sky else &"tide_impact")
				board.clear_push()
			"vine":
				board.vine.active = step.indices
				board.vine.phase = 0.0
				if on_cue.is_valid():
					on_cue.call(&"plate_press")
				while board.vine.phase < 1.0:
					await tree.process_frame
					if not is_instance_valid(board) or token != _generation:
						return false
					var previous: float = board.vine.phase
					board.vine.phase += board.get_process_delta_time()/0.86
					if on_cue.is_valid():
						if previous < board.vine.TRAVEL_START and board.vine.phase >= board.vine.TRAVEL_START:
							on_cue.call(&"vine_travel")
						if previous < board.vine.SINK_START and board.vine.phase >= board.vine.SINK_START:
							on_cue.call(&"log_sink")
					board.queue_redraw()
				board.vine.reset()
			"turn":
				board.rotor.start(step.data)
				if on_cue.is_valid():
					var button: Vector2i = board.state.turntable.button
					if button == Vector2i(-1, -1):
						on_cue.call(&"vortex_spin")
					else:
						on_cue.call(&"cloud_button" if board.state.stacks.has(button) else &"cloud_release")
						on_cue.call(&"pinwheel_turn")
				while board.rotor.t < board.rotor.duration():
					await tree.process_frame
					if not is_instance_valid(board) or token != _generation:
						return false
				board.rotor.finish()
			"scissors":
				board.scissors.start([step])
				board.state = board.scissors.shown_state
				while board.scissors.active:
					await tree.process_frame
					if not is_instance_valid(board) or token != _generation:
						return false
					board.scissors.tick(board.get_process_delta_time(), on_cue)
					board.queue_redraw()
		board.state = step.state
		board.queue_redraw()
	playing = false
	return true
