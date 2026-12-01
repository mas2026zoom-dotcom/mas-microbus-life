class_name TrafficLight
extends Node3D
## Traffic light at an intersection (section 11): green 20 s, yellow 5 s,
## red 10 s per direction. Two directions (NS / EW) run the same cycle offset
## by half a cycle, and each light has its own offset so intersections are
## not synchronised (تقليل ازدحام المرور).

const GREEN_S := 20.0
const YELLOW_S := 5.0
const RED_S := 10.0
const CYCLE := GREEN_S + YELLOW_S + RED_S

var offset: float = 0.0
var _t: float = 0.0
var _lamps := {}                 # "ns_r","ns_y","ns_g","ew_r","ew_y","ew_g" -> MeshInstance3D
var _mats := {}

## axis: 0 = traffic moving along Z (NS), 1 = along X (EW)
func state_for(axis: int) -> String:
	var t: float = fmod(_t + offset + (CYCLE * 0.5 if axis == 1 else 0.0), CYCLE)
	if t < GREEN_S:
		return "green"
	if t < GREEN_S + YELLOW_S:
		return "yellow"
	return "red"

## Seconds until the given direction's light turns green (0 when not red).
func red_countdown(axis: int) -> float:
	if state_for(axis) != "red":
		return 0.0
	var t: float = fmod(_t + offset + (CYCLE * 0.5 if axis == 1 else 0.0), CYCLE)
	return CYCLE - t

## Stop lines: for each axis, the world position + facing of the line a
## driver must not cross on red. facing points along allowed travel.
func stop_lines() -> Array:
	var out: Array = []
	var half := 8.0   # distance from intersection centre to the stop line
	var lat := 3.2    # right-hand lane offset
	# axis 0: along Z; two approach directions (+Z and -Z)
	out.append({"pos": global_position + Vector3(lat, 0, -half), "dir": Vector3(0, 0, 1), "axis": 0})
	out.append({"pos": global_position + Vector3(-lat, 0, half), "dir": Vector3(0, 0, -1), "axis": 0})
	# axis 1: along X
	out.append({"pos": global_position + Vector3(-half, 0, lat), "dir": Vector3(1, 0, 0), "axis": 1})
	out.append({"pos": global_position + Vector3(half, 0, -lat), "dir": Vector3(-1, 0, 0), "axis": 1})
	return out

func _ready() -> void:
	var grey := MicrobusBuilder.mat(Color(0.25, 0.25, 0.28), 0.7)
	_mats = {
		"red_on": MicrobusBuilder.mat(Color(1.0, 0.1, 0.1), 0.5, 2.5),
		"red_off": MicrobusBuilder.mat(Color(0.25, 0.05, 0.05), 0.9),
		"yel_on": MicrobusBuilder.mat(Color(1.0, 0.8, 0.05), 0.5, 2.5),
		"yel_off": MicrobusBuilder.mat(Color(0.28, 0.22, 0.04), 0.9),
		"grn_on": MicrobusBuilder.mat(Color(0.1, 0.9, 0.2), 0.5, 2.5),
		"grn_off": MicrobusBuilder.mat(Color(0.04, 0.22, 0.07), 0.9),
	}
	# one pole with two signal heads (one per axis) at each corner pair
	for corner in [[7.6, 7.6], [-7.6, -7.6]]:
		var pole := StaticBody3D.new()
		pole.add_to_group("obstacle")
		pole.position = Vector3(corner[0], 0, corner[1])
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.12
		cyl.height = 5.4
		cs.shape = cyl
		cs.position = Vector3(0, 2.7, 0)
		pole.add_child(cs)
		var pm := MeshInstance3D.new()
		var cpm := CylinderMesh.new()
		cpm.top_radius = 0.08
		cpm.bottom_radius = 0.12
		cpm.height = 5.4
		cpm.radial_segments = 6
		pm.mesh = cpm
		pm.material_override = grey
		pm.position = Vector3(0, 2.7, 0)
		pole.add_child(pm)
		add_child(pole)
	# heads: box + 3 lamps per axis at two corners
	_make_head(Vector3(7.6, 4.6, 7.6), "ns")
	_make_head(Vector3(-7.6, 4.6, -7.6), "ns")
	_make_head(Vector3(7.6, 4.6, -7.6), "ew")
	_make_head(Vector3(-7.6, 4.6, 7.6), "ew")

func _make_head(pos: Vector3, axis_name: String) -> void:
	var box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.7, 2.0, 0.5)
	box.mesh = bm
	box.material_override = MicrobusBuilder.mat(Color(0.12, 0.12, 0.12), 0.9)
	box.position = pos
	add_child(box)
	var colors := ["red", "yel", "grn"]
	for k in range(3):
		for face in [-1.0, 1.0]:
			var lamp := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.2
			sm.height = 0.4
			lamp.mesh = sm
			var lp: Vector3 = pos + Vector3(0, 0.6 - float(k) * 0.6, 0.0)
			if axis_name == "ns":
				lp.z += 0.26 * face
			else:
				lp.x += 0.26 * face
			lamp.position = lp
			add_child(lamp)
			_lamps[axis_name + "_" + colors[k]] = _lamps.get(axis_name + "_" + colors[k], [])
			_lamps[axis_name + "_" + colors[k]].append(lamp)

func _process(dt: float) -> void:
	_t += dt
	_apply("ns", state_for(0))
	_apply("ew", state_for(1))

func _apply(axis_name: String, state: String) -> void:
	for color in ["red", "yel", "grn"]:
		var key: String = axis_name + "_" + color
		var want: String = ""
		if color == "red" and state == "red":
			want = "red_on"
		elif color == "yel" and state == "yellow":
			want = "yel_on"
		elif color == "grn" and state == "green":
			want = "grn_on"
		else:
			want = color + "_off"
		for lamp in _lamps.get(key, []):
			lamp.material_override = _mats[want]
