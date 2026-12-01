class_name PedestrianManager
extends Node3D
## Simple pedestrians walking the city sidewalks (section 12 ambience).
## Visual-only for now: they stroll back and forth along sidewalk lanes.

const COUNT := 18
const SIDEWALK_OFF := City.ROAD_WIDTH * 0.5 + City.SIDEWALK_W * 0.5

var _rng := RandomNumberGenerator.new()
var _peds: Array = []

func _ready() -> void:
	_rng.seed = 1234
	for i in range(COUNT):
		var p := _make_ped()
		add_child(p)
		var e := {
			"node": p,
			"horizontal": _rng.randf() < 0.5,
			"street": float(_rng.randi_range(0, City.GRID)) * City.BLOCK,
			"side": 1.0 if _rng.randf() < 0.5 else -1.0,
			"pos": _rng.randf_range(6.0, City.BLOCK * City.GRID - 6.0),
			"dir": 1.0 if _rng.randf() < 0.5 else -1.0,
			"speed": _rng.randf_range(0.9, 1.6),
			"phase": _rng.randf() * TAU,
		}
		_peds.append(e)
		_place(e)

func _make_ped() -> Node3D:
	var root := Node3D.new()
	var shirt_colors := [Color(0.75, 0.3, 0.25), Color(0.25, 0.45, 0.75), Color(0.85, 0.75, 0.35), Color(0.4, 0.65, 0.4), Color(0.8, 0.8, 0.8)]
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.16
	cap.height = 0.95
	body.mesh = cap
	body.position.y = 0.65
	var bm := StandardMaterial3D.new()
	bm.albedo_color = shirt_colors[_rng.randi() % shirt_colors.size()]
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

func _place(e: Dictionary) -> void:
	var x: float
	var z: float
	if e["horizontal"]:
		x = e["pos"]
		z = e["street"] + e["side"] * SIDEWALK_OFF
	else:
		x = e["street"] + e["side"] * SIDEWALK_OFF
		z = e["pos"]
	e["node"].position = Vector3(x, 0.03, z)
	e["node"].rotation.y = atan2(e["dir"], 0.0) if e["horizontal"] else (0.0 if e["dir"] > 0.0 else PI)

## Phase 8: quality scaling - extra pedestrians sleep.
func set_max_active(n: int) -> void:
	for i in range(_peds.size()):
		var on: bool = i < n
		_peds[i]["active"] = on
		(_peds[i]["node"] as Node3D).visible = on

func _physics_process(dt: float) -> void:
	for e in _peds:
		if not e.get("active", true):
			continue
		e["pos"] += e["dir"] * e["speed"] * dt
		if e["pos"] < 6.0:
			e["pos"] = 6.0
			e["dir"] = 1.0
		elif e["pos"] > City.BLOCK * City.GRID - 6.0:
			e["pos"] = City.BLOCK * City.GRID - 6.0
			e["dir"] = -1.0
		e["phase"] += dt * e["speed"] * 6.0
		_place(e)
		e["node"].position.y = 0.03 + absf(sin(e["phase"])) * 0.04
