class_name CameraRig
extends Node3D
## Four cameras on one rig: 0 inside the bus, 1 behind, 2 close, 3 far.
## Drag on the screen to look around (returns to centre when released).

const MODES := [
	{"name": "داخل المكروباص", "dist": 0.0, "height": 0.0, "fov": 75.0, "look": 0.0},
	{"name": "خلف المكروباص", "dist": 9.5, "height": 3.7, "fov": 65.0, "look": 1.3},
	{"name": "قريبة", "dist": 6.6, "height": 2.5, "fov": 65.0, "look": 1.1},
	{"name": "بعيدة", "dist": 17.0, "height": 7.5, "fov": 60.0, "look": 1.0},
]
const EYE := Vector3(-0.45, 0.78, -0.75)     # driver's eyes, bus-local

var target: Node3D
var mode: int = 1
var camera: Camera3D
var sensitivity: float = 1.0
var _yaw: float = 0.0
var _smooth_pos: Vector3
var _smooth_yaw: float = 0.0
var _drag_yaw: float = 0.0
var _drag_pitch: float = 0.0
var _dragging: bool = false
var _initialised: bool = false

func _ready() -> void:
	camera = Camera3D.new()
	camera.current = true
	camera.near = 0.1
	camera.far = 600.0
	add_child(camera)

func cycle() -> String:
	mode = (mode + 1) % MODES.size()
	_initialised = false
	return MODES[mode]["name"]

func set_mode(m: int) -> void:
	mode = clampi(m, 0, MODES.size() - 1)
	_initialised = false

func add_drag(rel: Vector2) -> void:
	_dragging = true
	_drag_yaw = clampf(_drag_yaw - rel.x * 0.006 * sensitivity, -2.4, 2.4)
	_drag_pitch = clampf(_drag_pitch + rel.y * 0.004 * sensitivity, -0.3, 0.6)

func end_drag() -> void:
	_dragging = false

func _bus_yaw() -> float:
	var f: Vector3 = -target.global_transform.basis.z
	return atan2(-f.x, -f.z)

func _process(dt: float) -> void:
	if target == null:
		return
	if not _dragging:
		_drag_yaw = lerpf(_drag_yaw, 0.0, clampf(dt * 2.5, 0.0, 1.0))
		_drag_pitch = lerpf(_drag_pitch, 0.0, clampf(dt * 2.5, 0.0, 1.0))
	var cfg: Dictionary = MODES[mode]
	camera.fov = lerpf(camera.fov, cfg["fov"], clampf(dt * 4.0, 0.0, 1.0))
	var yaw: float = _bus_yaw()
	if not _initialised:
		_smooth_yaw = yaw
		_smooth_pos = target.global_position
		_initialised = true
	if mode == 0:
		var head_yaw: float = clampf(_drag_yaw, -1.5, 1.5)
		var basis := Basis(Vector3.UP, yaw + head_yaw) * Basis(Vector3.RIGHT, -_drag_pitch * 0.5)
		var origin: Vector3 = target.global_transform * EYE
		camera.global_transform = Transform3D(basis, origin)
		return
	# chase cameras: follow position and heading smoothly (no shake)
	_smooth_yaw = lerp_angle(_smooth_yaw, yaw, clampf(dt * 3.0, 0.0, 1.0))
	_smooth_pos = _smooth_pos.lerp(target.global_position, clampf(dt * 6.0, 0.0, 1.0))
	var ang: float = _smooth_yaw + _drag_yaw
	var back := Vector3(sin(ang), 0.0, cos(ang))     # unit vector pointing behind the bus
	var h: float = float(cfg["height"]) + _drag_pitch * 6.0
	var pos: Vector3 = _smooth_pos + back * float(cfg["dist"]) + Vector3(0, h, 0)
	var look_at_pt: Vector3 = _smooth_pos + Vector3(0, float(cfg["look"]), 0)
	camera.global_position = pos
	camera.look_at(look_at_pt, Vector3.UP)
