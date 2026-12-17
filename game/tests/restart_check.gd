extends SceneTree

const Rules = preload("res://board/fold_rules.gd")
const Store = preload("res://board/progress_store.gd")
var game
var failures := 0
var protected := 0
var overlaps := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(game.levels[game.level_index].id + " " + label)

# Short puzzles can finish before the second move. Try alternative legal folds too.
func advance(s, count: int) -> bool:
	if count == 0:
		return true
	for cell in s.state.stacks:
		for paper in s.state.stacks[cell]:
			for direction in Rules.DIRECTIONS:
				if s.commit(s.preview(paper, cell, direction)):
					s.take_steps()
					if not s.won() and advance(s, count - 1):
						return true
					s.undo()
	return false

func exercise() -> void:
	var s = game.session
	var button: Button = game.restart_button
	check(button.disabled and s.history.is_empty(), "disabled at start")
	if advance(s, 1):
		game._refresh()
		check(not button.disabled, "enabled after one")
		button.pressed.emit()
		check(game.modal == "" and s.history.is_empty(), "one-step restart")
	if advance(s, 2):
		protected += 1
		for stack in s.state.stacks.values():
			if stack.size() > 1:
				game.selection = stack.front()
				overlaps += 1
				break
		game._refresh()
		var paper: int = game.selection
		var revision: int = s.revision
		var actions: Array = s.actions.duplicate(true)
		button.pressed.emit()
		var menu = game.overlay_actions
		check(game.modal == "restart" and menu.get_child(0).has_focus(), "safe focus")
		check(game.overlay_note.text.contains("2 步") and menu.get_child(1).disabled, "guard")
		menu.get_child(1).pressed.emit()
		check(game.modal == "restart" and s.revision == revision, "double tap")
		menu.get_child(0).pressed.emit()
		check(game.modal == "" and game.selection == paper and s.actions == actions, "continue")
		button.pressed.emit()
		game._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		check(game.modal == "" and s.revision == revision and game.selection == paper, "back")
		button.pressed.emit()
		await create_timer(0.30).timeout
		check(not menu.get_child(1).disabled, "confirmation enabled")
		menu.get_child(1).pressed.emit()
		check(game.modal == "" and s.state == s.initial and s.actions.is_empty() and button.disabled, "reset")
	else:
		print("No two-step unfinished path: ", game.levels[game.level_index].id)
	if advance(s, 3):
		game._refresh()
		button.pressed.emit()
		check(game.modal == "restart" and game.overlay_note.text.contains("3 步"), "three steps")
		game._back()
		game._undo()
		game._undo()
		button.pressed.emit()
		check(game.modal == "" and s.history.is_empty(), "one step after undo")
	while not s.won():
		var h: Dictionary = game.hint_table.suggest(game.level_index, s.state, s.history)
		if not h.has("paper") or not s.commit(s.preview(h.paper, h.cell, h.direction)):
			check(false, "replay setup")
			return
		s.take_steps()
	game._persist()
	game._show_result()
	for action in game.overlay_actions.get_children():
		if action.text in ["重玩", "重玩本关", "重新挑战"]:
			action.pressed.emit()
			break
	check(game.modal == "" and s.history.is_empty(), "direct result replay")

func run() -> void:
	var path := "user://restart-%d.json" % OS.get_process_id()
	game = preload("res://scenes/game.tscn").instantiate()
	game.store = Store.new(game.levels, path)
	root.add_child(game)
	game.pixel_nodes.level_map.skip_intro()
	for id in game.tutorials.guides:
		game.tutorials.read_ids[id] = true
	for level in game.levels:
		game.completed_ids[level.id] = true
	for i in 36:
		if i < 30:
			game._open_level(i)
		else:
			game.challenges.show(i - 30, game)
		await process_frame
		await exercise()
		game._show_levels()
	print("36 levels, protected: ", protected, ", layered: ", overlaps, ", failures: ", failures)
	for player in game.find_children("*", "AudioStreamPlayer", true, false):
		player.stop()
	await process_frame
	game.challenges.store.clear()
	game.store.clear_progress()
	game.queue_free()
	await process_frame
	await create_timer(0.4).timeout
	quit(int(failures > 0))
