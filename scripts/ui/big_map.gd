class_name BigMap
extends Control
## Full-screen governorate map (v0.2): every town with its name, the road
## network, the active line's destination, and the bus position. North-up.

signal closed

var stations: Dictionary = {}      # town name -> Vector3
var roads: Array = []              # [[from, to], ...]
var bus_pos := Vector3.ZERO
var bus_fwd := Vector3(0, 0, -1)
var line_to := ""
var _font: Font

func setup(st: Dictionary, rd: Array) -> void:
	stations = st
	roads = rd
	_font = load("res://fonts/Cairo.ttf")
	mouse_filter = Control.MOUSE_FILTER_STOP
	var b := Button.new()
	b.text = "إغلاق"
	b.add_theme_font_size_override("font_size", 26)
	b.custom_minimum_size = Vector2(200, 60)
	b.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	b.offset_left = -100
	b.offset_right = 100
	b.offset_top = -80
	b.offset_bottom = -16
	b.pressed.connect(func(): closed.emit())
	add_child(b)

func _process(_dt: float) -> void:
	queue_redraw()

func _fit() -> Dictionary:
	var minx := 1e9
	var minz := 1e9
	var maxx := -1e9
	var maxz := -1e9
	for k in stations:
		var p: Vector3 = stations[k]
		minx = minf(minx, p.x)
		maxx = maxf(maxx, p.x)
		minz = minf(minz, p.z)
		maxz = maxf(maxz, p.z)
	var pad := 200.0
	minx -= pad
	minz -= pad
	maxx += pad
	maxz += pad
	var s: float = minf((size.x - 90.0) / (maxx - minx), (size.y - 240.0) / (maxz - minz))
	var c := Vector2((minx + maxx) * 0.5, (minz + maxz) * 0.5)
	return {"s": s, "c": c}

func _w2s(p: Vector3, f: Dictionary) -> Vector2:
	var c: Vector2 = f["c"]
	return size * 0.5 + Vector2(p.x - c.x, p.z - c.y) * float(f["s"])

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.14, 0.2, 0.14, 0.97))
	if _font == null:
		return
	var f := _fit()
	# roads between towns
	for r in roads:
		if not (stations.has(r[0]) and stations.has(r[1])):
			continue
		var a := _w2s(stations[r[0]], f)
		var b := _w2s(stations[r[1]], f)
		draw_line(a, b, Color(0.8, 0.78, 0.74), 8.0, true)
		draw_line(a, b, Color(0.33, 0.33, 0.35), 5.0, true)
	# towns: dot + name, with greedy label placement so names don't collide
	var placed: Array = []
	for k in stations:
		var p: Vector2 = _w2s(stations[k], f)
		var fs: int = 30 if k == "دمنهور" else 22
		var w: float = _font.get_string_size(k, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var cands := [
			Vector2(-w * 0.5, -20), Vector2(-w * 0.5, 40),
			Vector2(-w * 0.5, -48), Vector2(-w * 0.5, 68),
			Vector2(-w * 0.5, -76), Vector2(-w * 0.5, 96),
			Vector2(18, 8), Vector2(-w - 18, 8),
			Vector2(30, -18), Vector2(-w - 30, -18),
		]
		var chosen: Vector2 = cands[0]
		for cd in cands:
			var r := Rect2(p + cd - Vector2(0, 24), Vector2(w, 28))
			var hit := false
			for q in placed:
				if (q as Rect2).intersects(r):
					hit = true
					break
			if not hit:
				chosen = cd
				break
		placed.append(Rect2(p + chosen - Vector2(0, 24), Vector2(w, 28)))
	for k in stations:
		var p: Vector2 = _w2s(stations[k], f)
		draw_circle(p, 10.0, Color(0.85, 0.15, 0.1))
		draw_circle(p, 5.5, Color(1, 1, 1))
	var i := 0
	for k in stations:
		var p: Vector2 = _w2s(stations[k], f)
		var fs: int = 30 if k == "دمنهور" else 22
		var off: Vector2 = (placed[i] as Rect2).position + Vector2(0, 24) - p
		draw_string(_font, p + off + Vector2(1.5, 1.5), k, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0))
		draw_string(_font, p + off, k, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1))
		i += 1
	# active line destination
	if line_to != "" and stations.has(line_to):
		var d: Vector2 = _w2s(stations[line_to], f)
		var pulse: float = 17.0 + sin(Time.get_ticks_msec() * 0.005) * 3.0
		draw_arc(d, pulse, 0, TAU, 24, Color(0.35, 0.65, 1.0), 4.0, true)
	# bus
	var bp: Vector2 = _w2s(bus_pos, f)
	var ang: float = atan2(bus_fwd.x, -bus_fwd.z)
	draw_set_transform(bp, ang, Vector2.ONE)
	draw_colored_polygon(PackedVector2Array([Vector2(0, -17), Vector2(11, 13), Vector2(0, 6), Vector2(-11, 13)]), Color(1.0, 0.8, 0.1))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# title + compass
	var title := "خريطة محافظة البحيرة"
	var tw: float = _font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x
	draw_string(_font, Vector2(size.x * 0.5 - tw * 0.5, 46), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color(1, 1, 1))
	draw_string(_font, Vector2(size.x - 64, 62), "ش", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(1, 1, 1))
	draw_line(Vector2(size.x - 52, 72), Vector2(size.x - 52, 100), Color(1, 1, 1), 3.0)
	draw_colored_polygon(PackedVector2Array([Vector2(size.x - 52, 66), Vector2(size.x - 57, 76), Vector2(size.x - 47, 76)]), Color(1, 1, 1))
