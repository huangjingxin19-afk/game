extends Resource
## A step builds one clip on an isolated board. Override prepare and render for
## a blocked gesture or a device-specific sequence. Return {} to reject a clip.
# Times within a sampled gesture. Subsequent clips skip the opening observation.
const PRESS := 1.2
const DRAG := 1.6
const HELD := 2.25
const RELEASE := 2.9
const LANDED := 3.55

const Rules = preload("res://board/fold_rules.gd")
const Renderer = preload("res://presentation/fold_renderer.gd")
const Feedback = preload("res://presentation/board_feedback.gd")

@export var paper := Rules.CYAN
@export var start := Vector2i.ZERO
@export var direction := Vector2i.RIGHT
@export var prompt := ""
@export var result_note := ""
@export var reset_example := false
@export var hold := 1.5


func prepare(before: Dictionary, goals: Array) -> Dictionary:
	var fold := Rules.resolve_fold(before, paper, start, direction)
	if not fold.valid:
		return {}
	fold.paper = paper
	fold.direction = direction
	fold.buried = Renderer.buried_cells(before, fold)
	fold.new_matches = Feedback.new_matches(before, fold, goals)
	fold.clear = Rules.matches(fold.state, goals)
	var during := before.duplicate()
	during.stacks = Renderer.lift_stacks(before.stacks, fold)
	if before.portal_owner == paper and before.entry != fold.state.entry:
		fold.entry_from = before.entry
		during.entry = Rules.NONE
	var landing := LANDED + (0.55 if fold.transfer_from != Rules.NONE else 0.0)
	return {"landing":landing,"before":before, "during":during, "fold":fold, "after":fold.state,
		"length": landing + maxf(0.1, hold)}


func render(board, clip: Dictionary, time: float) -> void:
	board.render_fold(self, clip, time)
