extends RefCounted
const Catalog = preload("res://levels/challenges/challenge_catalog.gd")
const Store = preload("res://board/challenge_store.gd")
const Table = preload("res://board/hint_table.gd")

var store := Store.new()
var main := {}
var current := {}
# Snapshot before the winning move is persisted. The store already holds
# the new minimum by the time the animation reaches the result dialog.
var previous := {}
var pairs := []

func attach(game) -> void:
	if game.store.path!="user://paper-fold-progress.json":
		store.path = game.store.path+".challenges.json"
	store.restore()
	for i in 3:
		pairs.append(Catalog.pair(i))
	game.pixel_nodes.level_map.branch_selected.connect(show.bind(game))

func refresh(game) -> void:
	var map = game.pixel_nodes.level_map
	for i in Catalog.ANCHORS.size():
		var level: Dictionary = pairs[i/2][i%2]
		var r := store.record(level)
		var status := 2 if r.get("won",false) else (1 if r.has("revision") else 0)
		map.branches[i] = status if Catalog.unlocked(i,game.completed_ids) else -1
		if map.branches[i] != 0:
			map.branch_cues.erase(i)
	map.queue_redraw()

func show(index: int, game) -> void:
	if not Catalog.unlocked(index,game.completed_ids):
		game.pixel_nodes.level_map.notify("通过第 %d 关解锁此挑战" % Catalog.ANCHORS[index])
		game.game_audio.play_cue(&"ui_locked")
		return
	enter(pairs[index/2][index%2].id, game)

func unlock_note(number: int) -> String:
	var i := Catalog.ANCHORS.find(number)
	if i < 0:
		return ""
	if Catalog.ANCHORS.count(number) > 1:
		return "已解锁挑战关卡 · %s、%s\n点击金星，开启挑战" % [pairs[i/2][0].title,pairs[i/2][1].title]
	return "已解锁挑战关卡 · %s\n点击金星，开启挑战" % pairs[i/2][i%2].title

func focus_unlock(game, number: int) -> void:
	var labels := {}
	for i in Catalog.ANCHORS.size():
		if Catalog.ANCHORS[i]==number:
			labels[i] = pairs[i/2][i%2].title
	game.pixel_nodes.level_map.announce_branches(number)
	game.pixel_nodes.level_map.focus_unlock(labels)

func locate(game, number: int) -> void:
	var map = game.pixel_nodes.level_map
	map.camera.locate(map.points[number-1])
	map._place()

func enter(id: String, game) -> void:
	var next := {}
	for pair in pairs:
		for level in pair:
			if level.id==id:
				next = level
	if next.is_empty() or not Catalog.unlocked(next.branch*2+next.slot,game.completed_ids):
		return
	if game.session!=null and not game._persist():
		game.overlay_note.text = "保存失败，请重试。"
		return
	if main.is_empty():
		main = {"levels":game.levels, "index":game.level_index,"session":game.session,
			"selection":game.selection, "table":game.hint_table, "reset":game.layout_reset}
	previous = {}
	current = next
	game.pixel_nodes.level_map.branch_cues.erase(next.branch*2+next.slot)
	var loaded := store.resume(current)
	var active: Array[Dictionary] = [current]
	game.levels = active
	game.level_index = 0
	game.hint_table = Table.new(active)
	game.session = loaded.session
	game.selection = loaded.paper
	game.layout_reset = false
	game.map_unlock = false
	game.playback.cancel(game.board,game.session.state)
	game._clear_hint()
	game._resume_game(true)

func leave(game) -> void:
	var index: int = current.branch*2+current.slot
	game.levels = main.levels
	game.level_index = main.index
	game.session = main.session
	game.selection = main.selection
	game.hint_table = main.table
	game.layout_reset = main.reset
	game._clear_hint()
	main = {}
	current = {}
	game._show_levels()
	locate(game, Catalog.ANCHORS[index])

static func award(record: Dictionary, steps: int) -> String:
	if not record.get("won",false):
		return "首次挑战成功！"
	var best := int(record.get("best",0))
	return "刷新纪录！" if best > 0 and steps < best else ""


func result(game, play: bool) -> void:
	var other: Dictionary = pairs[current.branch][1-current.slot]
	var note := "本次 %d 步 · 最佳 %d 步"%[game.session.actions.size(),store.record(current).get("best",0)]
	if game.save_failed:
		note = "保存失败，请返回地图重试"
	var actions := []
	var other_index: int = other.branch*2+other.slot
	var home := ["返回地图",game._leave_result]
	var retry := ["重新挑战",game._restart]
	if Catalog.unlocked(other_index,game.completed_ids):
		actions.append(["挑战"+other.number+" · "+other.title,enter.bind(other.id,game)])
		actions.append_array([retry,home])
	else:
		if not game.save_failed:
			note += "\n通关主线第 %d 关，解锁下一项挑战" % Catalog.ANCHORS[other_index]
		actions.append_array([home,retry])
	var title := award(previous,game.session.actions.size()) if play and not game.save_failed else ""
	game._show_dialog("result","挑战成功！" if title.is_empty() else title,note,actions)
	if not title.is_empty():
		game.pixel_nodes.dialog_hero.texture = preload("res://level_map/branch_art.gd").award_texture(current.branch*2+current.slot)
	if play:
		game.game_audio.play_result(false,false,current.chapter_id,false)
