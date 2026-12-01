class_name Weather
extends Node
## Day-night cycle and weather (spec sections 34-35): sun position, sky and
## fog follow the clock; rain comes and goes, wets the road (less grip), and
## shows falling drops around the camera. Time persists in the save.

const DAY_MINUTES := 12.0          # one full game day in real minutes
const RAIN_CHANCE := 0.30
const CHANGE_MIN := 90.0           # seconds between weather rolls (min)
const CHANGE_MAX := 210.0

var city: City
var bus: Microbus

var raining := false
var quality := 1            # 0 low, 1 medium, 2 high (set from settings)
var _rng := RandomNumberGenerator.new()
var _change_in := 120.0
var _rain: CPUParticles3D
var _wet := 0.0

func _ready() -> void:
	_rng.seed = 5150
	_rain = CPUParticles3D.new()
	_rain.amount = 700
	_rain.lifetime = 0.7
	_rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_rain.emission_box_extents = Vector3(16.0, 0.5, 16.0)
	_rain.direction = Vector3(0, -1, 0)
	_rain.initial_velocity_min = 22.0
	_rain.initial_velocity_max = 28.0
	_rain.gravity = Vector3(0, -6, 0)
	_rain.scale_amount_min = 0.5
	_rain.scale_amount_max = 0.9
	_rain.mesh = _drop_mesh()
	_rain.emitting = false
	add_child(_rain)

func _drop_mesh() -> Mesh:
	var c := BoxMesh.new()
	c.size = Vector3(0.05, 0.5, 0.05)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.65, 0.75, 0.9, 0.7)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	c.material = m
	return c

func _physics_process(dt: float) -> void:
	if city == null:
		return
	# clock: 24 game hours in DAY_MINUTES real minutes
	GameState.time_of_day = fmod(GameState.time_of_day + dt * 24.0 / (DAY_MINUTES * 60.0), 24.0)
	var h: float = GameState.time_of_day
	# daylight factor: 0 at midnight, 1 at noon
	var day_f: float = clampf(sin((h - 6.0) / 12.0 * PI), 0.0, 1.0)
	# weather rolls
	_change_in -= dt
	if _change_in <= 0.0:
		_change_in = _rng.randf_range(CHANGE_MIN, CHANGE_MAX)
		var was := raining
		raining = _rng.randf() < RAIN_CHANCE
		if raining != was:
			GameState.message.emit("الجو بيمطر - بالك في السواقة" if raining else "المطر وقف", "warn" if raining else "info")
	# wetness eases toward the weather; the bus feels it in its grip
	_wet = lerpf(_wet, 1.0 if raining else 0.0, clampf(dt * 0.25, 0.0, 1.0))
	if bus != null:
		bus.wetness = _wet
	# rain drops follow the camera area
	if bus != null:
		_rain.global_position = bus.global_position + Vector3(0, 12, 0)
	_rain.emitting = raining
	# sky, sun, fog follow the clock and the weather
	var sky_mat := (city.env.sky as Sky).sky_material as ProceduralSkyMaterial
	var dim: float = 0.55 if raining else 1.0
	var f: float = day_f * dim
	sky_mat.sky_top_color = Color(0.05, 0.08, 0.16).lerp(Color(0.19, 0.46, 0.86), f)
	sky_mat.sky_horizon_color = Color(0.10, 0.12, 0.18).lerp(Color(0.74, 0.85, 0.94), f)
	sky_mat.ground_horizon_color = Color(0.08, 0.09, 0.12).lerp(Color(0.82, 0.84, 0.78), f)
	sky_mat.ground_bottom_color = Color(0.03, 0.04, 0.05).lerp(Color(0.48, 0.52, 0.4), f)
	city.env.ambient_light_energy = lerpf(0.17, 0.62, f)
	city.env.fog_density = lerpf(0.0032, 0.0012, day_f) + (0.0022 if raining else 0.0)
	city.env.fog_light_color = Color(0.25, 0.28, 0.34).lerp(Color(0.78, 0.84, 0.9), f)
	# sun tracks the hour (rises 6, sets 18); weak at night
	var elev: float = sin((h - 6.0) / 12.0 * PI) * 70.0
	city.sun.rotation_degrees = Vector3(-maxf(elev, 4.0), 35.0, 0.0)
	city.sun.light_energy = lerpf(0.06, 1.05, f)
	city.sun.shadow_enabled = day_f > 0.05 and quality > 0
	_rain.amount = [250, 450, 700][clampi(quality, 0, 2)]

## Short HUD text: clock + weather.
func hud_text() -> String:
	var h: int = int(GameState.time_of_day)
	var m: int = int(fmod(GameState.time_of_day, 1.0) * 60.0)
	var word := "مطر" if raining else ("نهار" if h >= 6 and h < 18 else "ليل")
	return "%s • %02d:%02d" % [word, h, m]
