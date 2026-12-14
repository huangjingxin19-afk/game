extends SceneTree
## godot --headless --path game --script res://tools/bake_buoy_scissors.gd
## Optionally append -- --verify ABSOLUTE_PREVIEW_SPRITES_DIR to check approved poses.

const OUTPUT := "res://assets/board_pixel/scissors_ocean.png"
const SIZE := 80
const PIVOT := 40
const POSES := 17
const PROJECTION := 0.84
const INK := Color("5a463b")
# A grip and blade share one set of coordinates relative to the rivet.
const GRIP := [
	Vector2(-37,11), Vector2(-36,15), Vector2(-33,18), Vector2(-29,19),
	Vector2(-24,19), Vector2(-19,17), Vector2(-15,14), Vector2(-9,6),
	Vector2(-10,3), Vector2(-14,4), Vector2(-20,3), Vector2(-26,2),
	Vector2(-31,3), Vector2(-35,6), Vector2(-37,9)
]
const HOLE := [
	Vector2(-33.5,10), Vector2(-31.5,13.5), Vector2(-28,15.3), Vector2(-23,15.2),
	Vector2(-18,12.2), Vector2(-18,9.7), Vector2(-22,6.8), Vector2(-27,5.9), Vector2(-31,7)
]
const ARM := [
	Vector2(-24,11), Vector2(-26,5), Vector2(-13,2), Vector2(-3,-3.5),
	Vector2(4,-5.5), Vector2(15,-5.5), Vector2(25,-3.1), Vector2(29,-0.7),
	Vector2(27,0.9), Vector2(7,2.8), Vector2(-2,3.8), Vector2(-12,7)
]
const SHINE := [Vector2(4,-3), Vector2(12,-4), Vector2(25,-1.3), Vector2(14,-1), Vector2(6,-0.3)]


func _initialize() -> void:
	var atlas := Image.create(SIZE * POSES, SIZE * 2, false, Image.FORMAT_RGBA8)
	for frame in POSES:
		var angle := deg_to_rad(-2.0 - frame * 1.5)
		var joint := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
		for side in [-1, 1]:
			joint.blend_rect(_arm(angle, side), Rect2i(0, 0, SIZE, SIZE), Vector2i.ZERO)
		_rivet(joint)
		# Split after projection. Atlas row 0 goes under the paper, row 1 above it.
		var split := PIVOT + 1
		atlas.blit_rect(joint, Rect2i(0, 0, SIZE, split), Vector2i(frame * SIZE, SIZE))
		atlas.blit_rect(joint, Rect2i(0, split, SIZE, SIZE - split), Vector2i(frame * SIZE, split))
	var result := atlas.save_png(OUTPUT)
	if result != OK:
		push_error(error_string(result))
		quit(1)
		return
	print("Baked ", OUTPUT, " ", atlas.get_size())
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == "--verify":
		quit(0 if _verify(args[1]) else 1)
	else:
		quit()


func _rivet(joint: Image) -> void:
	for y in range(-3, 4):
		for x in range(-3, 4):
			var d := x*x + y*y
			if d > 11:
				continue
			var color := Color("b38048") if y - x > 1 else Color("f6c46a")
			if d >= 7:
				color = INK
			elif (y == -1 and x in [-1, 0]) or (x == -1 and y == 0):
				color = Color("fffde8")
			joint.set_pixel(PIVOT + x, PIVOT + y, color)


func _grip_color(p: Vector2, side: int) -> Color:
	# Bands rotate with the handle, while the highlight faces the same light on both arms.
	var q := Vector2((p.x + 25.5)/11.4, (p.y - 10.6 + 0.13*(p.x + 25.5))/8.6)
	var radius := q.length()
	var angle := absf(q.angle())
	var white := (angle > 0.92 and angle < 1.45) or (angle > 2.17 and angle < 2.62)
	var light := side * q.y
	if light > 0.42 and p.x < -25 and radius > 0.72 and radius < 0.89:
		return Color("fff5ce") if white else Color("ffd4a0")
	var shade := (light < -0.4 and radius > 0.82) or (radius < 0.73 and light > 0.0)
	if white:
		return Color("bfc9bf") if shade else Color("fff2d5")
	return Color("bb6242") if shade else Color("ec895a")


func _blade_color(p: Vector2) -> Color:
	if p.y > 1.0 - 0.067*p.x and p.x > 1:
		return Color("978475")
	if Geometry2D.is_point_in_polygon(p, SHINE):
		return Color("fff3dc")
	return Color("dcd3bc") if p.y < -0.12*p.x + 0.6 else Color("b4a899")


func _arm(angle: float, side: int) -> Image:
	var image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y in SIZE:
		for x in SIZE:
			var p := Vector2(x - PIVOT, (PIVOT - y)*side/PROJECTION).rotated(-angle)
			if Geometry2D.is_point_in_polygon(p, GRIP):
				if not Geometry2D.is_point_in_polygon(p, HOLE):
					image.set_pixel(x, y, _grip_color(p, side))
			elif Geometry2D.is_point_in_polygon(p, ARM):
				image.set_pixel(x, y, _blade_color(p))
	# Outline the union, so there is no dark line between steel and grip.
	var outlined := image.duplicate() as Image
	for y in range(1, SIZE - 1):
		for x in range(1, SIZE - 1):
			if image.get_pixel(x, y).a > 0:
				continue
			for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				if image.get_pixel(x + d.x, y + d.y).a > 0:
					outlined.set_pixel(x, y, INK)
					break
	return outlined


func _verify(folder: String) -> bool:
	var baked := Image.load_from_file(OUTPUT)
	var reference := Image.load_from_file(folder.path_join("buoy-layers.png"))
	if baked == null or reference == null or baked.get_size() != Vector2i(1360, 160):
		push_error("Invalid atlas or reference image")
		return false
	for i in 3:
		var frame := i * 8
		var layers := baked.get_region(Rect2i(frame * SIZE, 0, SIZE, SIZE * 2))
		var expected := reference.get_region(Rect2i(i * SIZE, 0, SIZE, SIZE * 2))
		var name_tag: String = ["closed", "middle", "open"][i]
		var pose := Image.load_from_file(folder.path_join("buoy-" + name_tag + ".png"))
		var joint := layers.get_region(Rect2i(0, 0, SIZE, SIZE))
		joint.blend_rect(layers, Rect2i(0, SIZE, SIZE, SIZE), Vector2i.ZERO)
		if pose == null or layers.get_data() != expected.get_data() or joint.get_data() != pose.get_data():
			push_error("Preview mismatch at frame %d" % frame)
			return false
		print("Frame %d: identical RGBA in both layers and composite" % frame)
	return true
