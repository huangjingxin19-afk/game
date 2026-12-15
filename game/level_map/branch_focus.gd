extends Control
## Native map coordinates, in the clipped stage above level markers.
const Art = preload("branch_art.gd")
const UI = preload("res://ui_pixel/components/pixel_ui.gd")
const PAN := 0.45
const TRACE := 0.48
const HOLD := 2.3
var elapsed := 0.0
var entries := {}
var labels_at := {}
var roots := {}
var scroll := Vector2.ZERO
var start := 0.0
var target := 0.0
var motion := true

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()

func begin(map, labels: Dictionary) -> void:
	entries = labels
	labels_at.clear()
	roots.clear()
	if entries.is_empty():
		return
	var center := Vector2.ZERO
	for i in entries:
		roots[i] = map.points[Art.ANCHORS[i]-1]
		center += roots[i]+Art.OFFSET[i]
	center /= entries.size()
	start = map.camera.offset
	target = clampf(center.y-map.camera.center,map.camera.top,map.camera.bottom)
	motion = map.motion_enabled
	elapsed = 0.0 if motion else PAN+TRACE
	show()
	advance(map,0.0)

func advance(map, delta: float) -> void:
	elapsed += delta
	if elapsed >= PAN+TRACE+HOLD:
		hide()
		return
	if elapsed-delta<=PAN or delta==0:
		map.camera.move_to(lerpf(start,target,smoothstep(0.0,PAN,elapsed)))
		map._place()
	size = map.stage.size
	scroll = Vector2(0,-roundf(map.camera.offset)-map.header_end)
	queue_redraw()

func _draw() -> void:
	var fade := 1.0-smoothstep(PAN+TRACE+HOLD-0.25,PAN+TRACE+HOLD,elapsed) if motion else 1.0
	var amount := smoothstep(0.0,TRACE,elapsed-PAN)
	for i in entries:
		var root: Vector2 = roots[i]+scroll
		var center: Vector2 = root+Art.OFFSET[i]
		for j in range(3,10):
			if j-2>amount*7: break
			var pt := root.lerp(center,j/12.0).round()
			draw_rect(Rect2(pt-Vector2(2,1),Vector2(5,3)),Color("996335",fade))
			draw_rect(Rect2(pt-Vector2(2,2),Vector2(5,3)),Color("ffdd78",fade))
			draw_rect(Rect2(pt-Vector2(1,2),Vector2(3,1)),Color("fff9d5",fade))
		if amount<0.7: continue
		var a := fade*smoothstep(0.7,1.0,amount)
		var pulse := roundf(2.0*sin((elapsed-PAN-TRACE)*5.0)) if motion else 0.0
		for x in [-1,1]:
			for y in [-1,1]:
				var corner := center+Vector2(x*(22+pulse),y*(18+pulse))
				for shadow in [true,false]:
					var ink := Color("88582e",a) if shadow else Color("ffed98",a)
					var p := corner+Vector2.DOWN*int(shadow)
					draw_rect(Rect2(p,Vector2(-6*x,-2*y)).abs(),ink)
					draw_rect(Rect2(p,Vector2(-2*x,-6*y)).abs(),ink)
		var label: String = entries[i]
		var w := label.length()*10+12
		var left := clampf(center.x-w/2.0,3,212-w)
		# Keep both forest labels above the entrances, clear of the level 09 hit area.
		var pos := Vector2(left,center.y-42 if i<2 else center.y+21).round()
		labels_at[i] = Rect2(pos,Vector2(w,18))
		for j in 3:
			var ink := Color(["654935","bf9051","ffefbb"][j],a)
			draw_rect(Rect2(pos+Vector2(2,j),Vector2(w-4,18-2*j)),ink)
			draw_rect(Rect2(pos+Vector2(j,2),Vector2(w-2*j,14)),ink)
		draw_string(UI.DISPLAY_FONT,pos+Vector2(0,13),label,HORIZONTAL_ALIGNMENT_CENTER,w,10,Color("543e30",a))
