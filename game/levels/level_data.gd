extends Resource

const Rules = preload("res://board/fold_rules.gd")

const Device = preload("res://levels/devices/device.gd")
const Devices = preload("res://levels/devices/device_set.gd")
const Art = preload("res://themes/theme_data.gd")
@export var theme_override: Art
@export var id: String
@export_range(1, 1000000) var layout_revision := 1
@export var title: String
@export var difficulty: String
@export_multiline var hint: String
@export var minimum: int
@export var board_size := Vector2i(7, 6)
@export var holes: Array[Vector2i] = []
@export var cyan: Array[Vector2i] = []
@export var orange: Array[Vector2i] = []
@export var cyan_goal: Array[Vector2i] = []
@export var orange_goal: Array[Vector2i] = []
@export var devices: Array[Device] = []
@export var tutorial_ids: Array[String] = []
@export var bake_hints := true
@export_group("旧版机关配置（与 devices 二选一）")
@export var wall_segments: Array[Vector4i] = []
## The pivot is the centre cell of the 3x3 area. A separate plate selects the sky variant.
@export var turn_pivot := Rules.NONE
@export var turn_button := Rules.NONE
@export var turn_clockwise := true
@export var cutter := Rules.NONE
@export var entry := Rules.NONE
@export var exit := Rules.NONE
@export var portal_owner := Rules.CYAN
@export var scissors_start := Rules.NONE
@export var scissors_direction := Vector2i.RIGHT
@export var trigger_range := -1
var device_error := ""


func to_level() -> Dictionary:
	device_error = ""
	if board_size.x < 1 or board_size.y < 1:
		return {}
	var state := Rules.new_state(board_size, cyan, orange)
	if not holes.is_empty():
		state.holes = {}
		for cell in holes:
			if not Rules.Shape.inside(state, cell):
				return {}
			state.holes[cell] = true
	if state.get("holes", {}).size() >= board_size.x * board_size.y:
		return {}
	for group in [cyan, orange, cyan_goal, orange_goal]:
		for cell in group:
			if not Rules.Shape.is_valid_cell(state, cell):
				return {}
	var compiled := Devices.compile(self, state)
	if compiled.has("error"):
		device_error = compiled.error
		return {}
	state = compiled.state
	return {"id": id, "device_ids": compiled.ids, "layout_revision": layout_revision, "title": title, "difficulty": difficulty,
		"tutorial_ids": tutorial_ids.duplicate(), "hint": hint, "minimum": minimum, "state": state, "goals": [cyan_goal.duplicate(), orange_goal.duplicate()],
		"bake_hints": bake_hints and not state.has("scissors")}
