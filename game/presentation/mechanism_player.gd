extends RefCounted
## Presentation only. No Session, persistence or rule callbacks.
var playing := false
var _generation := 0


func cancel(board: Control, final_state: Dictionary) -> void:
	_generation += 1
	playing = false
	board.animation = {}
	board.pending_fold = {}
	board.motion.reset()
	board.rotor.finish()
	board.scissors.park(final_state)
	board.state = final_state
	board.queue_redraw()


func play(board: Control, steps: Array, during: Dictionary, fold: Dictionary, frame: Callable) -> void:
	_generation += 1
	var token := _generation
	playing = true
	var tree := board.get_tree()
	for step: Dictionary in steps:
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
						return
					elapsed += board.get_process_delta_time()
					frame.call(minf(1.0, elapsed/board.animation_duration))
				board.animation = {}
			"turn":
				board.rotor.start(step.data)
				while board.rotor.t < board.rotor.duration():
					await tree.process_frame
					if not is_instance_valid(board) or token != _generation:
						return
				board.rotor.finish()
			"scissors":
				board.scissors.start([step])
				board.state = board.scissors.shown_state
				while board.scissors.active:
					await tree.process_frame
					if not is_instance_valid(board) or token != _generation:
						return
					board.scissors.tick(board.get_process_delta_time())
					board.queue_redraw()
		board.state = step.state
		board.queue_redraw()
	playing = false
