extends SceneTree
## Focused checks for config migration, combined effects and save checkpoints.
const Level = preload("res://levels/level_data.gd")
const Session = preload("res://board/session.gd")
const Store = preload("res://board/progress_store.gd")
const Rules = preload("res://board/fold_rules.gd")
const Blade = preload("res://levels/devices/scissors.gd")
const Gate = preload("res://levels/devices/portal.gd")
const Mat = preload("res://levels/devices/cutter.gd")
const Wall = preload("res://levels/devices/wall.gd")
const Rotor = preload("res://levels/devices/turntable.gd")
const Chapter = preload("res://levels/chapter_data.gd")
const Catalog = preload("res://levels/catalog.gd")
var failures := 0
var checks := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		push_error(message)
		failures += 1


func _initialize() -> void:
	configs()
	combo()
	sampling()
	legacy()
	print("Mechanism checks: %d, failures: %d" % [checks, failures])
	quit(int(failures != 0 or checks < 15))


func configs() -> void:
	var legacy_level := Level.new()
	legacy_level.cutter = Vector2i(0,1)
	legacy_level.entry = Vector2i(1,1)
	legacy_level.exit = Vector2i(6,5)
	legacy_level.portal_owner = Rules.FIXED_PORTAL
	legacy_level.wall_segments = [Vector4i(1,3,1,5),Vector4i(1,5,2,5)]
	legacy_level.turn_pivot = Vector2i(4,3)
	legacy_level.scissors_start = Vector2i(0,2)
	var level := Level.new()
	var mat := Mat.new()
	mat.id = &"pad"
	mat.cell = legacy_level.cutter
	var portal := Gate.new()
	portal.id = &"gate"
	portal.entry = legacy_level.entry
	portal.exit = legacy_level.exit
	var blade := Blade.new()
	blade.id = &"snip"
	blade.start = legacy_level.scissors_start
	var wheel := Rotor.new()
	wheel.id = &"wheel"
	wheel.pivot = legacy_level.turn_pivot
	level.devices.assign([wheel, mat, portal, blade])
	for edge in legacy_level.wall_segments:
		var wall := Wall.new()
		wall.id = StringName("wall%d" % level.devices.size())
		wall.start = Vector2i(edge.x,edge.y)
		wall.end = Vector2i(edge.z,edge.w)
		level.devices.append(wall)
	var configured := level.to_level()
	expect(not configured.is_empty() and configured.state == legacy_level.to_level().state, "old and new layouts agree")
	var path := "user://device-fixture-%d.tres" % Time.get_ticks_usec()
	expect(ResourceSaver.save(level,path) == OK, "serialize device resources")
	var loaded = ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE)
	expect(loaded != null and loaded.to_level() == configured, "deserialize device IDs and layout")
	DirAccess.remove_absolute(path)
	level.devices.reverse()
	expect(level.to_level() == configured, "array order does not control resolution")
	level.cutter = mat.cell
	expect(level.to_level().is_empty() and level.device_error.contains("cutter"), "reject mixed inputs")
	level.cutter = Rules.NONE
	mat.id = portal.id
	expect(level.to_level().is_empty() and not level.device_error.is_empty(), "duplicate ID")
	mat.id = &""
	expect(level.to_level().is_empty(), "missing ID")
	mat.id = &"pad"
	var second := Blade.new()
	second.id = &"second"
	level.devices.append(second)
	expect(level.to_level().is_empty() and level.device_error.contains("scissors"), "duplicate singleton")
	level.devices.assign([wheel])
	level.id = "rotor_fixture"
	var chapter := Chapter.new()
	chapter.id = "test_chapter"
	chapter.art = preload("res://themes/forest.tres")
	chapter.levels.assign([level])
	for button in [Rules.NONE, Vector2i.ZERO]:
		wheel.button = button
		var entries := Catalog.from_chapters([chapter])
		expect(entries.size() == 1 and entries[0].state.turntable.button == button
			and entries[0].art.id == "forest", "trigger independent of theme")
	legacy_level.portal_owner = 42
	expect(legacy_level.to_level().is_empty() and not legacy_level.device_error.is_empty(), "invalid legacy owner")


func combo() -> void:
	var level := Level.new()
	level.cyan = [Vector2i(1,2),Vector2i(1,3),Vector2i(1,4),Vector2i(2,4)]
	level.turn_pivot = Vector2i(3,2)
	level.scissors_start = Vector2i(0,1)
	var s := Session.new(level.to_level())
	var result := s.preview(0,Vector2i(1,4),Vector2i.UP)
	expect(result.valid and result.steps.size()==3, "fold, turn and cut in one preview")
	expect(result.landed == result.steps[0].state and result.landed == result.turn.landed, "fold checkpoint")
	expect(s.history.is_empty() and s.state == s.initial, "preview has no effects")
	expect(s.commit(result) and s.actions[0][5]==1, "single commit cuts the rotated edge")
	expect(not s.commit(result) and s.history.size()==1, "reject duplicate commit")
	var steps := s.take_steps()
	expect(steps[0].state.stacks != steps[1].state.stacks and steps[1].state.links != s.state.links,
		"independent presentation checkpoints")
	expect(s.take_steps().is_empty() and s.undo() and s.state == s.initial, "consume once and undo")


func sampling() -> void:
	var level := Level.new()
	level.scissors_start = Vector2i(0,3)
	for x in 4:
		level.cyan.append(Vector2i(x,2))
		level.cyan.append(Vector2i(x,3))
	level.orange = [Vector2i.ZERO, Vector2i.RIGHT]
	var layout := level.to_level()
	var s := Session.new(layout)
	# The sensor must traverse an old slit before finding a new bond.
	s.state.links[0].erase(Rules.Paper.crossing(Vector2i(0,3), Vector2i.RIGHT))
	var samples := []
	s.cut_blocker = func(_grid, point, _axis):
		samples.append(point.x)
		return point.x == 3
	var result := s.preview(1, Vector2i.ZERO, Vector2i.RIGHT)
	expect(samples == [0,1,2,3] and result.cut_count == 3, "sample each vertex once")
	expect(result.steps.back().stop == "blocked" and s.commit(result), "blocker terminates the stroke")
	var replay := Session.new(layout)
	replay.cut_blocker = func(_grid, _point, _axis): return true
	expect(replay.replay(1, Vector2i.ZERO, Vector2i.RIGHT, 3) and replay.state == s.state,
		"recording is independent of live blocker")
	replay.restart()
	expect(not replay.replay(1, Vector2i.ZERO, Vector2i.RIGHT, 5) and replay.history.is_empty(),
		"reject impossible prefix without committing")


func legacy() -> void:
	var level := Level.new()
	level.id = "legacy"
	level.scissors_start = Vector2i(0,3)
	level.trigger_range = 0
	for x in 4:
		level.cyan.append(Vector2i(x,2))
		level.cyan.append(Vector2i(x,3))
	level.orange = [Vector2i.ZERO,Vector2i.RIGHT]
	var layout := level.to_level()
	var path := "user://device-save-%d.json" % Time.get_ticks_usec()
	var store := Store.new([layout], path)
	for count in [0,2,4]:
		var file := FileAccess.open(path,FileAccess.WRITE)
		file.store_string(JSON.stringify({"version":5,"current_level_id":level.id,"completed_levels":[],
			"layout_revision":1,"paper":-1,"moves":[[1,0,0,1,0,count]]}))
		file.close()
		var saved := store.load_progress()
		expect(saved.has("session") and saved.session.actions[0][5] == count and saved.session.take_steps().is_empty()
			and saved.session.state.links[0].size() == layout.state.links[0].size()-count, "v5 prefix %d" % count)
		expect(store.save_progress({},0,-1,saved.session)==OK and store.load_progress().session.state==saved.session.state,
			"v6 preserves recorded prefix")
	for suffix in ["", ".bak"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(path+suffix)
