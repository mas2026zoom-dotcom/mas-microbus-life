extends Node
## Wires the game together: world, bus, camera, audio, HUD, save, rules.

const WORLD_LIMIT := 9000.0
const SIGNAL_WARN_DIST := 200.0

var world: City
var bus: Microbus
var traffic: TrafficManager
var road_traffic: RoadTraffic
var pedestrians: PedestrianManager
var passengers: PassengerManager
var towns: Dictionary = {}             # town name -> Town
var town_stations: Dictionary = {}     # town name -> station Vector3
var _line_ui: Control
var walker: PlayerWalker
var life: LifeManager
var _on_foot := false
var _life_ui: Control
var missions: MissionManager
var weather: Weather
var workshop_areas: Array = []
var _workshop_ui: Control
var rig: CameraRig
var audio: Node
var hud: Hud
var _settings_ui: Control
var _station_ui: Control
var _map_ui: Control
var _since_crash: float = 99.0
var _in_station: bool = false
var _signal_prev: Dictionary = {}     # stop-line key -> previous signed distance
var _signal_fined: Dictionary = {}    # stop-line key -> true while inside intersection

func _ready() -> void:
	SaveSystem.load_game()
	world = City.new()
	add_child(world)
	bus = Microbus.new()
	bus.name = "Microbus"
	add_child(bus)
	audio = preload("res://scripts/audio/engine_audio.gd").new()
	add_child(audio)
	bus.audio = audio
	traffic = TrafficManager.new()
	traffic.city = world
	traffic.bus = bus
	add_child(traffic)
	pedestrians = PedestrianManager.new()
	add_child(pedestrians)
	passengers = PassengerManager.new()
	passengers.city = world
	passengers.bus = bus
	add_child(passengers)
	_build_region()
	rig = CameraRig.new()
	add_child(rig)
	rig.target = bus
	rig.set_mode(int(GameState.settings.get("camera_mode", 1)))
	hud = Hud.new()
	add_child(hud)
	hud.minimap.map_data = world.map_data()
	_place_bus()
	_connect()
	apply_settings()
	SaveSystem.save_provider = _capture_for_save
	GameState.message.emit("أهلاً! اضغط تشغيل ثم بنزين", "info")

func _place_bus() -> void:
	var t: Transform3D = world.spawn_transform
	var p: Array = GameState.player_pos
	if p.size() == 3:
		var pos := Vector3(float(p[0]), float(p[1]), float(p[2]))
		if Vector2(pos.x, pos.z).length() < WORLD_LIMIT and pos.y > -1.0 and pos.y < 6.0:
			t = Transform3D(Basis(Vector3.UP, GameState.player_yaw), pos + Vector3(0, 0.6, 0))
	bus.global_transform = t
	bus.linear_velocity = Vector3.ZERO

func _capture_for_save() -> void:
	if bus == null or not is_instance_valid(bus):
		return
	var p: Vector3 = bus.global_position
	GameState.player_pos = [p.x, p.y, p.z]
	var f: Vector3 = -bus.global_transform.basis.z
	GameState.player_yaw = atan2(-f.x, -f.z)
	GameState.settings["camera_mode"] = rig.mode

func _connect() -> void:
	bus.notice.connect(hud.toast)
	GameState.message.connect(hud.toast)
	bus.crashed.connect(_on_crash)
	hud.engine_pressed.connect(bus.toggle_engine)
	hud.lights_pressed.connect(bus.toggle_lights)
	hud.horn_changed.connect(bus.set_horn)
	hud.door_pressed.connect(bus.toggle_door)
	hud.camera_pressed.connect(func(): hud.toast("الكاميرا: " + rig.cycle(), "info"))
	hud.map_pressed.connect(_toggle_big_map)
	hud.ind_left_pressed.connect(func(): bus.set_indicator(-1))
	hud.ind_right_pressed.connect(func(): bus.set_indicator(1))
	hud.gear_up_pressed.connect(bus.shift_up)
	hud.gear_down_pressed.connect(bus.shift_down)
	hud.trans_pressed.connect(bus.toggle_transmission)
	hud.menu_pressed.connect(_open_settings)
	hud.refuel_pressed.connect(_open_station)
	hud.line_pressed.connect(_open_lines)
	hud.exit_bus_pressed.connect(_on_exit_bus)
	hud.interact_pressed.connect(_on_interact)
	hud.missions_pressed.connect(_open_missions)
	hud.workshop_pressed.connect(_open_workshop)
	hud.layout_saved.connect(func(): SaveSystem.save_game(); hud.toast("مكان الأزرار اتحفظ", "good"))
	hud.camera_drag.connect(func(rel: Vector2): rig.add_drag(rel))
	hud.camera_drag_end.connect(rig.end_drag)

# ---------------------------------------------------------------- settings
func apply_settings() -> void:
	var s: Dictionary = GameState.settings
	rig.sensitivity = float(s["camera_sensitivity"])
	audio.set_master_volume(float(s["master_volume"]))
	Engine.max_fps = int(s["fps_cap"])
	var q: int = int(s["graphics_quality"])
	var vp: Viewport = get_viewport()
	match q:
		0:
			world.sun.shadow_enabled = false
			world.env.fog_enabled = false
			vp.msaa_3d = Viewport.MSAA_DISABLED
		1:
			world.sun.shadow_enabled = true
			world.sun.directional_shadow_max_distance = 70.0
			world.env.fog_enabled = true
			vp.msaa_3d = Viewport.MSAA_DISABLED
		_:
			world.sun.shadow_enabled = true
			world.sun.directional_shadow_max_distance = 140.0
			world.env.fog_enabled = true
			vp.msaa_3d = Viewport.MSAA_2X
	# phase 8: quality also scales NPC density and weather cost
	if weather != null:
		weather.quality = q
	if traffic != null:
		traffic.set_max_active([8, 11, 14][q])
	if road_traffic != null:
		road_traffic.set_max_active([12, 20, 30][q])
	if pedestrians != null:
		pedestrians.set_max_active([10, 14, 18][q])
	hud.layout()

func _open_settings() -> void:
	if hud.modal_open:
		return
	_settings_ui = ModalPanels.settings(hud, apply_settings, _close_settings, _start_edit_layout, _reset_progress)
	hud.add_modal(_settings_ui)

func _close_settings() -> void:
	hud.close_modal(_settings_ui)
	_settings_ui = null
	SaveSystem.save_game()

func _start_edit_layout() -> void:
	_close_settings()
	hud.set_edit_mode(true)

func _reset_progress() -> void:
	SaveSystem.delete_save()
	GameState.reset()
	hud.close_modal(_settings_ui)
	get_tree().reload_current_scene()

func _open_station() -> void:
	if hud.modal_open:
		return
	_station_ui = ModalPanels.station(bus, _close_station)
	hud.add_modal(_station_ui)

func _close_station() -> void:
	hud.close_modal(_station_ui)
	_station_ui = null
	SaveSystem.save_game()

# ---------------------------------------------------------------- rules
func _on_crash(impact: float, other: Node) -> void:
	_since_crash = 0.0
	var repair: int = 0
	if impact >= 25.0:
		repair = mini(int(impact * 3.0), GameState.money)
	var msg: String = "اصطدام بسرعة %d كم/س" % int(impact)
	if other.is_in_group("vehicle"):
		GameState.add_points(-Economy.FINE_CAR_CRASH_POINTS)
		msg += " - خصم %d نقاط" % Economy.FINE_CAR_CRASH_POINTS
	if repair > 0:
		GameState.add_money(-repair)
		msg += " - تكلفة إصلاح %d ج" % repair
	hud.toast(msg, "bad")

func _physics_process(dt: float) -> void:
	if weather != null and hud != null and hud.weather_label != null:
		hud.weather_label.text = weather.hud_text()
	_since_crash += dt
	# controls: touch HUD plus keyboard for desktop testing
	var steer: float = hud.steer_input()
	var throttle: float = hud.throttle_input()
	var brake: float = hud.brake_input()
	var hb: bool = hud.handbrake_input()
	if Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A):
		steer -= 1.0
	if Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D):
		steer += 1.0
	if Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W):
		throttle = 1.0
	if Input.is_physical_key_pressed(KEY_DOWN) or Input.is_physical_key_pressed(KEY_S):
		brake = 1.0
	if Input.is_physical_key_pressed(KEY_SPACE):
		hb = true
	if hud.modal_open or hud.edit_mode:
		steer = 0.0
		throttle = 0.0
		brake = 0.0
		hb = true
	if _on_foot:
		walker.input_fwd = throttle - brake * 0.6
		walker.input_turn = -steer
		bus.input_steer = 0.0
		bus.input_throttle = 0.0
		bus.input_brake = 0.0
		bus.input_handbrake = true
	else:
		bus.input_steer = clampf(steer, -1.0, 1.0)
		bus.input_throttle = throttle
		bus.input_brake = brake
		bus.input_handbrake = hb
	# v0.2: points come from delivered passengers, money from fares - no
	# per-distance handouts (the user called the old accounting wrong).
	GameState.total_distance_m += bus.take_distance()
	_process_signals()
	# out of bounds / fell through: put the bus back on the road
	var p: Vector3 = bus.global_position
	var city_c := Vector2(180.0, 180.0)
	if Vector2(p.x, p.z).distance_to(city_c) > WORLD_LIMIT or p.y < -8.0:
		bus.linear_velocity = Vector3.ZERO
		bus.angular_velocity = Vector3.ZERO
		bus.global_transform = world.spawn_transform
		hud.toast("رجعناك للطريق", "warn")

# ------------------------------------------------------------ on foot (phase 5)
func _on_exit_bus() -> void:
	if not _on_foot:
		if bus.speed_kmh > 2.0:
			hud.toast("قف الأول عشان تنزل", "warn")
			return
		var door: Vector3 = bus.global_transform * Vector3(2.0, 0.5, 0.3)
		walker.spawn_at(door, bus.rotation.y)
		rig.target = walker
		rig._initialised = false
		if rig.mode == 0:
			rig.set_mode(2)   # inside-the-bus camera makes no sense on foot
		_on_foot = true
		bus.input_throttle = 0.0
		bus.input_steer = 0.0
		bus.input_handbrake = true
		hud.buttons["exit_bus"].caption = "ركوب"
		hud.toast("نزلت - امشي بالأزرار، وارجع للباب عشان تركب", "info")
	else:
		var door: Vector3 = bus.global_transform * Vector3(1.6, 0.5, 0.3)
		if walker.global_position.distance_to(door) > 3.5:
			hud.toast("روح جنب باب المكروباص عشان تركب", "warn")
			return
		walker.park()
		rig.target = bus
		rig._initialised = false
		_on_foot = false
		hud.buttons["exit_bus"].caption = "نزول"
		hud.toast("ركبت المكروباص", "info")

func _on_interact() -> void:
	if not _on_foot:
		hud.toast("انزل من المكروباص الأول", "warn")
		return
	var near: Dictionary = life.nearest_interactable()
	if near.is_empty():
		hud.toast("مفيش حاجة قريبة - امشي لمحل أو بيت", "info")
		return
	if _life_ui != null:
		return
	match near["kind"]:
		"shop":
			_life_ui = ModalPanels.shop(near["name"], life, _close_life_ui)
			hud.add_modal(_life_ui)
		"house":
			var h: Dictionary = near["data"]
			_life_ui = ModalPanels.house_door(h, life, _enter_house.bind(h), _close_life_ui)
			hud.add_modal(_life_ui)
		"exit":
			_close_life_ui()
			life.exit_house()

func _enter_house(h: Dictionary) -> void:
	_close_life_ui()
	life.enter_house(h)
	_life_ui = ModalPanels.house_inside(h, _sleep_in_house, _save_in_house, _exit_house)
	hud.add_modal(_life_ui)

func _sleep_in_house() -> void:
	GameState.energy = 100.0
	SaveSystem.save_game()
	hud.toast("نمت وصحيت نشيط - الطاقة 100%", "good")

func _save_in_house() -> void:
	SaveSystem.save_game()
	hud.toast("اللعبة اتحفظت", "good")

func _exit_house() -> void:
	_close_life_ui()
	life.exit_house()

func _close_life_ui() -> void:
	hud.close_modal(_life_ui)
	_life_ui = null

# ------------------------------------------------------------ big map (v0.2)
func _toggle_big_map() -> void:
	if _map_ui != null:
		hud.close_modal(_map_ui)
		_map_ui = null
		hud.buttons["map"].lit = false
		return
	var bm := BigMap.new()
	bm.set_anchors_preset(Control.PRESET_FULL_RECT)
	bm.setup(town_stations, TownData.ROADS)
	bm.closed.connect(_toggle_big_map)
	_map_ui = bm
	hud.add_modal(bm)
	hud.buttons["map"].lit = true

# ------------------------------------------------------------ towns and highways (phase 4)
func _build_region() -> void:
	# desert/field ground for the whole governorate map
	var g := StaticBody3D.new()
	g.position = Vector3(180, -1.08, 900)
	var gmi := MeshInstance3D.new()
	var gbm := BoxMesh.new()
	gbm.size = Vector3(22000, 2, 24000)
	gmi.mesh = gbm
	gmi.material_override = MicrobusBuilder.mat(Color(0.55, 0.62, 0.45), 0.98)
	g.add_child(gmi)
	var gcs := CollisionShape3D.new()
	var gbs := BoxShape3D.new()
	gbs.size = gbm.size
	gcs.shape = gbs
	g.add_child(gcs)
	g.add_to_group("ground")
	add_child(g)
	# towns (Damanhur already exists as the City)
	for tname in TownData.TOWNS:
		var td: Dictionary = TownData.TOWNS[tname]
		if tname == "دمنهور":
			town_stations[tname] = td["pos"]
			continue
		var t := Town.new()
		t.setup(tname, td["pos"], int(td["blocks"]), int(td["seed"]), world)
		add_child(t)
		towns[tname] = t
		town_stations[tname] = t.station_pos
		passengers.add_town_station(tname, t.station_pos)
	# intercity highways
	road_traffic = RoadTraffic.new()
	road_traffic.bus = bus
	add_child(road_traffic)
	var hw_kinds := ["car", "car", "car", "taxi", "microbus", "microbus", "microbus", "pickup", "pickup", "truck", "tuktuk"]
	for r in TownData.ROADS:
		var h := Highway.new()
		h.setup(town_stations[r[0]], town_stations[r[1]])
		add_child(h)
		var a: Vector3 = town_stations[r[0]]
		var b: Vector3 = town_stations[r[1]]
		var hl: float = a.distance_to(b)
		road_traffic.add_segment(a, b, 3.0, clampi(int(hl / 260.0) + 2, 3, 12), 60.0, hw_kinds)
	# slow local traffic on each town's main street
	var tk := ["tuktuk", "tuktuk", "donkey", "car", "pickup", "microbus"]
	for tname in towns:
		var tw: Town = towns[tname]
		var span2: float = Town.T_BLOCK * float(maxi(int(TownData.TOWNS[tname]["blocks"]) - 1, 1))
		road_traffic.add_segment(tw.position + Vector3(0, 0, 8), tw.position + Vector3(0, 0, span2 + 4), 2.7, 2, 6.0, tk)
	_build_fields()

## Field patches between the towns: varied greens and soil (v0.2 visuals).
func _build_fields() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	var fcols := [Color(0.24, 0.5, 0.14), Color(0.52, 0.62, 0.2), Color(0.62, 0.5, 0.24), Color(0.18, 0.42, 0.14), Color(0.66, 0.6, 0.3), Color(0.4, 0.56, 0.18)]
	var fmats: Array = []
	for c in fcols:
		var fm := StandardMaterial3D.new()
		fm.albedo_color = c
		fm.albedo_texture = GameTextures.grass()
		fm.uv1_triplanar = true
		fm.uv1_scale = Vector3.ONE * 0.05
		fm.roughness = 1.0
		fmats.append(fm)
	for i in range(140):
		var fp := Vector3(rng.randf_range(-3300.0, 4500.0), 0, rng.randf_range(-6200.0, 8100.0))
		var fsx := rng.randf_range(220.0, 520.0)
		var fsz := rng.randf_range(220.0, 520.0)
		var skip := false
		for tname in town_stations:
			var rad: float = (430.0 if tname == "دمنهور" else 230.0) + maxf(fsx, fsz) * 0.5
			if Vector2(fp.x - town_stations[tname].x, fp.z - town_stations[tname].z).length() < rad:
				skip = true
				break
		if skip:
			continue
		var fmi := MeshInstance3D.new()
		var fbm := BoxMesh.new()
		fbm.size = Vector3(fsx, 0.06, fsz)
		fmi.mesh = fbm
		fmi.material_override = fmats[rng.randi() % fmats.size()]
		fmi.position = fp + Vector3(0, -0.02, 0)
		fmi.rotation.y = rng.randf_range(0.0, PI)
		fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(fmi)
	# life systems: walking, shops, houses (phase 5)
	walker = PlayerWalker.new()
	add_child(walker)
	life = LifeManager.new()
	life.walker = walker
	life.city = world
	add_child(life)
	life.setup_shops([Vector3(98.5, 0, 150), Vector3(188.5, 0, 98.5), Vector3(278.5, 0, 240)], town_stations)
	_build_workshops()
	missions = MissionManager.new()
	missions.passengers = passengers
	add_child(missions)
	# weather + day-night (phase 7)
	weather = Weather.new()
	weather.city = world
	weather.bus = bus
	add_child(weather)
	life.setup_houses([
		{"id": "house_improved_d", "name": "بيت محسن - دمنهور", "pos": Vector3(150, 0, 188.5), "price": 5000},
		{"id": "house_big_d", "name": "بيت كبير - دمنهور", "pos": Vector3(320, 0, 98.5), "price": 12000},
		{"id": "villa_small_d", "name": "فيلا صغيرة - دمنهور", "pos": Vector3(60, 0, 351.5), "price": 25000},
	], town_stations)

func _nearest_station_town() -> String:
	var best := ""
	var best_d := 45.0
	for tname in town_stations:
		var d: float = bus.global_position.distance_to(town_stations[tname])
		if d < best_d:
			best_d = d
			best = tname
	return best

func _open_lines() -> void:
	if _line_ui != null:
		return
	var town := _nearest_station_town()
	if town == "":
		hud.toast("لازم تكون جوه موقف عشان تختار الخط", "warn")
		return
	if bus.speed_kmh > 3.0:
		hud.toast("قف الأول عشان تختار الخط", "warn")
		return
	var ls: Array = []
	for dest in TownData.connected(town):
		var km: float = town_stations[town].distance_to(town_stations[dest]) / 100.0
		ls.append({"to": dest, "km": km})
	_line_ui = ModalPanels.lines(town, ls, _on_line_picked.bind(town), _close_lines)
	hud.add_modal(_line_ui)

func _on_line_picked(dest: String, from_town: String) -> void:
	_close_lines()
	if dest == "":
		passengers.set_line("", "")
		GameState.current_line = ""
		hud.toast("خط داخلي - كل ركاب " + from_town + " هيركبوا", "info")
	else:
		passengers.set_line(from_town, dest)
		GameState.current_line = from_town + " - " + dest
		hud.toast("خط " + GameState.current_line + " - بس ركاب " + dest + " هيركبوا", "good")

func _close_lines() -> void:
	hud.close_modal(_line_ui)
	_line_ui = null

func _update_line_label() -> void:
	if GameState.current_line == "":
		hud.line_label.text = ""
		return
	var parts: PackedStringArray = GameState.current_line.split(" - ")
	if parts.size() != 2 or not town_stations.has(parts[1]):
		hud.line_label.text = ""
		return
	var d: float = bus.global_position.distance_to(town_stations[parts[1]])
	var km: float = d / 100.0
	var mins: int = int(ceil(km / 0.6))   # ~36 km/h average
	hud.line_label.text = "خط %s • متبقي %.1f كم • ~%d د" % [GameState.current_line, km, mins]


# ------------------------------------------------------------ workshops + missions (phase 6)
func _build_workshops() -> void:
	var spots: Array = [Vector3(188.5, 0, 200)]   # دمنهور
	for tname in ["أبو حمص", "كفر الدوار", "إيتاي البارود", "شبراخيت", "الرحمانية", "كوم حمادة"]:
		spots.append(town_stations[tname] + Vector3(-14.0, 0, -10.0))
	for sp in spots:
		var b := StaticBody3D.new()
		b.position = sp + Vector3(0, 2.5, 0)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(12.0, 5.0, 9.0)
		mi.mesh = bm
		mi.material_override = MicrobusBuilder.mat(Color(0.5, 0.45, 0.55), 0.85)
		b.add_child(mi)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = bm.size
		cs.shape = bs
		b.add_child(cs)
		b.add_to_group("building")
		add_child(b)
		var sign := Label3D.new()
		sign.text = "🔧 ورشة"
		sign.font_size = 100
		sign.pixel_size = 0.02
		sign.position = sp + Vector3(0, 5.6, 0)
		sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign.font = load("res://fonts/Cairo.ttf")
		add_child(sign)
		var fa := Area3D.new()
		fa.position = sp + Vector3(0, 1.5, 0)
		var fcs := CollisionShape3D.new()
		var fbs := BoxShape3D.new()
		fbs.size = Vector3(18.0, 4.0, 15.0)
		fcs.shape = fbs
		fa.add_child(fcs)
		add_child(fa)
		workshop_areas.append(fa)

func _in_workshop() -> bool:
	for a in workshop_areas:
		if a.overlaps_body(bus):
			return true
	return false

func _open_workshop() -> void:
	if _workshop_ui != null:
		return
	if bus.speed_kmh > 3.0:
		hud.toast("قف الأول جوه الورشة", "warn")
		return
	_workshop_ui = ModalPanels.workshop(bus, _close_workshop)
	hud.add_modal(_workshop_ui)

func _close_workshop() -> void:
	hud.close_modal(_workshop_ui)
	_workshop_ui = null

func _open_missions() -> void:
	if _workshop_ui != null or _life_ui != null:
		return
	_workshop_ui = ModalPanels.missions(missions, _close_workshop)
	hud.add_modal(_workshop_ui)

# ------------------------------------------------------------ traffic lights
func _process_signals() -> void:
	var fwd: Vector3 = -bus.global_transform.basis.z
	var best_d := SIGNAL_WARN_DIST
	var best_txt := ""
	for li in range(world.traffic_lights.size()):
		var tl: TrafficLight = world.traffic_lights[li]
		for si in range(4):
			var line: Dictionary = tl.stop_lines()[si]
			var dir: Vector3 = line["dir"]
			if fwd.dot(dir) < 0.6:
				continue   # not our approach direction
			var rel: Vector3 = bus.global_position - line["pos"]
			var d: float = rel.dot(dir)          # >0 means we passed the line
			var lat: float = (rel - dir * d).length()
			if lat > 6.0:
				continue   # not on this approach lane
			var key := "%d:%d" % [li, si]
			var prev: float = _signal_prev.get(key, 999.0)
			_signal_prev[key] = d
			if d < -SIGNAL_WARN_DIST or d > 40.0:
				_signal_fined.erase(key)
				continue
			var state: String = tl.state_for(line["axis"])
			# violation: crossed the stop line forward while red
			if prev <= 0.0 and d > 0.0 and state == "red" and not _signal_fined.has(key) and bus.speed_kmh > 5.0:
				_signal_fined[key] = true
				GameState.add_money(-Economy.FINE_RED_LIGHT_MONEY, "مخالفة إشارة")
				GameState.add_points(-Economy.FINE_RED_LIGHT_POINTS, "مخالفة إشارة")
				hud.toast("تجاوزت إشارة حمراء! خصم %d ج و %d نقاط" % [Economy.FINE_RED_LIGHT_MONEY, Economy.FINE_RED_LIGHT_POINTS], "bad")
			# approach warning (nearest red/yellow light ahead wins)
			var ahead := -d
			if ahead > 0.0 and ahead < best_d and state != "green":
				best_d = ahead
				if state == "red":
					best_txt = "الإشارة حمراء %d - متبقي %d م" % [int(ceil(tl.red_countdown(line["axis"]))), int(ahead)]
				else:
					best_txt = "الإشارة صفراء - متبقي %d م" % int(ahead)
			elif ahead > 0.0 and ahead < best_d:
				best_d = ahead
				best_txt = "متبقي %d م على الإشارة" % int(ahead)
	hud.signal_label.text = best_txt
	hud.passengers_label.text = passengers.count_text
	hud.hail_label.text = passengers.hail_text
	_update_line_label()

func _process(_dt: float) -> void:
	if _map_ui != null:
		_map_ui.bus_pos = bus.global_position
		_map_ui.bus_fwd = -bus.global_transform.basis.z
		var parts: PackedStringArray = GameState.current_line.split(" - ")
		_map_ui.line_to = parts[1] if parts.size() == 2 else ""
	var near_station: bool = world.in_fuel_area(bus) and bus.speed_kmh < 3.0
	hud.workshop_prompt = _in_workshop() and bus.speed_kmh < 3.0 and not hud.modal_open
	hud.update_values(bus, near_station and not hud.modal_open)
	var f: Vector3 = -bus.global_transform.basis.z
	hud.minimap.set_state(bus.global_position, atan2(-f.x, -f.z))

func _unhandled_key_input(event: InputEvent) -> void:
	var e := event as InputEventKey
	if e == null or not e.pressed or e.echo:
		return
	match e.physical_keycode:
		KEY_E: bus.toggle_engine()
		KEY_L: bus.toggle_lights()
		KEY_C: hud.toast("الكاميرا: " + rig.cycle(), "info")
		KEY_H: bus.set_horn(true)
		KEY_F: bus.toggle_door()
		KEY_Q: bus.set_indicator(-1)
		KEY_R: bus.set_indicator(1)
		KEY_X: bus.shift_up()
		KEY_Z: bus.shift_down()
		KEY_T: bus.toggle_transmission()
		KEY_ESCAPE: _open_settings()
	if e.physical_keycode == KEY_H:
		get_tree().create_timer(0.35).timeout.connect(func(): bus.set_horn(false))
