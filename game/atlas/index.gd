extends RefCounted
## One slot per rule. A skin is discovered on entering its first level;
## extra demonstrations do not count as new collectibles.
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
	"crab":[["分别折叠","split","ocean_003"],["碰墙","cutwall","ocean_004"]],
	"reef_wall":[["挡剪","cutwall","ocean_004"],["挡浪","reef","ocean_007"]],
	"wave":[["二档","wave2","ocean_006"],["三档","wave3","ocean_006"],["受阻","reef","ocean_007"]],
	"star":[["隔空折叠","distant","sky_002"]],
	"wheel":[["转动星门","ride","sky_009"]],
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
			if unlocked(skin) and not seen.has(skin[0]):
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


func focus_level(level: Dictionary) -> void:
	relevant.clear()
	examples.clear()
	if level.is_empty():
		return
	var s: Dictionary = level.state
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
	for stack in s.stacks.values():
		if stack.size()>1:
			relevant.append("切换纸层")
			break
	for key in relevant:
		var choice := preferred(key)
		if not choice.is_empty():
			for extra in EXTRAS.get(choice[0],[]):
				if extra[2]==level.id and extra[2]!=choice[2]:
					examples[key] = extra[1]
	for id in level.tutorial_ids:
		for name in SKINS:
			for skin in SKINS[name]:
				if skin[0]==id:
					relevant.erase(name)
					relevant.push_front(name)
	if relevant.is_empty():
		relevant.append("折纸")
