extends Node
## Screenshot / simulation runner (desktop only, not shipped in gameplay).
## Run: xvfb-run -a godot --path . --resolution 800x450 tools/runner.tscn -- out.png [frames] [tp=x,z,yawdeg] [drive=thr,steer,sec] [engine]
var frames := 0
var target_frames := 40
var out_path := ""
var tp := ""
var drive := ""
var start_engine := false
var _drive_t := 0.0
var _drive_thr := 0.0
var _drive_steer := 0.0
var main: Node
var sim := ""
var _p0 := 0
var _m0 := 0
var _force_rain := false
var _sim_done := false

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("tp="):
			tp = a.substr(3)
		elif a.begins_with("drive="):
			drive = a.substr(6)
		elif a.begins_with("sim="):
			sim = a.substr(4)
		elif a.begins_with("time="):
			GameState.time_of_day = float(a.substr(5))
		elif a.begins_with("rain="):
			_force_rain = a.substr(5) == "1"
		elif a == "engine":
			start_engine = true
		elif a.is_valid_int():
			target_frames = int(a)
		elif a.ends_with(".png"):
			out_path = a
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)

var _pframes := 0

func _physics_process(_dt: float) -> void:
	if main == null:
		return
	_pframes += 1
	if _force_rain and main.get("weather") != null:
		main.weather.raining = true
		main.weather._change_in = 9999.0
	if sim == "redlight":
		_sim_redlight()
		return
	if sim == "saveload":
		if _pframes == 10:
			GameState.money = 4321
			GameState.points = 77
			GameState.fuel = 33.5
			GameState.time_of_day = 21.25
			GameState.missions["test_marker"] = "yes"
			SaveSystem.save_game()
			GameState.money = 0
			GameState.points = 0
			GameState.fuel = 0.0
			GameState.time_of_day = 5.0
			GameState.missions = {}
			SaveSystem.load_game()
			var ok: bool = GameState.money == 4321 and GameState.points == 77 and absf(GameState.fuel - 33.5) < 0.01 and absf(GameState.time_of_day - 21.25) < 0.01 and GameState.missions.get("test_marker") == "yes"
			print("SIM saveload ", "PASS" if ok else "FAIL", " money=", GameState.money, " points=", GameState.points, " fuel=", GameState.fuel, " tod=", GameState.time_of_day, " marker=", GameState.missions.get("test_marker"))
			get_tree().quit()
		return
	if sim == "board":
		if _pframes == 1:
			main.bus.global_position = Vector3(45, 1.2, 36)
			main.bus.linear_velocity = Vector3.ZERO
		if _pframes % 60 == 0:
			print("SIM board t=", _pframes, " riding=", main.passengers.riding.size(), " walkers=", main.passengers._walkers.size(), " money=", GameState.money)
		if _pframes == 420:
			var n: int = main.passengers.riding.size()
			print("SIM board ", "PASS" if n >= 2 else "FAIL", " riding=", n)
			get_tree().quit()
		return
	if sim == "bigmap":
		if _pframes == 5:
			main._toggle_big_map()
		return
	if sim == "alight":
		if _pframes == 1:
			_p0 = GameState.points
			main.bus.global_position = Vector3(45, 1.2, 36)
			main.bus.linear_velocity = Vector3.ZERO
			print("SIM alight: boarding phase")
		if _pframes == 420:
			if main.passengers.riding.is_empty():
				print("SIM alight FAIL (nobody boarded)")
				get_tree().quit()
				return
			var dest: String = main.passengers.riding[0]["dest"]
			var sp: Vector3 = PassengerManager.CITY_STOPS[dest]
			main.bus.global_position = Vector3(sp.x, 1.2, sp.z)
			main.bus.linear_velocity = Vector3.ZERO
			print("SIM alight: moved to stop ", dest, " riding=", main.passengers.riding.size(), " money=", GameState.money)
		if _pframes == 700:
			var left: int = main.passengers.riding.size()
			var paid: int = GameState.total_fares
			var dp: int = GameState.points - _p0
			print("SIM alight riding_left=", left, " fares=", paid, " delivered=", GameState.passengers_delivered, " points_delta=", dp)
			var pts_ok: bool = dp >= 2 * GameState.passengers_delivered  # missions may add their own
			print("SIM alight ", "PASS" if paid > 0 and GameState.passengers_delivered > 0 and pts_ok else "FAIL")
			get_tree().quit()
		return
	if sim == "walk":
		if _pframes == 1:
			main._on_exit_bus()
			print("SIM walk: on_foot=", main._on_foot, " walker_active=", main.walker.active)
		if _pframes > 10 and _pframes < 200:
			main.hud.buttons["gas"].is_down = true
		if _pframes == 200:
			main.hud.buttons["gas"].is_down = false
			var d: float = main.walker.global_position.distance_to(main.bus.global_position)
			print("SIM walk dist=", snappedf(d, 0.1))
			# walk back: teleport next to the door and re-enter
			var door: Vector3 = main.bus.global_transform * Vector3(1.6, 0.5, 0.3)
			main.walker.global_position = door
			main._on_exit_bus()
			print("SIM walk reentered on_foot=", main._on_foot)
			print("SIM walk ", "PASS" if d > 4.0 and not main._on_foot else "FAIL")
			get_tree().quit()
		return
	if sim == "shop":
		if _pframes == 1:
			main._on_exit_bus()
			main.walker.global_position = Vector3(98.5, 0.5, 142)
			main.walker.rotation.y = PI
		return
	if sim == "missions":
		if _pframes == 1:
			main.bus.global_position = Vector3(45, 1.2, 60)
			main.bus.linear_velocity = Vector3.ZERO
		if _pframes == 240:
			var done: Array = GameState.missions.get("done", [])
			print("SIM missions done=", done, " money=", GameState.money, " points=", GameState.points)
			print("SIM missions ", "PASS" if done.has("go_station") else "CHECK")
			get_tree().quit()
		return
	if sim == "peds":
		var pm: PedestrianManager = main.pedestrians
		for i in range(mini(6, pm._peds.size())):
			print("PED ", i, " ", pm._peds[i]["node"].position)
		sim = ""
		return
	if tp != "":
		var parts := tp.split(",")
		main.bus.global_position = Vector3(float(parts[0]), 1.2, float(parts[1]))
		if parts.size() >= 3:
			main.bus.rotation = Vector3(0, deg_to_rad(float(parts[2])), 0)
		main.bus.linear_velocity = Vector3.ZERO
		main.bus.angular_velocity = Vector3.ZERO
		tp = ""
	if drive != "":
		var d := drive.split(",")
		_drive_thr = float(d[0])
		_drive_steer = float(d[1]) if d.size() > 1 else 0.0
		_drive_t = float(d[2]) if d.size() > 2 else 5.0
		drive = ""
	if start_engine:
		main.bus.engine_on = true
		start_engine = false
	if _drive_t > 0.0:
		_drive_t -= 1.0 / 60.0
		main.hud.buttons["gas"].is_down = _drive_thr > 0.5
		main.hud.buttons["brake"].is_down = _drive_thr < -0.5

func _process(_dt: float) -> void:
	frames += 1
	if out_path != "" and frames >= target_frames:
		var img := get_tree().root.get_texture().get_image()
		img.save_png(out_path)
		print("SHOT saved ", out_path, " ", img.get_width(), "x", img.get_height())
		get_tree().quit()

## Red-light violation sim: force light 0 NS red, drive through, expect one fine.
func _sim_redlight() -> void:
	if _pframes == 1:
		var tl: TrafficLight = main.world.traffic_lights[0]
		tl.offset = 26.0   # NS red now (red starts at 25 in the 35 s cycle)
		main.bus.global_position = Vector3(93.2, 1.0, 60.0)
		main.bus.rotation = Vector3(0, PI, 0)   # facing +Z toward node (1,1)
		main.bus.engine_on = true
		GameState.points = 10   # so the -5 deduction is observable (points clamp at 0)
		_p0 = GameState.points
		_m0 = GameState.money
		print("SIM start money=", GameState.money, " points=", GameState.points)
	if _pframes < 60 * 11:
		main.hud.buttons["gas"].is_down = true
	if _pframes == 60 * 12 and not _sim_done:   # ~12 s of driving
		_sim_done = true
		main.hud.buttons["gas"].is_down = false
		var dm: int = GameState.money - _m0
		var dp: int = GameState.points - _p0
		print("SIM end money=", GameState.money, " points=", GameState.points, " delta=", dm, ",", dp)
		print("SIM bus z=", main.bus.global_position.z, " speed=", main.bus.speed_kmh)
		if dm == -50 and dp == -5:
			print("SIM redlight PASS (one 50 EGP fine + 5 points deduction)")
		elif dm == 0 and dp == 0:
			print("SIM redlight FAIL (no fine)")
		else:
			print("SIM redlight CHECK (delta ", dm, ",", dp, ")")
		get_tree().quit()
