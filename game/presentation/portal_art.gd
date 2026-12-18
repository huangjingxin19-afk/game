extends RefCounted
## One portal style per board, shared by stationary, folded and rotating paper.
const Rules = preload("res://board/fold_rules.gd")
const CLASSIC_ENTRY = preload("res://assets/board_pixel/portal_fixed.png")
const CLASSIC_MOVING = preload("res://assets/board_pixel/portal_moving.png")
const CLASSIC_EXIT = preload("res://assets/board_pixel/portal_exit.png")
const SKY_ENTRY = preload("res://assets/board_pixel/portal_sky_fixed.png")
const SKY_MOVING = preload("res://assets/board_pixel/portal_sky_moving.png")
const SKY_EXIT = preload("res://assets/board_pixel/portal_sky_exit.png")
# Cache the native 24px face so a moving inlet keeps its silhouette on folded
# and rotating paper as well as in the atlas.
const RIFT := [
	"....llllll....",
	"..llvvvvvvll..",
	".lvvppppppvvl.",
	"lvppppppppppvl",
	"vppppppppppppv",
	".vppppppppppv.",
	"..vvppppppvv..",
	"....vvvvvv...."]
const STAR := [
	"......b......",
	".....bgb.....",
	".....bwb.....",
	"....bgwgb....",
	"...bgwwwgb...",
	".bbgwwwwwgbb.",
	"bgwwwlllwwwgb",
	".bbgwwwwwgbb.",
	"...bgwwwgb...",
	"....bgwgb....",
	".....bwb.....",
	".....bgb.....",
	"......b......"]
const INKS := {"p":"432e68","v":"735090","l":"d6bbff","b":"985824","g":"ffbf43","w":"fff8bf"}
static var faces := {}
const STEPS := 36
const STEP_TIME := 1.0 / 12.0
const SKY_DURATION := 0.46
const FLIGHT := 0.33
const RELEASE := 0.65
const VIOLET := Color("#765399")

var sky := false
var carried_faces := {}
var fixed: Texture2D = CLASSIC_ENTRY
var moving: Texture2D = CLASSIC_MOVING
var exit_texture: Texture2D = CLASSIC_EXIT
var entry_ratio := 0.60
var exit_ratio := 0.64
var elapsed := 0.0
var step := 0


func configure(theme_id: String) -> void:
	sky = theme_id == "sky"
	fixed = SKY_ENTRY if sky else CLASSIC_ENTRY
	moving = SKY_MOVING if sky else CLASSIC_MOVING
	exit_texture = SKY_EXIT if sky else CLASSIC_EXIT
	entry_ratio = 0.64 if sky else 0.60
	exit_ratio = 0.65 if sky else 0.64
	elapsed = 0.0
	step = 0


func advance(delta: float) -> bool:
	elapsed += delta
	var steps := int(elapsed / STEP_TIME)
	if steps == 0:
		return false
	elapsed = fmod(elapsed, STEP_TIME)
	step = (step + steps) % STEPS
	return true


static func face(base: Texture2D) -> Texture2D:
	if base != SKY_ENTRY and base != SKY_MOVING and base != SKY_EXIT:
		return base
	if not faces.has(base):
		var image := base.get_image()
		var outlet := base == SKY_EXIT
		var rows := STAR if outlet else RIFT
		var origin := Vector2i(6,2) if outlet else Vector2i(5,8)
		for y in rows.size():
			for x in rows[y].length():
				var key: String = rows[y][x]
				if key != ".":
					image.set_pixelv(origin + Vector2i(x,y),Color(INKS[key]))
		faces[base] = ImageTexture.create_from_image(image)
	return faces[base]


func _entry(board: Control) -> Texture2D:
	return face(fixed if board.state.portal_owner == Rules.FIXED_PORTAL else moving)


func _rect(board: Control, cell: Vector2i, outlet: bool, idle: bool) -> Rect2:
	var span: float = board.tile() * (exit_ratio if outlet else entry_ratio)
	var center: Vector2 = board._center(cell)
	if sky and idle and (outlet or board.state.portal_owner == Rules.FIXED_PORTAL):
		center.y -= roundf(sin(TAU * step / STEPS + (PI if outlet else 0.0)))
	return Rect2(center - Vector2.ONE * span / 2, Vector2.ONE * span)


# Keep the gold fastening on the projected face, even edge-on during a fold.
func carried_face(board: Control, owner: int) -> Texture2D:
	if not sky:
		return face(moving)
	if not carried_faces.has(owner):
		var img := face(moving).get_image()
		for i in 6:
			var x := img.get_width()-6+i
			img.fill_rect(Rect2i(x,i,6-i,1),board.PALE[owner])
			img.set_pixel(x,i,board.PAPER[owner])
		img.fill_rect(Rect2i(img.get_width()-4,1,3,3),Color("a76831"))
		img.fill_rect(Rect2i(img.get_width()-3,1,2,2),Color("ffdb76"))
		carried_faces[owner] = ImageTexture.create_from_image(img)
	return carried_faces[owner]


func draw_entry(board: Control, cell: Vector2i, idle := false, contraction := 0.0) -> void:
	var rect := _rect(board, cell, false, idle)
	if sky and board.state.portal_owner != Rules.FIXED_PORTAL:
		if board.animation.has("entry_from") and board.animation_time >= board.animation_landing:
			contraction = 1.0-smoothstep(board.animation_landing,1.0,board.animation_time)
		rect = rect.grow(-roundf(rect.size.x*0.18*contraction))
	board.draw_texture_rect(_entry(board), rect, false)
	if sky:
		var u := maxf(1, roundf(rect.size.x/16))
		if board.state.portal_owner != Rules.FIXED_PORTAL:
			# A folded tab in the carrier's own paper color anchors the inlet.
			var corner := Vector2(rect.end.x, rect.position.y).round()
			var owner: int = board.state.portal_owner
			for i in 4:
				var start := corner + Vector2(i-4,i)*u
				board.draw_rect(Rect2(start, Vector2(4-i,1)*u), board.PALE[owner])
				board.draw_rect(Rect2(start, Vector2.ONE*u),board.PAPER[owner])
				board.draw_rect(Rect2(start+Vector2.UP*u, Vector2.ONE*u),Color("#fff6d4"))
			board.draw_rect(Rect2(corner-Vector2(3,0)*u,Vector2.ONE*2*u),Color("a76831"))
			board.draw_rect(Rect2(corner-Vector2(2,0)*u,Vector2.ONE*u),Color("ffdb76"))
	if idle:
		_flow(board, rect, false)


func draw_exit(board: Control, cell: Vector2i, idle := false) -> void:
	var rect := _rect(board, cell, true, idle)
	board.draw_texture_rect(face(exit_texture), rect, false)
	if idle:
		_flow(board, rect, true)


func _cloud_rim(board: Control, rect: Rect2, outlet: bool, phase: float) -> void:
	var unit := maxf(1, floorf(rect.size.x / 18))
	for side: int in [-1,1]:
		for i in 2:
			var f := fposmod(phase + i*0.5,1.0)
			var u := f if outlet else 1.0-f
			var x := side * (0.15 + 0.34*u)
			var y := 0.12 - 0.12*sin(PI*u) if outlet else 0.07 + 0.14*sin(TAU*u)
			var p := (rect.get_center()+Vector2(x,y)*rect.size.x).round()
			var alpha := sin(PI*f)
			board.draw_rect(Rect2(p+Vector2(-2,1)*unit,Vector2(4,1)*unit), Color("#9584ba",alpha))
			board.draw_rect(Rect2(p-Vector2(2,0)*unit,Vector2(4,1)*unit), Color("#fff8ea",alpha))
			board.draw_rect(Rect2(p-Vector2.ONE*unit,Vector2(2,1)*unit), Color("#fff8ea",alpha))


func _flow(board: Control, rect: Rect2, outlet: bool) -> void:
	var phase := float(step) / STEPS
	if sky:
		_cloud_rim(board,rect,outlet,phase)
		for i in 2:
			var t := fposmod(phase + i * 0.5, 1.0)
			if t <= 0.1 or t >= 0.85:
				continue
			var u := t if outlet else 1.0 - t
			var x := (-1.0 if i == 0 else 1.0) * (0.10 + u * 0.40)
			var point := rect.get_center() + Vector2(x, -0.15 - u * 0.46) * rect.size.x
			_spark(board, point, 2 if t > 0.28 and t < 0.68 else 1,
				Color("#df9c54") if outlet else Color("#8c81b6"))
		return
	var pixel := rect.size / 24.0
	var glint_size := pixel.ceil().max(Vector2(2, 2))
	if outlet:
		phase += 0.25
	for i in 3:
		var angle := TAU * (phase - 0.02 * i) - PI * 0.5
		var texel := (Vector2(12, 12) + Vector2.from_angle(angle) * 9.3).floor()
		var pos := (rect.position + texel * pixel).round()
		board.draw_rect(Rect2(pos, glint_size), Color(Color("#fcedff"), 0.78 - 0.20 * i))


func draw_path(board: Control, from: Vector2i, to: Vector2i) -> void:
	var a: Vector2 = board._center(from)
	var b: Vector2 = board._center(to)
	if sky:
		board.draw_dashed_line(a, b, Color("#8376a7"), 2.0, 5.0)
		_spark(board, a.lerp(b, 0.5), 3, Color("#d99b53"))
	else:
		board.draw_dashed_line(a, b, VIOLET, 2.5, 6)
	draw_entry(board, from)
	draw_exit(board, to)


func _spark(board: Control, center: Vector2, px: int, tint: Color) -> void:
	var c := center.round()
	board.draw_rect(Rect2(c - Vector2(px, 0), Vector2(px * 2 + 2, 2)), tint)
	board.draw_rect(Rect2(c - Vector2(0, px), Vector2(2, px * 2 + 2)), tint)
	board.draw_rect(Rect2(c, Vector2(2, 2)), Color("#fffcdf"))


func transfer(board: Control, fold: Dictionary, phase: float) -> void:
	var from: Vector2 = board._center(fold.transfer_from)
	var to: Vector2 = board._center(fold.transfer_to)
	var tile: float = board.tile()
	if phase < FLIGHT:
		var amount := phase / FLIGHT
		if sky:
			var u := smoothstep(0, 1, amount)
			_packet(board, from + Vector2.DOWN * sin(u * PI) * tile * 0.06, tile * (1.0 - u), fold)
			if u > 0.3:
				# Only the foreground cloud lip covers the disappearing paper.
				var size := tile * entry_ratio
				var lip := Rect2(from + Vector2(-size / 2, size / 6), Vector2(size, size / 3))
				board.draw_texture_rect_region(_entry(board), lip, Rect2(0, 16, 24, 8))
		else:
			_packet(board, from, tile * (1.0 - amount), fold)
			_pulse(board, from, tile * (0.30 - 0.12 * sin(amount * PI)), amount * 1.55, _entry(board))
	elif phase < RELEASE:
		var amount := inverse_lerp(FLIGHT, RELEASE, phase)
		if sky:
			_star_trail(board, from, to, amount)
		else:
			for i in 6:
				var t := clampf(amount + (i - 4) * 0.065, 0.0, 1.0)
				var point := (from.lerp(to, t) + Vector2(i % 2 * 3, 0)).round()
				board.draw_rect(Rect2(point, Vector2.ONE * (3 + i % 2)), VIOLET)
	else:
		var amount := inverse_lerp(RELEASE, 1.0, phase)
		if sky:
			_emerge(board, fold, to, tile, amount)
		else:
			var scale := sqrt(amount) * (1.0 + 0.13 * sin(amount * PI))
			_packet(board, to, tile * scale, fold)
			board._draw_goal_cell(fold.transfer_to, true, Rect2(), fold.state.stacks.get(fold.transfer_to, []))
			_pulse(board, to, tile * (0.32 + 0.10 * sin(amount * PI)), -amount * 0.65, exit_texture)


func _star_trail(board: Control, from: Vector2, to: Vector2, u: float) -> void:
	for i in range(4, -1, -1):
		var t := u * 1.4 - i * 0.1
		if t < 0 or t > 1:
			continue
		var pos := from.lerp(to, t)
		if i == 0:
			_spark(board, pos, 6, Color("#aa6861"))
			_spark(board, pos, 4, Color("#ffce74"))
		else:
			_spark(board, pos, 5 - i, Color("#9281bc"))


func _emerge(board: Control, fold: Dictionary, to: Vector2, tile: float, u: float) -> void:
	var lift := sin(PI * u)
	var scale := smoothstep(0.0, 0.85, u) + 0.12 * lift
	_packet(board, to + Vector2.UP * lift * tile * 0.10, tile * scale, fold)
	board._draw_goal_cell(fold.transfer_to, true, Rect2(), fold.state.stacks.get(fold.transfer_to, []))
	var burst := roundf(3 * lift)
	var rect := _rect(board, fold.transfer_to, true, false)
	board.draw_texture_rect(face(exit_texture), rect.grow_individual(burst, 0, burst, 0), false)
	if u < 0.9:
		for i in [-1, 1]:
			var drift := Vector2(i * (0.10 + u * 0.23), -0.15 - u * 0.26)
			_spark(board, to + drift * tile, roundi(3 * lift), Color("#db9246"))


static func _packet(board: Control, center: Vector2, size: float, fold: Dictionary) -> void:
	if size < 1.0:
		return
	var extent := Vector2.ONE * size
	board.draw_texture_rect(board._paper_texture(fold.paper, fold.transfer_to),
		Rect2(center - extent / 2.0, extent), false)


static func _pulse(board: Control, center: Vector2, radius: float, rotation: float, texture: Texture2D) -> void:
	board.draw_set_transform(center, rotation)
	board.draw_texture_rect(texture, Rect2(-Vector2.ONE * radius, Vector2.ONE * radius * 2.0),
		false, Color(1.0, 1.0, 1.0, 0.75))
	board.draw_set_transform(Vector2.ZERO)
