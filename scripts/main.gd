extends Node
## Wires the game together: world, bus, camera, audio, HUD, save, rules.

const WORLD_LIMIT := 1300.0
const SAFE_METRES_PER_REWARD := 200.0
const SAFE_REWARD_POINTS := 1
const SAFE_REWARD_MONEY := 5

var world: TestTrack
var bus: Microbus
var rig: CameraRig
var audio: Node
var hud: Hud
var _settings_ui: Control
var _station_ui: Control
var _safe_acc: float = 0.0
var _rewards_given: int = 0
var _since_crash: float = 99.0
var _in_station: bool = false

func _ready() -> void:
	SaveSystem.load_game()
	world = TestTrack.new()
	add_child(world)
	bus = Microbus.new()
	bus.name = "Microbus"
	add_child(bus)
	audio = preload("res://scripts/audio/engine_audio.gd").new()
	add_child(audio)
	bus.audio = audio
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
	hud.map_pressed.connect(func():
		hud.map_large = not hud.map_large
		hud.layout())
	hud.ind_left_pressed.connect(func(): bus.set_indicator(-1))
	hud.ind_right_pressed.connect(func(): bus.set_indicator(1))
	hud.gear_up_pressed.connect(bus.shift_up)
	hud.gear_down_pressed.connect(bus.shift_down)
	hud.trans_pressed.connect(bus.toggle_transmission)
	hud.menu_pressed.connect(_open_settings)
	hud.refuel_pressed.connect(_open_station)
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
	bus.input_steer = clampf(steer, -1.0, 1.0)
	bus.input_throttle = throttle
	bus.input_brake = brake
	bus.input_handbrake = hb
	# safe-driving reward (phase 1 prototype: real trips and fares arrive in phase 3)
	var metres: float = bus.take_distance()
	if bus.engine_on and _since_crash > 20.0 and bus.speed_kmh > 5.0:
		_safe_acc += metres
		GameState.total_distance_m += metres
		if _safe_acc >= SAFE_METRES_PER_REWARD:
			_safe_acc -= SAFE_METRES_PER_REWARD
			_rewards_given += 1
			GameState.points += SAFE_REWARD_POINTS
			GameState.money += SAFE_REWARD_MONEY
			GameState.stats_changed.emit()
			if _rewards_given % 5 == 0:
				hud.toast("قيادة آمنة: +%d نقاط و +%d ج" % [SAFE_REWARD_POINTS * 5, SAFE_REWARD_MONEY * 5], "good")
	# out of bounds / fell through: put the bus back on the road
	var p: Vector3 = bus.global_position
	if Vector2(p.x, p.z).length() > WORLD_LIMIT or p.y < -8.0:
		bus.linear_velocity = Vector3.ZERO
		bus.angular_velocity = Vector3.ZERO
		bus.global_transform = world.spawn_transform
		hud.toast("رجعناك للطريق", "warn")

func _process(_dt: float) -> void:
	var near_station: bool = world.station_area.overlaps_body(bus) and bus.speed_kmh < 3.0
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
