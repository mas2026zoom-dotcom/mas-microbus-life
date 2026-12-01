class_name Microbus
extends VehicleBody3D
## The player's microbus: engine on/off, fuel, gearbox, brakes, handbrake,
## steering, lights, indicators, door, horn and collision detection.
## Input arrives through the public input_* fields (touch HUD or keyboard).

signal crashed(impact_kmh: float, other: Node)
signal engine_changed(on: bool)
signal notice(text: String, kind: String)

const MASS := 1900.0
const BASE_FORCE := 900.0          # per driven wheel, multiplied by gear ratio
const MAX_STEER := 0.40
const BRAKE_FORCE := 52.0
const HANDBRAKE_FORCE := 60.0
const DRAG := 0.9

# --- controls written from outside ---
var input_steer: float = 0.0       # -1 left .. +1 right
var input_throttle: float = 0.0
var input_brake: float = 0.0
var input_handbrake: bool = false
var use_keyboard: bool = false

# --- state ---
var engine_on: bool = false
var lights_on: bool = false
var indicator: int = 0             # -1 left, 0 off, +1 right
var door_open: bool = false
var horn_on: bool = false
var passengers: int = 0
var rpm: float = 800.0
var speed_kmh: float = 0.0
var forward_kmh: float = 0.0
var braking_now: bool = false
var wetness: float = 0.0           # 0 dry .. 1 heavy rain (used by the weather phase)

var gearbox := Gearbox.new()
var fuel := FuelSystem.new()
var audio: Node = null

var _wheels: Array = []
var _refs: Dictionary = {}
var _steer: float = 0.0
var _prev_velocity: Vector3 = Vector3.ZERO
var _crash_cooldown: float = 0.0
var _blink_t: float = 0.0
var _blink_on: bool = false
var _reverse_hold: float = 0.0
var _door_tween: Tween
var _distance_acc: float = 0.0
var _last_pos: Vector3 = Vector3.ZERO

func _ready() -> void:
	add_to_group("player_vehicle")
	mass = MASS
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, -0.35, 0.1)
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp = 0.6
	contact_monitor = true
	max_contacts_reported = 6
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.9, 1.9, 6.2)
	cs.shape = bs
	cs.position = Vector3(0, 0.45, -0.1)
	add_child(cs)
	_refs = MicrobusBuilder.build(self)
	_wheels = MicrobusBuilder.build_wheels(self)
	body_entered.connect(_on_body_entered)
	gearbox.automatic = GameState.settings.get("transmission", "auto") == "auto"
	_last_pos = global_position

# ---------------------------------------------------------------- engine
func start_engine() -> bool:
	if engine_on:
		return true
	if fuel.is_empty():
		notice.emit("مفيش بنزين", "bad")
		return false
	engine_on = true
	rpm = 1100.0
	if audio:
		audio.play_fx("start")
	engine_changed.emit(true)
	notice.emit("المحرك شغال", "info")
	return true

func stop_engine(stalled: bool = false) -> void:
	if not engine_on:
		return
	engine_on = false
	engine_changed.emit(false)
	notice.emit("المحرك اتخنق" if stalled else "المحرك اتطفى", "warn" if stalled else "info")

func toggle_engine() -> void:
	if engine_on:
		stop_engine()
	else:
		start_engine()

# ---------------------------------------------------------------- toggles
func toggle_lights() -> void:
	lights_on = not lights_on
	for s in _refs.get("spots", []):
		(s as SpotLight3D).visible = lights_on
	notice.emit("الكشافات شغالة" if lights_on else "الكشافات مطفية", "info")

func set_indicator(side: int) -> void:
	indicator = 0 if indicator == side else side
	notice.emit(("إشارة شمال" if side < 0 else "إشارة يمين") if indicator != 0 else "الإشارة اتقفلت", "info")

func toggle_door() -> void:
	if not door_open and speed_kmh > 3.0:
		notice.emit("وقف العربية الأول", "warn")
		return
	door_open = not door_open
	if audio:
		audio.play_fx("door")
	var door: Node3D = _refs.get("door")
	if door:
		if _door_tween:
			_door_tween.kill()
		_door_tween = create_tween()
		_door_tween.tween_property(door, "position:z", 1.1 if door_open else 0.0, 0.7)
	notice.emit("الباب اتفتح" if door_open else "الباب اتقفل", "info")

func set_horn(on: bool) -> void:
	horn_on = on
	if audio:
		audio.set_horn(on)

func shift_up() -> void:
	var r: String = gearbox.shift_up(forward_kmh)
	if r != "":
		notice.emit(r, "warn")
	elif audio:
		audio.play_fx("tick")

func shift_down() -> void:
	var r: String = gearbox.shift_down(forward_kmh)
	if r != "":
		notice.emit(r, "warn")
	elif audio:
		audio.play_fx("tick")

func toggle_transmission() -> void:
	gearbox.automatic = not gearbox.automatic
	if not gearbox.automatic:
		gearbox.gear = gearbox.band_for_speed(forward_kmh)
	GameState.settings["transmission"] = "auto" if gearbox.automatic else "manual"
	notice.emit("هيدروماتيك" if gearbox.automatic else "منوال", "info")

func max_speed_kmh() -> float:
	return Economy.max_speed_kmh(GameState.upgrades)

# ---------------------------------------------------------------- physics
func _read_keyboard() -> void:
	if not use_keyboard:
		return
	if Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A):
		input_steer = -1.0
	elif Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D):
		input_steer = 1.0
	elif input_steer != 0.0 and absf(input_steer) == 1.0:
		input_steer = 0.0
	if Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W):
		input_throttle = 1.0
	if Input.is_physical_key_pressed(KEY_DOWN) or Input.is_physical_key_pressed(KEY_S):
		input_brake = 1.0

func _physics_process(dt: float) -> void:
	_read_keyboard()
	var fwd: Vector3 = -global_transform.basis.z
	forward_kmh = linear_velocity.dot(fwd) * 3.6
	speed_kmh = absf(forward_kmh)
	_crash_cooldown = maxf(_crash_cooldown - dt, 0.0)

	# --- reverse: hold the brake at a standstill to engage it; in reverse the
	# brake pedal drives backwards and the gas pedal brakes / returns to forward.
	var gas_in: float = clampf(input_throttle, 0.0, 1.0)
	var pedal_in: float = clampf(input_brake, 0.0, 1.0)
	if engine_on:
		if gearbox.reverse:
			if gas_in > 0.1 and forward_kmh > -2.0:
				gearbox.reverse = false
				gearbox.gear = 1
				notice.emit("غيار الأمام", "info")
		elif pedal_in > 0.1 and speed_kmh < 1.5 and gas_in < 0.1:
			_reverse_hold += dt
			if _reverse_hold > 0.45:
				gearbox.reverse = true
				_reverse_hold = 0.0
				notice.emit("غيار الرجوع", "info")
		else:
			_reverse_hold = 0.0
	else:
		_reverse_hold = 0.0
	var throttle: float = pedal_in if gearbox.reverse else gas_in
	var brake_in: float = gas_in if gearbox.reverse else pedal_in

	gearbox.update(forward_kmh, dt)

	# --- stall rules ---
	if engine_on and gearbox.would_stall(speed_kmh, throttle):
		stop_engine(true)
	if engine_on and fuel.is_empty():
		stop_engine()
		notice.emit("البنزين خلص", "bad")
	if engine_on and door_open and speed_kmh > 8.0:
		toggle_door_force_close()

	# --- fuel ---
	var burned: float = fuel.burn(dt, speed_kmh, throttle, passengers, engine_on)
	if burned > 0.0 and fuel.is_low() and not _low_warned:
		_low_warned = true
		notice.emit("البنزين قليل", "warn")
	if not fuel.is_low():
		_low_warned = false

	# --- drive force ---
	var force: float = 0.0
	var top: float = max_speed_kmh()
	if engine_on:
		var power: float = Economy.engine_power(GameState.upgrades)
		var ratio: float = Gearbox.RATIOS[gearbox.gear - 1]
		if gearbox.reverse:
			ratio = 2.6
			top = 20.0
		var fade: float = clampf((top - speed_kmh) / (top * 0.12), 0.0, 1.0)
		if gearbox.reverse:
			fade = clampf((top - speed_kmh) / 6.0, 0.0, 1.0)
		var fm: float = gearbox.match_factor(speed_kmh)
		var drive: float = throttle * BASE_FORCE * ratio * power * fm * fade
		force = drive if gearbox.reverse else -drive   # Godot's VehicleBody3D pushes toward +Z for a positive force
		# gentle traction loss on a wet road
		force *= 1.0 - 0.25 * wetness
	rpm = gearbox.engine_rpm(speed_kmh, throttle, rpm, dt) if engine_on else lerpf(rpm, 0.0, dt * 3.0)

	# --- brakes ---
	var brake_force: float = 0.0
	braking_now = false
	if brake_in > 0.1 and not (gearbox.reverse and speed_kmh < 2.0):
		brake_force = brake_in * BRAKE_FORCE * (1.0 - 0.35 * wetness)
		braking_now = speed_kmh > 1.0
	elif not engine_on:
		brake_force = 2.0            # friction slows the bus when the engine is off
	elif throttle < 0.05:
		brake_force = 1.6            # engine braking / rolling resistance
	var rear_extra: float = HANDBRAKE_FORCE if input_handbrake else 0.0
	if input_handbrake:
		braking_now = braking_now or speed_kmh > 2.0

	# --- steering: less lock at speed, smoothed ---
	var lock: float = MAX_STEER * lerpf(1.0, 0.1, clampf(speed_kmh / 100.0, 0.0, 1.0))
	_steer = move_toward(_steer, input_steer * lock, dt * (1.6 + 1.2 * (1.0 - clampf(speed_kmh / 80.0, 0.0, 1.0))))

	for i in range(_wheels.size()):
		var w: VehicleWheel3D = _wheels[i]
		var front: bool = i < 2
		w.steering = -_steer if front else 0.0
		w.engine_force = 0.0 if front else force
		w.brake = brake_force * (1.15 if front else 0.85) + (0.0 if front else rear_extra)
		var slip: float = 3.2 * (1.0 - 0.3 * wetness)
		if not front and input_handbrake and speed_kmh > 5.0:
			slip = 1.5
		w.wheel_friction_slip = slip

	# --- quadratic air drag keeps the top speed honest ---
	var v: Vector3 = linear_velocity
	if v.length() > 0.5:
		apply_central_force(-v * v.length() * drag_k)

	# --- visuals ---
	var sw: Node3D = _refs.get("steering_wheel")
	if sw:
		sw.rotation.z = -_steer * 2.6
	_update_lights(dt)
	if audio:
		audio.rpm = rpm
		audio.throttle = throttle
		audio.running = engine_on
		var sq: float = 0.0
		if braking_now and speed_kmh > 12.0:
			sq = clampf((speed_kmh - 12.0) / 60.0, 0.0, 1.0) * maxf(brake_in, 0.6 if input_handbrake else 0.0)
		audio.set_squeal(sq)

	# --- bookkeeping: distance + crash velocity memory ---
	_distance_acc += (global_position - _last_pos).length()
	_last_pos = global_position
	_prev_velocity = linear_velocity

var _low_warned: bool = false
var drag_k: float = DRAG

func toggle_door_force_close() -> void:
	door_open = false
	var door: Node3D = _refs.get("door")
	if door:
		door.position.z = 0.0
	notice.emit("الباب اتقفل لوحده", "warn")

## Metres driven since the last call (used for the safe-driving reward).
func take_distance() -> float:
	var d: float = _distance_acc
	_distance_acc = 0.0
	return d

func _update_lights(dt: float) -> void:
	_blink_t += dt
	if _blink_t >= 0.45:
		_blink_t = 0.0
		_blink_on = not _blink_on
		if indicator != 0 and audio and _blink_on:
			audio.play_fx("tick")
	var on_col := Color(1.0, 0.65, 0.05)
	var off_col := Color(0.35, 0.2, 0.0)
	var l: StandardMaterial3D = _refs.get("ind_l_mat")
	var r: StandardMaterial3D = _refs.get("ind_r_mat")
	if l:
		var lit: bool = indicator == -1 and _blink_on
		l.albedo_color = on_col if lit else off_col
		l.emission = on_col if lit else off_col
		l.emission_energy_multiplier = 2.5 if lit else 0.2
	if r:
		var lit2: bool = indicator == 1 and _blink_on
		r.albedo_color = on_col if lit2 else off_col
		r.emission = on_col if lit2 else off_col
		r.emission_energy_multiplier = 2.5 if lit2 else 0.2
	var tail: StandardMaterial3D = _refs.get("tail_mat")
	if tail:
		var bright: bool = braking_now or input_brake > 0.1
		tail.albedo_color = Color(1.0, 0.05, 0.05) if bright else Color(0.55, 0.0, 0.0)
		tail.emission = tail.albedo_color
		tail.emission_energy_multiplier = 2.5 if bright else (0.9 if lights_on else 0.3)

func _on_body_entered(other: Node) -> void:
	if other.is_in_group("ground") or other.is_in_group("road"):
		return
	if _crash_cooldown > 0.0:
		return
	var impact: float = (_prev_velocity - linear_velocity).length() * 3.6
	if impact < 8.0:
		return
	_crash_cooldown = 2.5       # one incident is charged only once
	if audio:
		audio.play_fx("crash")
	crashed.emit(impact, other)
