class_name TouchButton
extends Control
## Large on-screen button. It is driven by the HUD's multi-touch router (so
## steering and the pedals can be held together) and never uses mouse focus.

signal went_down
signal went_up

var id: String = ""
var caption: String = "":
	set(v):
		caption = v
		if _label:
			_label.text = v
var icon: String = ""            # "", "left", "right"
var accent: Color = Color(0.2, 0.7, 1.0)
var is_down: bool = false
var lit: bool = false:
	set(v):
		lit = v
		queue_redraw()
var font_px: int = 22
var enabled: bool = true:
	set(v):
		enabled = v
		modulate.a = 1.0 if v else 0.4
var pointer: int = -99
var _label: Label

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = Label.new()
	_label.text = caption
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_label.add_theme_font_size_override("font_size", font_px)
	_label.add_theme_color_override("font_color", Color.WHITE)
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_label.add_theme_constant_override("outline_size", 4)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_label)

func press(p: int) -> void:
	if not enabled:
		return
	pointer = p
	is_down = true
	queue_redraw()
	went_down.emit()

func release() -> void:
	if not is_down:
		return
	is_down = false
	pointer = -99
	queue_redraw()
	went_up.emit()

func set_font_px(px: int) -> void:
	font_px = px
	if _label:
		_label.add_theme_font_size_override("font_size", px)

func _draw() -> void:
	var sb := StyleBoxFlat.new()
	var base: Color = Color(0.07, 0.08, 0.1, 0.62)
	if is_down:
		base = Color(accent.r * 0.55, accent.g * 0.55, accent.b * 0.55, 0.88)
	elif lit:
		base = Color(accent.r * 0.35, accent.g * 0.35, accent.b * 0.35, 0.78)
	sb.bg_color = base
	var r: int = int(minf(size.x, size.y) * 0.22)
	sb.set_corner_radius_all(r)
	sb.set_border_width_all(3 if (lit or is_down) else 2)
	sb.border_color = accent if (lit or is_down) else Color(1, 1, 1, 0.35)
	draw_style_box(sb, Rect2(Vector2.ZERO, size))
	if icon != "":
		var c: Vector2 = size * 0.5
		var s: float = minf(size.x, size.y) * 0.26
		var pts := PackedVector2Array()
		if icon == "left":
			pts = PackedVector2Array([c + Vector2(-s, 0), c + Vector2(s * 0.8, -s), c + Vector2(s * 0.8, s)])
		elif icon == "right":
			pts = PackedVector2Array([c + Vector2(s, 0), c + Vector2(-s * 0.8, -s), c + Vector2(-s * 0.8, s)])
		draw_colored_polygon(pts, Color(1, 1, 1, 0.95))
