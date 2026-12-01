class_name Hud
extends CanvasLayer
## Phone landscape HUD (spec sections 17 and 18).
## Top-left: minimap, speedometer under it, fuel gauge under that.
## Top-right: money, stage, points, level. Top-centre: engine / gear status
## and messages. Bottom-left: steering arrows + handbrake. Bottom-right:
## brake and gas pedals. Bottom-centre: a 6x2 grid of the other controls.

signal engine_pressed
signal lights_pressed
signal horn_changed(on: bool)
signal door_pressed
signal camera_pressed
signal map_pressed
signal ind_left_pressed
signal ind_right_pressed
signal gear_up_pressed
signal gear_down_pressed
signal trans_pressed
signal menu_pressed
signal refuel_pressed
signal line_pressed
signal exit_bus_pressed
signal interact_pressed
signal missions_pressed
signal workshop_pressed
signal layout_saved
signal camera_drag(rel: Vector2)
signal camera_drag_end

const GRID := [
	["engine", "تشغيل", Color(0.3, 0.9, 0.4)],
	["lights", "كشاف", Color(1.0, 0.9, 0.3)],
	["horn", "كلاكس", Color(1.0, 0.6, 0.2)],
	["door", "الباب", Color(0.6, 0.8, 1.0)],
	["camera", "كاميرا", Color(0.8, 0.7, 1.0)],
	["map", "خريطة", Color(0.4, 0.9, 0.9)],
	["line", "الخط", Color(0.5, 0.85, 0.5)],
	["exit_bus", "نزول", Color(0.95, 0.6, 0.4)],
	["interact", "تفاعل", Color(0.7, 0.7, 0.9)],
	["missions", "مهام", Color(0.9, 0.8, 0.4)],
	["ind_l", "إشارة شمال", Color(1.0, 0.7, 0.1)],
	["ind_r", "إشارة يمين", Color(1.0, 0.7, 0.1)],
	["gear_dn", "غيار -", Color(0.7, 0.9, 1.0)],
	["gear_up", "غيار +", Color(0.7, 0.9, 1.0)],
	["trans", "أوتو", Color(0.7, 0.9, 1.0)],
	["menu", "إعدادات", Color(0.9, 0.9, 0.9)],
]

var buttons: Dictionary = {}          # id -> TouchButton
var edit_mode: bool = false
var modal_open: bool = false
var minimap: Minimap
var map_large: bool = false

var _root: Control
var _speed_label: Label
var _rpm_fill: ColorRect
var _rpm_label: Label
var _gear_label: Label
var _fuel_fill: ColorRect
var _fuel_label: Label
var _money_label: Label
var _stage_label: Label
var _points_label: Label
var _level_label: Label
var _status_label: Label
var signal_label: Label    # traffic-light approach info, written by main
var passengers_label: Label  # riding count, written by main
var hail_label: Label        # nearest roadside hailer, written by main
var line_label: Label        # active route line + remaining distance
var weather_label: Label     # clock + weather (phase 7)
var _toast_label: Label
var _toast_tween: Tween
var _panels: Dictionary = {}
var _touches: Dictionary = {}          # finger index -> {"btn": TouchButton, "grab": Vector2}
var _cam_finger: int = -99
var _edit_banner: Control

func _ready() -> void:
	layer = 10
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build_panels()
	_build_buttons()
	_build_edit_banner()
	get_viewport().size_changed.connect(layout)
	layout()

# ------------------------------------------------------------------ building
func _style(bg: Color, radius: int = 14) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(2)
	sb.border_color = Color(1, 1, 1, 0.28)
	return sb

func _panel(key: String) -> Panel:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", _style(Color(0.03, 0.04, 0.06, 0.62)))
	_root.add_child(p)
	_panels[key] = p
	return p

func _label(parent: Control, text: String, px: int, col: Color = Color.WHITE, align: int = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = align as HorizontalAlignment
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("outline_size", 3)
	parent.add_child(l)
	return l

func _build_panels() -> void:
	# minimap
	minimap = Minimap.new()
	_root.add_child(minimap)
	_panels["minimap"] = minimap
	# speedometer
	var sp := _panel("speed")
	_speed_label = _label(sp, "0", 40, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_label(sp, "كم/س", 15, Color(0.8, 0.85, 0.9))
	sp.get_child(1).name = "unit"
	_gear_label = _label(sp, "غ 1", 22, Color(0.5, 0.9, 1.0))
	var rpm_bg := ColorRect.new()
	rpm_bg.color = Color(1, 1, 1, 0.15)
	rpm_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rpm_bg.name = "rpm_bg"
	sp.add_child(rpm_bg)
	_rpm_fill = ColorRect.new()
	_rpm_fill.color = Color(0.3, 0.8, 1.0)
	_rpm_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rpm_bg.add_child(_rpm_fill)
	_rpm_label = _label(sp, "0 RPM", 12, Color(0.8, 0.85, 0.9))
	# fuel
	var fp := _panel("fuel")
	var fbg := ColorRect.new()
	fbg.color = Color(1, 1, 1, 0.15)
	fbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fbg.name = "fuel_bg"
	fp.add_child(fbg)
	_fuel_fill = ColorRect.new()
	_fuel_fill.color = Color(0.3, 0.9, 0.4)
	_fuel_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fbg.add_child(_fuel_fill)
	_fuel_label = _label(fp, "بنزين 75٪", 16)
	_fuel_label.clip_text = true
	# top right
	var tr := _panel("stats")
	_money_label = _label(tr, "", 22, Color(0.5, 1.0, 0.5), HORIZONTAL_ALIGNMENT_LEFT)
	_stage_label = _label(tr, "", 19, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	_points_label = _label(tr, "", 19, Color(1.0, 0.9, 0.5), HORIZONTAL_ALIGNMENT_LEFT)
	_level_label = _label(tr, "", 19, Color(0.7, 0.9, 1.0), HORIZONTAL_ALIGNMENT_LEFT)
	# top centre status + toast
	var st := _panel("status")
	_status_label = _label(st, "", 18)
	signal_label = _label(_root, "", 20, Color(1.0, 0.85, 0.3), HORIZONTAL_ALIGNMENT_CENTER)
	passengers_label = _label(_root, "", 20, Color(0.6, 0.9, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	hail_label = _label(_root, "", 20, Color(1.0, 0.95, 0.5), HORIZONTAL_ALIGNMENT_CENTER)
	line_label = _label(_root, "", 19, Color(0.7, 1.0, 0.7), HORIZONTAL_ALIGNMENT_CENTER)
	weather_label = _label(_root, "", 18, Color(0.9, 0.9, 0.95, 0.9), HORIZONTAL_ALIGNMENT_CENTER)
	_toast_label = _label(_root, "", 24, Color.WHITE)
	_toast_label.modulate.a = 0.0

func _btn(id: String, text: String, accent: Color, icon: String = "") -> TouchButton:
	var b := TouchButton.new()
	b.id = id
	b.caption = text
	b.accent = accent
	b.icon = icon
	_root.add_child(b)
	buttons[id] = b
	return b

func _build_buttons() -> void:
	var l := _btn("steer_l", "", Color(0.4, 0.8, 1.0), "left")
	var r := _btn("steer_r", "", Color(0.4, 0.8, 1.0), "right")
	var hb := _btn("handbrake", "فرامل يد", Color(1.0, 0.45, 0.2))
	var br := _btn("brake", "فرامل", Color(1.0, 0.25, 0.25))
	var gas := _btn("gas", "بنزين", Color(0.3, 0.95, 0.4))
	br.set_font_px(28)
	gas.set_font_px(28)
	hb.set_font_px(22)
	for g in GRID:
		_btn(g[0], g[1], g[2]).set_font_px(19)
	_btn("refuel", "تزود بالوقود", Color(1.0, 0.85, 0.2)).set_font_px(24)
	buttons["refuel"].visible = false
	_btn("workshop", "الورشة", Color(0.85, 0.6, 1.0)).set_font_px(24)
	buttons["workshop"].visible = false
	# wire the events
	buttons["engine"].went_down.connect(func(): engine_pressed.emit())
	buttons["lights"].went_down.connect(func(): lights_pressed.emit())
	buttons["horn"].went_down.connect(func(): horn_changed.emit(true))
	buttons["horn"].went_up.connect(func(): horn_changed.emit(false))
	buttons["door"].went_down.connect(func(): door_pressed.emit())
	buttons["camera"].went_down.connect(func(): camera_pressed.emit())
	buttons["map"].went_down.connect(func(): map_pressed.emit())
	buttons["ind_l"].went_down.connect(func(): ind_left_pressed.emit())
	buttons["ind_r"].went_down.connect(func(): ind_right_pressed.emit())
	buttons["gear_up"].went_down.connect(func(): gear_up_pressed.emit())
	buttons["gear_dn"].went_down.connect(func(): gear_down_pressed.emit())
	buttons["trans"].went_down.connect(func(): trans_pressed.emit())
	buttons["menu"].went_down.connect(func(): menu_pressed.emit())
	buttons["refuel"].went_down.connect(func(): refuel_pressed.emit())
	buttons["line"].went_down.connect(func(): line_pressed.emit())
	buttons["exit_bus"].went_down.connect(func(): exit_bus_pressed.emit())
	buttons["interact"].went_down.connect(func(): interact_pressed.emit())
	buttons["missions"].went_down.connect(func(): missions_pressed.emit())
	buttons["workshop"].went_down.connect(func(): workshop_pressed.emit())

func _build_edit_banner() -> void:
	_edit_banner = Panel.new()
	_edit_banner.add_theme_stylebox_override("panel", _style(Color(0.1, 0.1, 0.0, 0.9)))
	_edit_banner.visible = false
	_root.add_child(_edit_banner)
	var t := _label(_edit_banner, "وضع تعديل الأزرار: اسحب أي زر لمكانه الجديد", 20, Color(1, 0.95, 0.5))
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	t.offset_bottom = -50
	var save := Button.new()
	save.text = "حفظ وخروج"
	save.add_theme_font_size_override("font_size", 22)
	save.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	save.offset_top = -50
	save.offset_left = 80
	save.offset_right = -80
	save.offset_bottom = -6
	save.pressed.connect(func(): set_edit_mode(false); layout_saved.emit())
	_edit_banner.add_child(save)

# ------------------------------------------------------------------ layout
func _scale() -> float:
	return clampf(float(GameState.settings.get("button_scale", 1.0)), 0.7, 1.25)

func default_rect(id: String) -> Rect2:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var s: float = _scale()
	var m: float = 22.0
	var gap: float = 14.0
	match id:
		"steer_l":
			return Rect2(Vector2(m, vp.y - m - 150.0 * s), Vector2(150, 150) * s)
		"steer_r":
			return Rect2(Vector2(m + 150.0 * s + gap, vp.y - m - 150.0 * s), Vector2(150, 150) * s)
		"handbrake":
			return Rect2(Vector2(m, vp.y - m - 150.0 * s - gap - 66.0 * s), Vector2(300.0 * s + gap, 66.0 * s))
		"gas":
			return Rect2(Vector2(vp.x - m - 150.0 * s, vp.y - m - 230.0 * s), Vector2(150, 230) * s)
		"brake":
			return Rect2(Vector2(vp.x - m - 300.0 * s - gap, vp.y - m - 170.0 * s), Vector2(150, 170) * s)
		"refuel":
			return Rect2(Vector2(vp.x * 0.5 - 130.0, 110.0), Vector2(260, 64))
		"workshop":
			return Rect2(Vector2(vp.x * 0.5 - 130.0, 182.0), Vector2(260, 64))
	for i in range(GRID.size()):
		if GRID[i][0] == id:
			var gs: float = minf(s, 1.0)
			var cw: float = 86.0 * gs
			var ch: float = 78.0 * gs
			var col: int = i % 6
			var row: int = i / 6
			var total_w: float = 6.0 * cw + 5.0 * 8.0
			var x: float = vp.x * 0.5 - total_w * 0.5 + float(col) * (cw + 8.0)
			var y: float = vp.y - m - 3.0 * ch - 16.0 + float(row) * (ch + 8.0)
			return Rect2(Vector2(x, y), Vector2(cw, ch))
	return Rect2()

func layout() -> void:
	if _root == null:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var offs: Dictionary = GameState.settings.get("button_offsets", {})
	for id in buttons.keys():
		var b: TouchButton = buttons[id]
		var r: Rect2 = default_rect(id)
		var o: Array = offs.get(id, [0.0, 0.0])
		b.position = r.position + Vector2(float(o[0]), float(o[1]))
		b.size = r.size
		if id == "steer_l" or id == "steer_r":
			b.set_font_px(20)
	# top-left stack
	var mm: float = 300.0 if map_large else 172.0
	minimap.position = Vector2(14, 14)
	minimap.size = Vector2(mm, mm)
	minimap.range_m = 900.0 if map_large else 280.0
	var y0: float = 14.0 + mm + 8.0
	_place("speed", Vector2(14, y0), Vector2(172, 80))
	_place("fuel", Vector2(14, y0 + 88.0), Vector2(172, 38))
	# speed panel children
	var sp: Panel = _panels["speed"]
	_speed_label.position = Vector2(4, 0)
	_speed_label.size = Vector2(100, 54)
	sp.get_node("unit").position = Vector2(4, 54)
	sp.get_node("unit").size = Vector2(100, 22)
	_gear_label.position = Vector2(104, 2)
	_gear_label.size = Vector2(66, 30)
	var bg: ColorRect = sp.get_node("rpm_bg")
	bg.position = Vector2(108, 36)
	bg.size = Vector2(58, 8)
	_rpm_fill.size = bg.size
	_rpm_label.position = Vector2(100, 52)
	_rpm_label.size = Vector2(72, 22)
	var fp: Panel = _panels["fuel"]
	var fbg: ColorRect = fp.get_node("fuel_bg")
	fbg.position = Vector2(8, 6)
	fbg.size = Vector2(156, 12)
	_fuel_fill.size = fbg.size
	_fuel_label.position = Vector2(0, 14)
	_fuel_label.size = Vector2(172, 24)
	# top-right stack
	var w: float = 250.0
	_place("stats", Vector2(vp.x - w - 14.0, 14), Vector2(w, 142))
	var rows := [_money_label, _stage_label, _points_label, _level_label]
	for i in range(rows.size()):
		var lb: Label = rows[i]
		lb.position = Vector2(12, 4 + 34 * i)
		lb.size = Vector2(w - 24, 32)
	# top-centre
	_place("status", Vector2(vp.x * 0.5 - 190.0, 12), Vector2(380, 38))
	_status_label.size = Vector2(380, 38)
	signal_label.position = Vector2(vp.x * 0.5 - 190.0, 54)
	signal_label.size = Vector2(380, 30)
	passengers_label.position = Vector2(vp.x * 0.5 - 190.0, 126)
	passengers_label.size = Vector2(380, 28)
	hail_label.position = Vector2(vp.x * 0.5 - 190.0, 156)
	hail_label.size = Vector2(380, 28)
	line_label.position = Vector2(vp.x * 0.5 - 190.0, 184)
	line_label.size = Vector2(380, 26)
	weather_label.position = Vector2(vp.x * 0.5 - 190.0, 210)
	weather_label.size = Vector2(380, 24)
	_toast_label.position = Vector2(vp.x * 0.5 - 330.0, 88)
	_toast_label.size = Vector2(660, 40)
	_edit_banner.position = Vector2(vp.x * 0.5 - 340.0, 60)
	_edit_banner.size = Vector2(680, 112)

func _place(key: String, pos: Vector2, sz: Vector2) -> void:
	var p: Control = _panels[key]
	p.position = pos
	p.size = sz

func set_edit_mode(on: bool) -> void:
	edit_mode = on
	_edit_banner.visible = on
	if on:
		for id in buttons.keys():
			buttons[id].visible = true
			buttons[id].modulate.a = 1.0
		buttons["refuel"].visible = false

# ------------------------------------------------------------------ input router
func _input(event: InputEvent) -> void:
	if modal_open:
		return
	if event is InputEventScreenTouch:
		var e := event as InputEventScreenTouch
		if e.pressed:
			var b: TouchButton = _button_at(e.position)
			if b != null:
				if edit_mode:
					_touches[e.index] = {"btn": b, "grab": e.position - b.position}
				else:
					_touches[e.index] = {"btn": b, "grab": Vector2.ZERO}
					b.press(e.index)
			elif not edit_mode and _cam_finger == -99 and not _over_panel(e.position):
				_cam_finger = e.index
		else:
			if _touches.has(e.index):
				var t: Dictionary = _touches[e.index]
				var tb: TouchButton = t["btn"]
				if edit_mode:
					_save_offset(tb)
				else:
					tb.release()
				_touches.erase(e.index)
			if e.index == _cam_finger:
				_cam_finger = -99
				camera_drag_end.emit()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if _touches.has(d.index):
			if edit_mode:
				var t2: Dictionary = _touches[d.index]
				var tb2: TouchButton = t2["btn"]
				tb2.position = d.position - t2["grab"]
		elif d.index == _cam_finger:
			camera_drag.emit(d.relative)

func _button_at(p: Vector2) -> TouchButton:
	var best: TouchButton = null
	for id in buttons.keys():
		var b: TouchButton = buttons[id]
		if not b.visible:
			continue
		var r := Rect2(b.position - Vector2(6, 6), b.size + Vector2(12, 12))
		if r.has_point(p):
			best = b
	return best

func _over_panel(p: Vector2) -> bool:
	for k in _panels.keys():
		var c: Control = _panels[k]
		if c.visible and Rect2(c.position, c.size).has_point(p):
			return true
	return false

func _save_offset(b: TouchButton) -> void:
	var d: Rect2 = default_rect(b.id)
	var offs: Dictionary = GameState.settings["button_offsets"]
	offs[b.id] = [b.position.x - d.position.x, b.position.y - d.position.y]

func reset_layout() -> void:
	GameState.settings["button_offsets"] = {}
	layout()

# ------------------------------------------------------------------ live values
func steer_input() -> float:
	var v: float = 0.0
	if buttons["steer_l"].is_down:
		v -= 1.0
	if buttons["steer_r"].is_down:
		v += 1.0
	return v

func throttle_input() -> float:
	return 1.0 if buttons["gas"].is_down else 0.0

func brake_input() -> float:
	return 1.0 if buttons["brake"].is_down else 0.0

func handbrake_input() -> bool:
	return buttons["handbrake"].is_down

func release_all() -> void:
	for id in buttons.keys():
		buttons[id].release()
	_touches.clear()
	_cam_finger = -99

var workshop_prompt: bool = false
func update_values(bus: Microbus, station_prompt: bool) -> void:
	_speed_label.text = str(int(round(bus.speed_kmh)))
	_gear_label.text = "غ " + bus.gearbox.gear_label()
	var rf: float = clampf((bus.rpm - 800.0) / 5000.0, 0.0, 1.0)
	_rpm_fill.size.x = (_rpm_fill.get_parent() as Control).size.x * rf
	_rpm_fill.color = Color(1.0, 0.3, 0.2) if rf > 0.85 else Color(0.3, 0.8, 1.0)
	_rpm_label.text = "RPM " + str(int(bus.rpm))
	var ff: float = bus.fuel.fraction()
	_fuel_fill.size.x = (_fuel_fill.get_parent() as Control).size.x * ff
	_fuel_fill.color = Color(1.0, 0.25, 0.2) if bus.fuel.is_low() else Color(0.3, 0.9, 0.4)
	_fuel_label.text = "بنزين %d٪" % int(round(ff * 100.0))
	var pr: Dictionary = Economy.progress(GameState.points)
	_money_label.text = "الفلوس: %d ج  •  الطاقة: %d%%" % [GameState.money, int(GameState.energy)]
	_stage_label.text = "المرحلة: %d" % pr["stage"]
	_points_label.text = "النقاط: %d" % GameState.points
	_level_label.text = "المستوى: %d  (الأجرة %d ج)" % [pr["level"], pr["fare"]]
	var eng: String = "المحرك: شغال" if bus.engine_on else "المحرك: مطفي"
	var tr: String = "أوتوماتيك" if bus.gearbox.automatic else "منوال"
	_status_label.text = eng + "  |  " + tr
	_status_label.add_theme_color_override("font_color", Color(0.5, 1.0, 0.6) if bus.engine_on else Color(1.0, 0.6, 0.5))
	buttons["engine"].caption = "إيقاف" if bus.engine_on else "تشغيل"
	buttons["engine"].lit = bus.engine_on
	buttons["lights"].lit = bus.lights_on
	buttons["door"].lit = bus.door_open
	buttons["ind_l"].lit = bus.indicator == -1
	buttons["ind_r"].lit = bus.indicator == 1
	buttons["map"].lit = map_large
	buttons["trans"].caption = "أوتو" if bus.gearbox.automatic else "منوال"
	buttons["gear_up"].enabled = not bus.gearbox.automatic
	buttons["gear_dn"].enabled = not bus.gearbox.automatic
	if not edit_mode:
		buttons["refuel"].visible = station_prompt
		buttons["workshop"].visible = workshop_prompt

func toast(text: String, kind: String = "info") -> void:
	var col := Color.WHITE
	match kind:
		"good": col = Color(0.55, 1.0, 0.6)
		"warn": col = Color(1.0, 0.85, 0.35)
		"bad": col = Color(1.0, 0.45, 0.4)
	_toast_label.text = text
	_toast_label.add_theme_color_override("font_color", col)
	if _toast_tween:
		_toast_tween.kill()
	_toast_label.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(2.2)
	_toast_tween.tween_property(_toast_label, "modulate:a", 0.0, 0.6)

func add_modal(node: Control) -> void:
	modal_open = true
	release_all()
	_root.add_child(node)

func close_modal(node: Control) -> void:
	modal_open = false
	if node and node.get_parent():
		node.get_parent().remove_child(node)
		node.queue_free()
