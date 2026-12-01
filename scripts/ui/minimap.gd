class_name Minimap
extends Control
## Vector minimap (top-left). It draws the road network around the bus,
## heading-up, plus points of interest. Cheap on phones: no extra 3D render.

var map_data: Dictionary = {}
var bus_pos: Vector3 = Vector3.ZERO
var bus_yaw: float = 0.0
var range_m: float = 280.0          # metres across the shorter side
var marker: Variant = null          # optional player marker (Vector3)

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func set_state(p: Vector3, yaw: float) -> void:
	bus_pos = p
	bus_yaw = yaw
	queue_redraw()

func _to_screen(w: Vector3, ppm: float) -> Vector2:
	var rel: Vector3 = w - bus_pos
	var right := Vector3(cos(bus_yaw), 0.0, -sin(bus_yaw))
	var fwd := Vector3(-sin(bus_yaw), 0.0, -cos(bus_yaw))
	return size * 0.5 + Vector2(rel.dot(right), -rel.dot(fwd)) * ppm

func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	draw_rect(rect, Color(0.36, 0.42, 0.28, 0.92))
	if map_data.is_empty():
		return
	var ppm: float = minf(size.x, size.y) / range_m
	var wpx: float = maxf(float(map_data.get("road_width", 12.0)) * ppm, 3.0)
	for line in map_data.get("roads", []):
		var pts := PackedVector2Array()
		for p in line:
			pts.append(_to_screen(p, ppm))
		draw_polyline(pts, Color(0.1, 0.1, 0.12), wpx + 3.0, true)
		draw_polyline(pts, Color(0.78, 0.78, 0.8), wpx, true)
	for poi in map_data.get("pois", []):
		var sp: Vector2 = _to_screen(poi["pos"], ppm)
		draw_circle(sp, 8.0, Color(0.85, 0.1, 0.1))
		draw_circle(sp, 5.0, Color(1, 1, 1))
	if marker != null:
		var mp: Vector2 = _to_screen(marker, ppm)
		draw_circle(mp, 7.0, Color(0.2, 0.5, 1.0))
	# bus arrow (always points up: heading-up map)
	var c: Vector2 = size * 0.5
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -12), c + Vector2(9, 10), c + Vector2(0, 5), c + Vector2(-9, 10)]), Color(1.0, 0.8, 0.1))
	draw_rect(rect, Color(1, 1, 1, 0.55), false, 2.0)
