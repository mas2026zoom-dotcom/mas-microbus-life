class_name PassengerManager
extends Node3D
## Real passenger system (spec sections 5-8): waiting groups at the station,
## roadside hailers with visible markers, gradual one-by-one boarding and
## alighting, fares by level, stop-place evaluation, and passenger complaints.

const CAPACITY := 14
const BOARD_RANGE := 10.0        # bus must be this close to a waiting group
const ALIGHT_RANGE := 20.0       # bus must be this close to the destination stop
const HAILER_COUNT := 8
const STATION_GROUPS := 4
const WALK_SPEED := 1.5
const HAIL_VISIBLE := 200.0
const FINE_DANGER_STOP := 20
const FINE_BLOCK_TRAFFIC := 10

## Named city stops (curb points). The station itself is the first entry.
const CITY_STOPS := {
	"الموقف": Vector3(45, 0, 45),
	"السوق": Vector3(98.5, 0, 98.5),
	"المستشفى": Vector3(278.5, 0, 98.5),
	"الجامعة": Vector3(98.5, 0, 278.5),
	"النادي": Vector3(278.5, 0, 278.5),
	"الكوبري": Vector3(188.5, 0, 351.5),
	"المدرسة": Vector3(351.5, 0, 188.5),
}

var city: City
var bus: Microbus
var stops: Dictionary = {}           # stop name -> Vector3 (city + town stations)
var _line_from := ""                 # active route filter; "" = accept everyone
var _line_to := ""

var riding: Array = []               # [{"dest": String, "warned": bool}]
var _groups: Array = []              # waiting/boarding groups and hailers
var _walkers: Array = []             # figures walking to/from the bus
var _rng := RandomNumberGenerator.new()
var _complaint_cd := 0.0
var _prev_speed := 0.0
var _stop_eval_done := false         # one stop-place evaluation per standstill
var hail_text := ""                  # written to hud.hail_label by main
var count_text := ""                 # written to hud.passengers_label by main

func _ready() -> void:
	_rng.seed = 2026
	for k in CITY_STOPS:
		stops[k] = CITY_STOPS[k]
	# named bus-stop signs at every city stop (except the station itself)
	for k in CITY_STOPS:
		if k != "الموقف":
			_build_stop_sign(k, CITY_STOPS[k])
	# waiting groups at the station shelter
	for i in range(STATION_GROUPS):
		var pos := Vector3(38.0 + float(i) * 4.5, 0, 30.0)
		_groups.append(_make_group(pos, _rand_dest("الموقف"), false))
	# roadside hailers on random curbs
	for i in range(HAILER_COUNT):
		_groups.append(_make_group(_rand_curb(), "", true))

func _rand_dest(near_name: String) -> String:
	var names: Array = stops.keys()
	names.erase(near_name)
	return names[_rng.randi() % names.size()]

func _rand_curb() -> Vector3:
	# a point on a sidewalk next to a random street, away from the station block
	var horizontal: bool = _rng.randf() < 0.5
	var street: float = float(_rng.randi_range(1, City.GRID)) * City.BLOCK
	var along: float = _rng.randf_range(20.0, City.BLOCK * City.GRID - 20.0)
	var side: float = (City.ROAD_WIDTH * 0.5 + 1.5) * (1.0 if _rng.randf() < 0.5 else -1.0)
	if horizontal:
		return Vector3(along, 0, street + side)
	return Vector3(street + side, 0, along)

func _nearest_stop_name(pos: Vector3) -> String:
	var best := ""
	var best_d := 1e9
	for n in stops:
		var d: float = pos.distance_to(stops[n])
		if d < best_d:
			best_d = d
			best = n
	return best

func _make_figure() -> Node3D:
	var root := Node3D.new()
	var colors := [Color(0.75, 0.3, 0.25), Color(0.25, 0.45, 0.75), Color(0.85, 0.75, 0.35), Color(0.4, 0.65, 0.4), Color(0.55, 0.35, 0.6), Color(0.9, 0.55, 0.3)]
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.16
	cap.height = 0.95
	body.mesh = cap
	body.position.y = 0.65
	var bm := StandardMaterial3D.new()
	bm.albedo_color = colors[_rng.randi() % colors.size()]
	body.material_override = bm
	root.add_child(body)
	var head := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.13
	sph.height = 0.26
	head.mesh = sph
	head.position.y = 1.32
	var hm := StandardMaterial3D.new()
	hm.albedo_color = Color(0.85, 0.65, 0.5)
	head.material_override = hm
	root.add_child(head)
	return root

func _make_marker() -> Label3D:
	var l := Label3D.new()
	l.text = "✋"
	l.font_size = 200
	l.pixel_size = 0.01
	l.modulate = Color(1.0, 0.9, 0.2)
	l.position.y = 2.1
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font = load("res://fonts/Cairo.ttf")
	return l

func _make_group(pos: Vector3, dest: String, hailer: bool) -> Dictionary:
	if dest == "":
		dest = _rand_dest(_nearest_stop_name(pos))
	var count: int = _rng.randi_range(1, 3)
	var figures: Array = []
	for k in range(count):
		var f := _make_figure()
		f.position = pos + Vector3(float(k % 3) * 0.7 - 0.7, 0.03, float(k / 3) * 0.6)
		add_child(f)
		figures.append(f)
	var marker: Label3D = null
	if hailer:
		marker = _make_marker()
		figures[0].add_child(marker)
	return {"pos": pos, "dest": dest, "left": count, "figures": figures, "hailer": hailer, "marker": marker, "boarding": false, "town": "دمنهور"}

## The town a stop belongs to: city stops are Damanhur, "موقف X" belongs to X.
func _town_of_stop(stop_name: String) -> String:
	if stop_name.begins_with("موقف ") and stop_name != "موقف":
		return stop_name.substr(5)
	return "دمنهور"

## Register another town's station: stop plus two waiting groups whose
## destinations follow the road network (connected towns and Damanhur stops).
func add_town_station(town: String, pos: Vector3) -> void:
	stops["موقف " + town] = pos
	var dests: Array = []
	for n in TownData.connected(town):
		dests.append("موقف " + n if n != "دمنهور" else "الموقف")
	if town == "دمنهور":
		return
	for i in range(2):
		var gpos := pos + Vector3(_rng.randf_range(-8.0, 8.0), 0, _rng.randf_range(4.0, 10.0))
		var g := _make_group(gpos, "", true)
		g["town"] = town
		g["dest"] = dests[_rng.randi() % dests.size()] if not dests.is_empty() else "الموقف"
		g["marker"].text = "✋"
		_groups.append(g)

func set_line(from_town: String, to_town: String) -> void:
	_line_from = from_town
	_line_to = to_town

func line_active() -> bool:
	return _line_from != ""

func _door_pos() -> Vector3:
	return bus.global_transform * Vector3(1.4, 0.03, 0.3)

# ------------------------------------------------------------------ main loop
func _physics_process(dt: float) -> void:
	if bus == null:
		return
	_complaint_cd = maxf(0.0, _complaint_cd - dt)
	var stopped: bool = bus.speed_kmh < 2.0
	if not stopped:
		_stop_eval_done = false
	_update_groups(dt, stopped)
	_update_walkers(dt)
	_update_alighting(stopped)
	_update_complaints()
	_update_labels()

func _update_groups(dt: float, stopped: bool) -> void:
	var bp: Vector3 = bus.global_position
	for g in _groups:
		if g["left"] <= 0:
			continue
		var d: float = bp.distance_to(g["pos"])
		# marker only within visible range
		if g["marker"] != null:
			g["marker"].visible = d < HAIL_VISIBLE
			g["marker"].position.y = 2.1 + sin(Time.get_ticks_msec() * 0.004) * 0.15
		# full bus: passengers refuse to board (spec: يرفضون الركوب إذا السيارة مزدحمة)
		if stopped and d < BOARD_RANGE and riding.size() + _walkers.size() >= CAPACITY and _complaint_cd <= 0.0:
			_complaint_cd = 10.0
			GameState.message.emit("المكروباص مليان (%d راكب) - الركاب مش هيركبوا" % CAPACITY, "warn")
		# route filter (spec: لا يتم تحميل الركاب الذين لا يتناسب مقصدهم مع خط السير)
		var route_ok: bool = _line_from == "" or (g["town"] == _line_from and _town_of_stop(g["dest"]) == _line_to)
		# boarding: stopped next to the group and there is room
		if stopped and d < BOARD_RANGE and route_ok and riding.size() + _walkers.size() < CAPACITY:
			if not g["boarding"]:
				g["boarding"] = true
				_send_walker_to_bus(g)
		elif g["boarding"] and (not stopped or d >= BOARD_RANGE):
			g["boarding"] = false   # bus moved off; remaining people wait
	for g in _groups:
		# stagger: only one walker per group at a time
		if g["boarding"] and g["left"] > 0 and riding.size() + _walkers.size() < CAPACITY:
			var walking := 0
			for w in _walkers:
				if w["group"] == g and w["mode"] == "board":
					walking += 1
			if walking == 0:
				_send_walker_to_bus(g)

func _send_walker_to_bus(g: Dictionary) -> void:
	if g["left"] <= 0 or g["figures"].is_empty():
		return
	var f: Node3D = g["figures"].pop_back()
	g["left"] -= 1
	_walkers.append({"node": f, "mode": "board", "group": g, "dest": g["dest"], "phase": 0.0})

func _update_walkers(dt: float) -> void:
	var done: Array = []
	for w in _walkers:
		var target: Vector3
		if w["mode"] == "board":
			target = _door_pos()
		else:
			target = w["target"]
		var n: Node3D = w["node"]
		var to: Vector3 = target - n.global_position
		to.y = 0.0
		var dist: float = to.length()
		if dist < 0.5:
			done.append(w)
			continue
		var step: Vector3 = to.normalized() * WALK_SPEED * dt
		n.global_position += step
		n.rotation.y = atan2(-step.x, -step.z)
		w["phase"] += dt * 8.0
		n.position.y = 0.03 + absf(sin(w["phase"])) * 0.04
	for w in done:
		_walkers.erase(w)
		if w["mode"] == "board":
			w["node"].queue_free()
			riding.append({"dest": w["dest"], "warned": false})
		else:
			# alighted passenger reached the sidewalk: fade out
			w["node"].queue_free()

func _update_alighting(stopped: bool) -> void:
	if riding.is_empty():
		return
	var bp: Vector3 = bus.global_position
	# warn once per passenger when their stop is near
	for r in riding:
		if not r["warned"] and bp.distance_to(stops[r["dest"]]) < 45.0:
			r["warned"] = true
			GameState.message.emit("راكب عايز ينزل: " + r["dest"], "warn")
	if not stopped:
		return
	# who gets off here?
	var getting_off: Array = []
	for r in riding:
		if bp.distance_to(stops[r["dest"]]) < ALIGHT_RANGE:
			getting_off.append(r)
	if getting_off.is_empty():
		return
	_evaluate_stop_place()
	var fare_each: int = Economy.progress(GameState.points)["fare"]
	var total := 0
	for r in getting_off:
		riding.erase(r)
		total += fare_each
		GameState.passengers_delivered += 1
		var f := _make_figure()
		f.position = _door_pos()
		add_child(f)
		var side: Vector3 = bus.global_transform.basis.x
		_walkers.append({"node": f, "mode": "alight", "target": _door_pos() + side * 4.0, "phase": 0.0})
	GameState.add_money(total, "أجرة")
	GameState.add_points(2 * getting_off.size(), "توصيل ركاب")
	GameState.total_fares += total
	GameState.message.emit("+%d ج أجرة و +%d نقاط (%d راكب - %s)" % [total, 2 * getting_off.size(), getting_off.size(), getting_off[0]["dest"]], "good")

func _evaluate_stop_place() -> void:
	if _stop_eval_done:
		return
	_stop_eval_done = true
	var bp: Vector3 = bus.global_position
	# inside the station yard is always fine
	if bp.distance_to(stops["الموقف"]) < 30.0:
		return
	# dangerous: stopped at a signalised intersection
	for tl in city.traffic_lights:
		if bp.distance_to(tl.global_position) < 16.0:
			GameState.add_money(-FINE_DANGER_STOP)
			GameState.add_points(-2)
			GameState.total_fines += FINE_DANGER_STOP
			GameState.message.emit("توقفت في مكان خطر عند إشارة! خصم %d ج و 2 نقاط" % FINE_DANGER_STOP, "bad")
			return
	# blocking traffic: stopped mid-road, far from the curb
	var dx: float = _street_dist(bp.x)
	var dz: float = _street_dist(bp.z)
	var nearest: float = minf(dx, dz)
	var on_road: bool = nearest < City.ROAD_WIDTH * 0.5
	var near_curb: bool = nearest > City.ROAD_WIDTH * 0.5 - 4.5 and nearest < City.ROAD_WIDTH * 0.5 + 4.5
	if on_road and not near_curb:
		GameState.add_money(-FINE_BLOCK_TRAFFIC)
		GameState.add_points(-2)
		GameState.total_fines += FINE_BLOCK_TRAFFIC
		GameState.message.emit("قفت في نص الشارع وعطلت المرور! خصم %d ج و 2 نقاط" % FINE_BLOCK_TRAFFIC, "bad")

## Small bus-stop totem: pole, board and the stop's name (v0.2).
func _build_stop_sign(stop_name: String, p: Vector3) -> void:
	var pole := MicrobusBuilder.mat(Color(0.55, 0.55, 0.58), 0.8)
	MicrobusBuilder.box(self, "pole", Vector3(0.12, 2.6, 0.12), p + Vector3(0, 1.3, 0), pole, false)
	MicrobusBuilder.box(self, "board", Vector3(2.6, 1.0, 0.1), p + Vector3(0, 2.7, 0), MicrobusBuilder.mat(Color(0.1, 0.35, 0.65), 0.6), false)
	var lb := Label3D.new()
	lb.text = stop_name
	lb.font_size = 110
	lb.pixel_size = 0.011
	lb.modulate = Color(1, 1, 1)
	lb.position = p + Vector3(0, 2.7, 0.07)
	lb.font = load("res://fonts/Cairo.ttf")
	add_child(lb)

func _street_dist(v: float) -> float:
	# distance to the nearest street centreline (streets at multiples of BLOCK)
	var m: float = fmod(v, City.BLOCK)
	return minf(m, City.BLOCK - m)

func _update_complaints() -> void:
	if riding.is_empty() or _complaint_cd > 0.0:
		_prev_speed = bus.speed_kmh
		return
	# crash: big speed loss in one physics tick
	if _prev_speed - bus.speed_kmh > 22.0:
		_complaint_cd = 15.0
		GameState.message.emit("الركاب اتخضوا من الخبطة!", "bad")
	elif bus.speed_kmh > 62.0:
		_complaint_cd = 20.0
		GameState.message.emit("الركاب خايفين: على مهلك يا أسطى", "warn")
	_prev_speed = bus.speed_kmh

func _update_labels() -> void:
	count_text = "الركاب: %d/%d" % [riding.size() + _walkers.size(), CAPACITY]
	var bp: Vector3 = bus.global_position
	var best_txt := ""
	var best_d := HAIL_VISIBLE
	for g in _groups:
		if not g["hailer"] or g["left"] <= 0:
			continue
		var d: float = bp.distance_to(g["pos"])
		if d < best_d:
			best_d = d
			best_txt = "✋ %s — %d راكب — %d م" % [g["dest"], g["left"], int(d)]
	hail_text = best_txt
