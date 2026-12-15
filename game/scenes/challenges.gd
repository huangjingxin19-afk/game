extends RefCounted
const Catalog = preload("res://levels/challenges/challenge_catalog.gd")
const Store = preload("res://board/challenge_store.gd")
const Table = preload("res://board/hint_table.gd")
const Rules = preload("res://board/fold_rules.gd")

var store := Store.new()
var main := {}
var current := {}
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
		game.pixel_nodes.level_map.notify("通过第 %d 关解锁挑战" % Catalog.ANCHORS[index])
		game.game_audio.play_cue(&"ui_locked")
		return
	enter(pairs[index/2][index%2].id, game)

func unlock_note(number: int) -> String:
	var i := Catalog.ANCHORS.find(number)
	if i < 0:
		return ""
	if Catalog.ANCHORS.count(number) > 1:
		return "已解锁支线挑战 · %s、%s\n点击地图上的金星图标进入" % [pairs[i/2][0].title,pairs[i/2][1].title]
	return "已解锁支线挑战 · %s\n点击地图上的金星图标进入" % pairs[i/2][i%2].title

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

func result(game, play: bool) -> void:
	var other: Dictionary = pairs[current.branch][1-current.slot]
	var note := "本次 %d 步 · 最佳 %d 步"%[game.session.actions.size(),store.record(current).get("best",0)]
	if game.save_failed:
		note = "保存失败，请返回地图重试"
	var actions := []
	if Catalog.unlocked(other.branch*2+other.slot, game.completed_ids):
		actions.append(["挑战"+other.number+" · "+other.title,enter.bind(other.id,game)])
	actions.append(["重新挑战",game._restart])
	actions.append(["返回地图",game._leave_result])
	game._show_dialog("result","挑战完成",note,actions)
	if play:
		game.game_audio.play_result(false,false,current.chapter_id,false)

static func clue(session, hint: Dictionary, stage: int) -> String:
	var name: String = Rules.LABELS[hint.paper]
	var fold: Dictionary = session.preview(hint.paper,hint.cell,hint.direction)
	var idea := "对照目标，先收拢多余的纸边。"
	var purpose := "调整形状，给下一折留出空间。"
	if fold.has("turn") and fold.has("wave"):
		idea = "旋转的落点也能触发风浪。"
		purpose = "让旋转后的纸盖住箭头。"
	elif fold.has("turn"):
		if session.state.turntable.button==Rules.NONE:
			idea = "新纸入水，水里的纸会一起转。"
			purpose = "让纸角进入水域，借漩涡改变朝向。"
		else:
			var held: bool = session.state.stacks.has(session.state.turntable.button)
			idea = "松开云朵也能转动纸轮。" if held else "纸轮能同时调整多张纸的位置。"
			purpose = "移开压住云朵的纸。" if held else "压住云朵，让纸轮转动。"
	elif fold.has("wave"):
		idea = "风浪可以推动整条路径上的纸。"
		purpose = "盖住箭头，让纸一起移动。"
	elif fold.transfer_from!=Rules.NONE:
		idea = "星门只传送折到入口的纸格。"
		purpose = "将纸格折到星门入口。"
	elif fold.get("cut_count",0)>0:
		idea = "剪断最后一条连接，两边就能分头行动。"
		purpose = "让纸张跨过剪切线。"
	elif not fold.cuts.is_empty():
		idea = "有些纸角需要借机关去掉。"
		purpose = "把多余的纸角送去裁剪。"
	elif fold.steps.back().kind=="vine":
		idea = "压板可以替其他纸打开通路。"
		purpose = "盖住叶纹压板。"
	elif session.state.stacks[hint.cell].back()!=hint.paper:
		idea = "重叠处的下层纸也能操作。"
		purpose = "轻点重叠格切换纸层。"
	elif session.state.has("turntable") and session.state.turntable.button!=Rules.NONE and not hint.paper in session.state.get("helpers",{}) and session.state.turntable.phase==0:
		idea = "旋转前，检查纸轮边缘和目标方向。"
		purpose = "调整轮上的纸形，留意边缘。"
	return idea if stage==1 else name+"："+purpose
