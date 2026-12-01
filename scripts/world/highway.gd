class_name Highway
extends Node3D
## A straight two-lane intercity road between two points (spec section 3).
## Asphalt strip, centre dashes, edge lines, lamps and desert shoulders.

const WIDTH := 12.0

var from_pos := Vector3.ZERO
var to_pos := Vector3.ZERO

func setup(a: Vector3, b: Vector3) -> void:
	from_pos = a
	to_pos = b
	var dir: Vector3 = (b - a)
	dir.y = 0.0
	var length: float = dir.length()
	dir = dir.normalized()
	var yaw: float = atan2(-dir.x, -dir.z)
	var mid: Vector3 = (a + b) * 0.5
	# asphalt (starts and ends a little short of the stations so yards stay clean)
	var asphalt := MicrobusBuilder.mat(Color(0.17, 0.17, 0.18), 0.9)
	_road_box(length - 40.0, WIDTH, mid, yaw, asphalt, -0.06)
	# edge lines
	var white := MicrobusBuilder.mat(Color(0.9, 0.9, 0.9), 0.6)
	var right: Vector3 = dir.cross(Vector3.UP)
	for s in [-1.0, 1.0]:
		var emid: Vector3 = mid + right * s * (WIDTH * 0.5 - 0.5)
		_mesh_strip(length - 40.0, 0.25, emid + Vector3(0, 0.12, 0), yaw, white)
	# centre dashes every 8 m
	var dash_count: int = int((length - 50.0) / 8.0)
	for i in range(dash_count):
		var t: float = 25.0 + float(i) * 8.0
		if fmod(float(i), 2.0) < 1.0:
			var p: Vector3 = a + dir * t + Vector3(0, 0.12, 0)
			_mesh_strip(3.0, 0.25, p, yaw, white)
	# lamps every 150 m, alternating sides
	var lamp_count: int = int(length / 150.0)
	for i in range(lamp_count):
		var t: float = 75.0 + float(i) * 150.0
		var side: float = 1.0 if i % 2 == 0 else -1.0
		_lamp(a + dir * t + right * side * (WIDTH * 0.5 + 1.2))

func _road_box(length: float, width: float, mid: Vector3, yaw: float, mat: Material, y: float) -> void:
	var b := StaticBody3D.new()
	b.position = Vector3(mid.x, y, mid.z)
	b.rotation.y = yaw
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(width, 0.3, length)
	mi.mesh = bm
	mi.material_override = mat
	b.add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(width, 0.3, length)
	cs.shape = bs
	b.add_child(cs)
	b.add_to_group("road")
	add_child(b)

func _mesh_strip(length: float, width: float, pos: Vector3, yaw: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(width, 0.02, length)
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation.y = yaw
	add_child(mi)

func _lamp(p: Vector3) -> void:
	var pole := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.08
	cyl.bottom_radius = 0.12
	cyl.height = 7.0
	pole.mesh = cyl
	pole.position = p + Vector3(0, 3.5, 0)
	pole.material_override = MicrobusBuilder.mat(Color(0.5, 0.5, 0.55), 0.8)
	add_child(pole)
	var head := MeshInstance3D.new()
	var hb := BoxMesh.new()
	hb.size = Vector3(0.3, 0.15, 1.2)
	head.mesh = hb
	head.position = p + Vector3(0, 7.0, 0)
	head.material_override = MicrobusBuilder.mat(Color(0.95, 0.95, 0.85), 0.4)
	add_child(head)
