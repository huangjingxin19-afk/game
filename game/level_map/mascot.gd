extends RefCounted

const HERO = preload("res://ui_pixel/assets/mascots/cyan_idle.png")
var path := Curve2D.new()
var elapsed := 1.0

func follow(points: PackedVector2Array, target: int, animate: bool) -> void:
	path.clear_points()
	if animate and target > 0:
		var a := points[target - 1]
		var b := points[target]
		path.add_point(a)
		if target == 4:
			path.add_point(Vector2(132, 267))
		elif target == 5:
			path.add_point(Vector2(95, 179))
		elif target == 6:
			path.add_point(Vector2(76, 105))
		else:
			path.add_point((a + b) * 0.5 + Vector2(13 if target % 2 == 0 else -13, 0))
	path.add_point(points[target])
	elapsed = 0.0 if path.point_count > 1 else 1.0

func paint(canvas: Control, offset: float) -> void:
	if path.point_count == 0:
		return
	var p := path.get_point_position(path.point_count - 1)
	if elapsed < 1.0:
		p = path.sample_baked(path.get_baked_length() * smoothstep(0, 1, elapsed))
		p.y -= 4 * sin(elapsed * PI)
	p.y -= offset
	canvas.draw_texture_rect(HERO, Rect2(p.round() + Vector2(-40, -27), Vector2(24, 25)), false)
	for j in 4:
		canvas.draw_rect(Rect2(p.x - 7 + j * 2, p.y - 22 + j * 2, 13 - j * 4, 2), Color("8d642d"))
