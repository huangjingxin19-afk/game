extends Control
## Pixel motifs sit on the frame, outside the interactive content.
const MARKS := {
	"forest": ["     XX  ", "    X+X  ", "XX  X*X  ", "X+XX*X   ", " X**X XXX", "   X X++X", "   XXXXX ", "   X     "],
	"ocean": [" XX      ", "X+*X     ", "X**X XXX ", " XX X+++X", "   X+****", "   X+***X", "    X**X ", "     XX  "],
	"sky": ["   XXX   ", "  X+++X  ", " XX+++XX ", "X+++++++X", "X*******X", " XXXXXXX ", "         ", "         "],
	"star": ["   X   ", "   X   ", "  X+X  ", "XX+++XX", "  X+X  ", "   X   ", "   X   "]
}
var skin: Resource
var won := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	# The parent occupies the panel's content rectangle, inset by 17 px.
	offset_left = -17
	offset_right = 17
	offset_top = -17
	offset_bottom = 17


func _stamp(mark: String, at: Vector2, scale_px: int, flip: bool) -> void:
	var rows: Array = MARKS[mark]
	for y in rows.size():
		for x in rows[y].length():
			var key: String = rows[y][x]
			if key == " ":
				continue
			var tint: Color = skin.accent if key == "X" else (Color.WHITE if key == "+" else skin.button)
			var offset := Vector2(-x - 1 if flip else x, y) * scale_px
			draw_rect(Rect2(at + offset, Vector2.ONE * scale_px), tint)


func _draw() -> void:
	if not skin or skin.motif == "default":
		return
	for right in [false, true]:
		var x := size.x + 5 if right else -5.0
		_stamp(skin.motif, Vector2(x, -7), 3, right)
		if won:
			_stamp("star" if skin.motif == "sky" else skin.motif, Vector2(x, size.y - 13), 2, right)
