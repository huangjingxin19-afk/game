extends RefCounted
## One slot per rule. A skin is discovered on entering its first level;
## extra demonstrations do not count as new collectibles.
const Links = preload("res://board/paper_links.gd")
const TABS := ["折纸基础","场地机关","移动机关"]
const THEMES := ["森林","浅海","天空"]
const ART := [preload("res://themes/forest.tres"),preload("res://themes/ocean.tres"),preload("res://themes/sky.tres")]
const ITEMS := [
	["折纸","双色目标","纸张重叠","切换纸层","辅助纸","棋盘缺口"],
	["墙壁","裁剪","藤蔓压板","螃蟹剪"],
	["潮汐漩涡","风浪推动","云隙星门","随行星门","风之纸轮"]
]
# Guide ID, artwork and first encounter. A blank level reserves an unreleased skin.
const SKINS := {
	"折纸":[["fold_goal",0,"forest_001"]],
	"双色目标":[["colors",0,"forest_003"]],
	"纸张重叠":[["overlap",0,"forest_003"]],
	"切换纸层":[["layers",0,"forest_007"]],
	"辅助纸":[["helper",0,"forest_008"]],
	"棋盘缺口":[["bridge",0,"forest_005"]],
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
const EXTRAS := {
	"fold_goal":[["选折痕","crease","forest_002"],["折痕两侧","one_side","forest_002"]],
	"vortex":[["停留","vortex_stay","ocean_001"],["落点","vortex_stop","ocean_002"]],
	"gust":[["一档","wave","sky_004"],["三档","wave3","sky_004"],["来向","incoming","sky_004"],["遇墙","stop","sky_005"]],
	"crab":[["分别折叠","split","ocean_003"],["碰墙","cutwall","ocean_004"]],
	"reef_wall":[["挡剪","cutwall","ocean_004"],["挡浪","reef","ocean_007"]],
	"wave":[["二档","wave2","ocean_006"],["三档","wave3","ocean_006"],["开路","reef","ocean_007"],["遇墙","stop","ocean_007"]],
	"star":[["隔空折叠","distant","sky_002"]],
	"wheel":[["范围","wheel_range","sky_008"],["转动星门","ride","sky_009"]],
	"carrier":[["转动星门","ride","sky_009"]]
}
var visited := {}
var seen := {}
var path := ""
var relevant := []
var examples := {}
var theme_index := 0


func restore(save_path: String, completed: Dictionary, current_id: String) -> void:
	path = save_path+".atlas.cfg"
	visited = {}
	seen = {}
	var data := ConfigFile.new()
	if data.load(path)==OK:
		seen = data.get_value("atlas","seen",{})
		visited = data.get_value("atlas","visited",{})
	visited.merge(completed)
	if current_id != "":
		visited[current_id] = true


func _save() -> void:
	var data := ConfigFile.new()
	data.set_value("atlas","seen",seen)
	data.set_value("atlas","visited",visited)
	if data.save(path)!=OK:
		push_warning("图鉴阅读记录未保存")


func visit(id: String) -> void:
	if not visited.has(id):
		visited[id] = true
		_save()


func unlocked(skin: Array) -> bool:
	return skin[2]!="" and visited.has(skin[2])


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
	for name in SKINS:
		if item!="" and name!=item:
			continue
		for skin in SKINS[name]:
			if unlocked(skin) and skin_fresh(skin[0]):
				return true
	return false


func skin_fresh(id: String) -> bool:
	if not seen.has(id):
		return true
	for extra in EXTRAS.get(id,[]):
		if visited.has(extra[2]) and not seen.has(extra[1]):
			return true
	return false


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
	for skins in SKINS.values():
		for skin in skins:
			if skin[1]==theme and skin[2]!="" and not unlocked(skin):
				return false
	return true


func focus_level(level: Dictionary, current: Dictionary = {}, reason := "") -> void:
	relevant.clear()
	examples.clear()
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
		_prioritize("折纸","crease")
	elif level.id=="forest_003":
		_prioritize("双色目标")
	for id in level.tutorial_ids:
		for key in SKINS:
			var choice := preferred(key)
			if choice.is_empty(): continue
			if choice[0]==id or EXTRAS.get(choice[0],[]).any(func(e):return e[1]==id):
				_prioritize(key,id)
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
				_prioritize("螃蟹剪","split")
	if s.entry.x>=0 and s.portal_owner==-2 and s.stacks.has(s.exit) and s!=level.state:
		_prioritize("云隙星门","distant")
	if s.has("wave") and s.has("wall_edges") and theme_index==2:
		_prioritize("风浪推动","stop")
	if s.has("turntable") and s.entry.x>=0 and "ride" not in level.tutorial_ids:
		_prioritize("风之纸轮","ride")
		_prioritize("随行星门","ride")
	match reason:
		"one_side": _prioritize("折纸","one_side")
		"wave_blocked": _prioritize("风浪推动","incoming" if theme_index==2 else "reef")
		"wind_wall": _prioritize("风浪推动","stop")
		"wave_occupied": _prioritize("风浪推动")
		"turn_blocked":
			if theme_index==2: _prioritize("风之纸轮","wheel_range")
			else: _prioritize("潮汐漩涡","vortex_stop")
		"wall": _prioritize("墙壁")
		"hole": _prioritize("棋盘缺口")
	if relevant.is_empty():
		relevant.append("折纸")


func _prioritize(key: String, example := "") -> void:
	var choice := preferred(key)
	if choice.is_empty(): return
	relevant.erase(key)
	relevant.push_front(key)
	if example==choice[0]:
		examples.erase(key)
	for extra in EXTRAS.get(choice[0],[]):
		if extra[1]==example and visited.has(extra[2]):
			examples[key] = example
