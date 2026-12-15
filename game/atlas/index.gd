extends RefCounted
## Basics are public. Only mechanism skins are discovered by visiting levels.
const Plan = preload("res://tutorial/lesson_plan.gd")
const Links = preload("res://board/paper_links.gd")
const TABS := ["折纸基础","场地机关","移动机关"]
const THEMES := ["森林","浅海","天空"]
const ART := [preload("res://themes/forest.tres"),preload("res://themes/ocean.tres"),preload("res://themes/sky.tres")]
const ITEMS := [
	["折纸","双色目标","纸张重叠","切换纸层","辅助纸","棋盘缺口"],
	["墙壁","裁剪","藤蔓压板","螃蟹剪"],
	["潮汐漩涡","风浪推动","云隙星门","随行星门","风之纸轮"]
]
const MECHANISMS := ITEMS[1] + ITEMS[2]
const PUBLIC := "*"
# Guide ID, artwork and first encounter. A blank level reserves an unreleased skin.
const SKINS := {
	"折纸":[["fold_goal",0,PUBLIC]],
	"双色目标":[["colors",0,PUBLIC]],
	"纸张重叠":[["overlap",0,PUBLIC]],
	"切换纸层":[["layers",0,PUBLIC]],
	"辅助纸":[["helper",0,PUBLIC]],
	"棋盘缺口":[["bridge",0,PUBLIC]],
	"墙壁":[["log",0,"forest_004"],["reef_wall",1,"ocean_004"],["cliff",2,"sky_005"]],
	"裁剪":[["clip",0,"forest_006"],["shell",1,""],["storm",2,"sky_006"]],
	"藤蔓压板":[["vine",0,"forest_008"]],
	"螃蟹剪":[["crab",1,"ocean_003"]],
	"潮汐漩涡":[["vortex",1,"ocean_001"]],
	"风浪推动":[["wave",1,"ocean_006"],["gust",2,"sky_004"]],
	"云隙星门":[["star",2,"sky_001"]],
	"随行星门":[["carrier",2,"sky_003"]],
	"风之纸轮":[["wheel",2,"sky_007"]]
}
# Keep skin IDs stable for old discovery records. Only the book uses these cuts.
const CORE := {"crab":"split"}
const TOPIC := {"split":"螃蟹剪","cutwall":"螃蟹剪","reef":"风浪推动",
	"distant":"云隙星门","wheel_range":"风之纸轮","ride":"随行星门"}
const NOTES := {
	"star":"落进入口的纸格会从出口出现。即使相隔很远，它们仍是同一张纸。",
	"wave":"折到浪格上，沿途碰到的纸片都随浪移动。数字表示最多推几格。",
	"gust":"折到风纹格上，风会吹动沿途的纸片。数字表示最多推几格。",
}
var visited := {}
var seen := {}
var pending_stamps := {}
var path := ""
var relevant := []
var contextual_guides := []
var theme_index := 0


func restore(save_path: String, completed: Dictionary, current_id: String) -> void:
	path = save_path+".atlas.cfg"
	visited = {}
	seen = {}
	pending_stamps = {}
	var data := ConfigFile.new()
	if data.load(path)==OK:
		seen = data.get_value("atlas","seen",{})
		visited = data.get_value("atlas","visited",{})
		pending_stamps = data.get_value("atlas","pending_stamps",{})
	visited.merge(completed)
	if current_id != "":
		visited[current_id] = true


func _save() -> void:
	var data := ConfigFile.new()
	data.set_value("atlas","seen",seen)
	data.set_value("atlas","visited",visited)
	data.set_value("atlas","pending_stamps",pending_stamps)
	if data.save(path)!=OK:
		push_warning("图鉴阅读记录未保存")


func visit(id: String) -> void:
	if not visited.has(id):
		# Only newly completed collections earn a sound. Restoring old progress is silent.
		var before := []
		for theme in THEMES.size():
			before.append(stamp(theme))
		visited[id] = true
		for theme in THEMES.size():
			if not before[theme] and stamp(theme):
				pending_stamps[theme] = true
		_save()


func take_stamps() -> bool:
	if pending_stamps.is_empty():
		return false
	# All three badges appear together on the directory page.
	pending_stamps.clear()
	_save()
	return true


func unlocked(skin: Array) -> bool:
	return skin[2] == PUBLIC or (skin[2] != "" and visited.has(skin[2]))


func preferred(item: String) -> Array:
	var first := []
	for skin in SKINS[item]:
		if unlocked(skin):
			if skin[1]==theme_index:
				return skin
			if first.is_empty():
				first = skin
	return first


func fresh(item: String="") -> bool:
	for name in MECHANISMS:
		if item!="" and name!=item:
			continue
		for skin in SKINS[name]:
			if unlocked(skin) and skin_fresh(skin):
				return true
	return false


func skin_fresh(skin: Array) -> bool:
	if skin[2] == PUBLIC:
		return false
	var id: String = skin[0]
	return not seen.has(id) and not seen.has(CORE.get(id,id)) and not (id=="star" and seen.has("distant"))


func viewed(id: String) -> void:
	if not seen.has(id):
		seen[id] = true
		_save()


func count(items: Array) -> int:
	var total := 0
	for item in items:
		if not preferred(item).is_empty():
			total += 1
	return total


func stamp(theme: int) -> bool:
	for name in MECHANISMS:
		for skin in SKINS[name]:
			if skin[1]==theme and skin[2]!="" and not unlocked(skin):
				return false
	return true


func advanced(id: String) -> String:
	var pair: Array = Plan.ADVANCED.get(id,[])
	return pair[0] if not pair.is_empty() and visited.has(pair[1]) else ""


func focus_level(level: Dictionary, current: Dictionary = {}, reason := "") -> void:
	relevant.clear()
	contextual_guides = [] if level.is_empty() else Plan.review_ids(level)
	if level.is_empty():
		return
	var s: Dictionary = current if not current.is_empty() else level.state
	theme_index = maxi(0,ART.find(level.art))
	for pair in [["scissors","螃蟹剪"],["wave","风浪推动"],["turntable","风之纸轮" if theme_index==2 else "潮汐漩涡"],
			["plates","藤蔓压板"],["wall_edges","墙壁"],["holes","棋盘缺口"]]:
		if s.has(pair[0]) and not s[pair[0]].is_empty():
			relevant.append(pair[1])
	if s.entry.x>=0:
		relevant.push_front("云隙星门" if s.portal_owner==-2 else "随行星门")
	if s.cutter.x>=0:
		relevant.append("裁剪")
	if not s.get("helpers",{}).is_empty():
		relevant.append("辅助纸")
	if level.id=="forest_002":
		_prioritize("折纸")
	elif level.id=="forest_003":
		_prioritize("双色目标")
	for id in level.tutorial_ids:
		if TOPIC.has(id):
			_prioritize(TOPIC[id])
			continue
		for key in SKINS:
			var choice := preferred(key)
			if not choice.is_empty() and choice[0]==id:
				_prioritize(key)
	for stack in s.stacks.values():
		if stack.size()>1 and (s!=level.state or level.tutorial_ids.is_empty() or "layers" in level.tutorial_ids):
			_prioritize("切换纸层")
			break
	if s.has("links") and s.has("scissors") and s!=level.state:
		for color in s.links.size():
			var cells := []
			for cell in s.stacks:
				if color in s.stacks[cell]:
					cells.append(cell)
			if cells.size()>1 and Links.component(s.links[color],cells.front()).size()<cells.size():
				_prioritize("螃蟹剪")
	if s.entry.x>=0 and s.portal_owner==-2 and s.stacks.has(s.exit) and s!=level.state:
		_prioritize("云隙星门")
	if level.id=="ocean_009":
		_prioritize("风浪推动")
	if level.id=="sky_006":
		_prioritize("裁剪")
	if s.has("wave") and s.has("wall_edges") and theme_index==2:
		_prioritize("风浪推动")
	if s.has("turntable") and s.entry.x>=0 and "ride" not in level.tutorial_ids:
		_prioritize("风之纸轮")
		_prioritize("随行星门")
	match reason:
		"one_side": _prioritize("折纸")
		"wave_blocked","wind_wall","wave_occupied": _prioritize("风浪推动")
		"turn_blocked":
			if theme_index==2: _prioritize("风之纸轮")
			else: _prioritize("潮汐漩涡")
		"wall": _prioritize("墙壁")
		"hole": _prioritize("棋盘缺口")
	if relevant.is_empty():
		relevant.append("折纸")


func _prioritize(key: String) -> void:
	if preferred(key).is_empty():
		return
	relevant.erase(key)
	relevant.push_front(key)
