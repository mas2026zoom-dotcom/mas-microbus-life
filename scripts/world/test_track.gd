class_name TestTrack
extends Node3D
## Phase 1 driving ground ("حقل التجارب"): an octagonal ring road with lane
## markings, speed bumps, a cone slalom, barriers, roadside buildings, palms,
## lamp posts, farmland and a fuel station. It exists to test the driving
## model. The real Damanhur city replaces it in phase 2.

const RADIUS := 420.0
const ROAD_WIDTH := 14.0
const SIDES := 8

var spawn_transform: Transform3D
var station_area: Area3D
var station_center: Vector3
var sun: DirectionalLight3D
var env: Environment
var _rng := RandomNumberGenerator.new()
var _wall_materials: Array = []

func _ready() -> void:
	_rng.seed = 2026
	_build_environment()
	_build_ground()
	_build_roads()
	_build_buildings()
	_build_trees_and_lamps()
	_build_obstacles()
	_build_fuel_station()
	_build_farmland()

func vertex(k: int) -> Vector3:
	var a: float = TAU * float(k % SIDES) / SIDES
	return Vector3(cos(a) * RADIUS, 0.0, sin(a) * RADIUS)

# ------------------------------------------------------------ helpers
func _solid(size: Vector3, pos: Vector3, m: Material, yaw: float = 0.0, group: String = "obstacle", visible_range: float = 0.0) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.position = pos
	sb.rotation.y = yaw
	sb.add_to_group(group)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	if visible_range > 0.0:
		mi.visibility_range_end = visible_range
		mi.visibility_range_end_margin = 20.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	sb.add_child(mi)
	add_child(sb)
	return sb

func _mesh_only(mesh: Mesh, pos: Vector3, m: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

func _wall_texture() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	img.fill(Color(1, 1, 1))
	# window (dark glass) and a balcony slab line, repeated every 3.2 m by triplanar mapping
	for y in range(14, 46):
		for x in range(18, 46):
			img.set_pixel(x, y, Color(0.16, 0.22, 0.3))
	for x in range(10, 54):
		img.set_pixel(x, 48, Color(0.62, 0.62, 0.62))
		img.set_pixel(x, 49, Color(0.62, 0.62, 0.62))
		img.set_pixel(x, 50, Color(0.55, 0.55, 0.55))
	for y in range(0, 64):
		img.set_pixel(0, y, Color(0.85, 0.85, 0.85))
	return ImageTexture.create_from_image(img)

# ------------------------------------------------------------ environment
func _build_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.32, 0.55, 0.85)
	sky_mat.sky_horizon_color = Color(0.78, 0.86, 0.93)
	sky_mat.ground_horizon_color = Color(0.78, 0.82, 0.8)
	sky_mat.ground_bottom_color = Color(0.45, 0.5, 0.42)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.78, 0.84, 0.9)
	env.fog_density = 0.0012
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, 35.0, 0.0)
	sun.light_energy = 0.95
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 110.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)

func _build_ground() -> void:
	var m := MicrobusBuilder.mat(Color(0.3, 0.33, 0.19), 1.0)
	var g := _solid(Vector3(4000, 2, 4000), Vector3(0, -1.03, 0), m, 0.0, "ground")
	var pm: PhysicsMaterial = PhysicsMaterial.new()
	pm.friction = 1.0
	g.physics_material_override = pm

func _build_farmland() -> void:
	var greens := [Color(0.25, 0.5, 0.2), Color(0.35, 0.55, 0.22), Color(0.6, 0.55, 0.28), Color(0.2, 0.42, 0.18)]
	for i in range(40):
		var ang: float = _rng.randf() * TAU
		var r: float = _rng.randf_range(40.0, 330.0) if i % 2 == 0 else _rng.randf_range(480.0, 900.0)
		var size := Vector3(_rng.randf_range(40.0, 110.0), 0.02, _rng.randf_range(40.0, 110.0))
		var pos := Vector3(cos(ang) * r, -0.015, sin(ang) * r)
		var bm := BoxMesh.new()
		bm.size = size
		_mesh_only(bm, pos, MicrobusBuilder.mat(greens[i % greens.size()], 1.0), Vector3(0, _rng.randf() * PI, 0))

# ------------------------------------------------------------ roads
func _build_roads() -> void:
	var asphalt := MicrobusBuilder.mat(Color(0.2, 0.2, 0.22), 0.95)
	var white := MicrobusBuilder.mat(Color(0.92, 0.92, 0.9), 0.8)
	var dash_mesh := BoxMesh.new()
	dash_mesh.size = Vector3(0.25, 0.01, 3.0)
	var dashes: Array = []
	for k in range(SIDES):
		var v0: Vector3 = vertex(k)
		var v1: Vector3 = vertex(k + 1)
		var mid: Vector3 = (v0 + v1) * 0.5
		var d: Vector3 = (v1 - v0).normalized()
		var length: float = v0.distance_to(v1)
		var yaw: float = atan2(-d.x, -d.z)
		_solid(Vector3(ROAD_WIDTH, 0.5, length + ROAD_WIDTH), mid + Vector3(0, -0.23, 0), asphalt, yaw, "road")
		# solid edge lines
		var right: Vector3 = d.cross(Vector3.UP)
		for side in [-1.0, 1.0]:
			var em := BoxMesh.new()
			em.size = Vector3(0.22, 0.01, length)
			_mesh_only(em, mid + right * side * (ROAD_WIDTH * 0.5 - 0.6) + Vector3(0, 0.032, 0), white, Vector3(0, yaw, 0))
		# dashed centre line
		var n: int = int(length / 9.0)
		for i in range(n):
			var p: Vector3 = v0 + d * (4.0 + float(i) * 9.0)
			dashes.append(Transform3D(Basis(Vector3.UP, yaw), p + Vector3(0, 0.032, 0)))
		# corner discs fill the wedge where segments meet
		var disc := CylinderMesh.new()
		disc.top_radius = ROAD_WIDTH * 0.5
		disc.bottom_radius = ROAD_WIDTH * 0.5
		disc.height = 0.5
		var db := StaticBody3D.new()
		db.add_to_group("road")
		db.position = v0 + Vector3(0, -0.2, 0)
		var dc := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = ROAD_WIDTH * 0.5
		cyl.height = 0.5
		dc.shape = cyl
		db.add_child(dc)
		var dmi := MeshInstance3D.new()
		dmi.mesh = disc
		dmi.material_override = asphalt
		dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		db.add_child(dmi)
		add_child(db)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = dash_mesh
	mm.instance_count = dashes.size()
	for i in range(dashes.size()):
		mm.set_instance_transform(i, dashes[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = white
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	# spawn in the right-hand lane of segment 0, facing along it
	var s0: Vector3 = vertex(0)
	var s1: Vector3 = vertex(1)
	var d0: Vector3 = (s1 - s0).normalized()
	var p0: Vector3 = s0 + d0 * 60.0 + d0.cross(Vector3.UP) * 3.2
	spawn_transform = Transform3D(Basis(Vector3.UP, atan2(-d0.x, -d0.z)), p0 + Vector3(0, 1.0, 0))

# ------------------------------------------------------------ buildings
func _build_buildings() -> void:
	var tex: ImageTexture = _wall_texture()
	var tints := [Color(0.93, 0.86, 0.7), Color(0.88, 0.7, 0.55), Color(0.95, 0.8, 0.8), Color(0.75, 0.85, 0.9), Color(0.9, 0.9, 0.82), Color(0.82, 0.66, 0.5), Color(0.7, 0.78, 0.62)]
	for c in tints:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.albedo_texture = tex
		m.uv1_triplanar = true
		m.uv1_scale = Vector3(0.3125, 0.3125, 0.3125)
		m.roughness = 0.95
		_wall_materials.append(m)
	for k in range(SIDES):
		var v0: Vector3 = vertex(k)
		var v1: Vector3 = vertex(k + 1)
		var d: Vector3 = (v1 - v0).normalized()
		var right: Vector3 = d.cross(Vector3.UP)
		var length: float = v0.distance_to(v1)
		var yaw: float = atan2(-d.x, -d.z)
		var t: float = 24.0
		while t < length - 24.0:
			for side in [-1.0, 1.0]:
				# keep the fuel station pad clear (segment 0, outer side)
				if k == 0 and side == 1.0 and t > 40.0 and t < 120.0:
					continue
				if side == -1.0 and _rng.randf() < 0.35:
					continue
				var w: float = _rng.randf_range(12.0, 20.0)
				var dep: float = _rng.randf_range(12.0, 18.0)
				var h: float = _rng.randf_range(9.0, 27.0)
				var off: float = ROAD_WIDTH * 0.5 + 9.0 + dep * 0.5 + _rng.randf_range(0.0, 5.0)
				var pos: Vector3 = v0 + d * t + right * side * off + Vector3(0, h * 0.5, 0)
				var mat: StandardMaterial3D = _wall_materials[_rng.randi() % _wall_materials.size()]
				_solid(Vector3(w, h, dep), pos, mat, yaw, "obstacle", 320.0)
			t += _rng.randf_range(26.0, 36.0)

# ------------------------------------------------------------ trees and lamps
func _build_trees_and_lamps() -> void:
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.22
	trunk_mesh.bottom_radius = 0.32
	trunk_mesh.height = 7.0
	trunk_mesh.radial_segments = 6
	var leaf_mesh := BoxMesh.new()
	leaf_mesh.size = Vector3(0.5, 0.12, 4.2)
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.08
	pole_mesh.bottom_radius = 0.12
	pole_mesh.height = 8.0
	pole_mesh.radial_segments = 6
	var trunks: Array = []
	var leaves: Array = []
	var poles: Array = []
	var body := StaticBody3D.new()
	body.add_to_group("obstacle")
	add_child(body)
	for k in range(SIDES):
		var v0: Vector3 = vertex(k)
		var v1: Vector3 = vertex(k + 1)
		var d: Vector3 = (v1 - v0).normalized()
		var right: Vector3 = d.cross(Vector3.UP)
		var length: float = v0.distance_to(v1)
		var t: float = 12.0
		while t < length - 12.0:
			var side: float = 1.0 if _rng.randf() < 0.5 else -1.0
			var p: Vector3 = v0 + d * t + right * side * (ROAD_WIDTH * 0.5 + 3.0)
			trunks.append(Transform3D(Basis(), p + Vector3(0, 3.5, 0)))
			for i in range(6):
				var b := Basis(Vector3.UP, TAU * float(i) / 6.0) * Basis(Vector3.RIGHT, deg_to_rad(18.0))
				leaves.append(Transform3D(b, p + Vector3(0, 7.0, 0) + b * Vector3(0, 0, -2.0)))
			var cs := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			cyl.radius = 0.3
			cyl.height = 7.0
			cs.shape = cyl
			cs.position = p + Vector3(0, 3.5, 0)
			body.add_child(cs)
			t += _rng.randf_range(34.0, 55.0)
		t = 30.0
		while t < length - 20.0:
			poles.append(Transform3D(Basis(), v0 + d * t + right * (-(ROAD_WIDTH * 0.5 + 1.2)) + Vector3(0, 4.0, 0)))
			t += 60.0
	_multimesh(trunk_mesh, trunks, MicrobusBuilder.mat(Color(0.42, 0.3, 0.2), 1.0))
	_multimesh(leaf_mesh, leaves, MicrobusBuilder.mat(Color(0.2, 0.45, 0.18), 0.9))
	_multimesh(pole_mesh, poles, MicrobusBuilder.mat(Color(0.35, 0.35, 0.38), 0.7))

func _multimesh(mesh: Mesh, transforms: Array, m: Material) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

# ------------------------------------------------------------ obstacles
func _build_obstacles() -> void:
	var yellow := MicrobusBuilder.mat(Color(0.95, 0.8, 0.1), 0.7)
	var orange := MicrobusBuilder.mat(Color(1.0, 0.4, 0.05), 0.7)
	var grey := MicrobusBuilder.mat(Color(0.6, 0.6, 0.6), 0.95)
	# speed bumps (three in a row on segment 0 and on segment 4)
	for k in [0, 4]:
		var v0: Vector3 = vertex(k)
		var v1: Vector3 = vertex(k + 1)
		var d: Vector3 = (v1 - v0).normalized()
		var length: float = v0.distance_to(v1)
		var yaw: float = atan2(-d.x, -d.z)
		for i in range(3):
			var pos: Vector3 = v0 + d * (length * 0.62 + float(i) * 14.0)
			var sb := StaticBody3D.new()
			sb.add_to_group("road")
			sb.position = pos + Vector3(0, 0.12 - 0.35, 0)
			sb.rotation = Vector3(0, yaw, deg_to_rad(90.0))
			var cs := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			cyl.radius = 0.35
			cyl.height = ROAD_WIDTH - 1.0
			cs.shape = cyl
			sb.add_child(cs)
			var cm := CylinderMesh.new()
			cm.top_radius = 0.35
			cm.bottom_radius = 0.35
			cm.height = ROAD_WIDTH - 1.0
			cm.radial_segments = 14
			var mi := MeshInstance3D.new()
			mi.mesh = cm
			mi.material_override = yellow
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sb.add_child(mi)
			add_child(sb)
	# potholes (visual road defects, phase 1: visual only)
	var pothole := MicrobusBuilder.mat(Color(0.07, 0.07, 0.08), 1.0)
	for i in range(14):
		var k: int = _rng.randi() % SIDES
		var v0: Vector3 = vertex(k)
		var v1: Vector3 = vertex(k + 1)
		var d: Vector3 = (v1 - v0).normalized()
		var right: Vector3 = d.cross(Vector3.UP)
		var p: Vector3 = v0 + d * _rng.randf_range(30.0, 270.0) + right * _rng.randf_range(-5.0, 5.0)
		var cm := CylinderMesh.new()
		var r: float = _rng.randf_range(0.3, 0.7)
		cm.top_radius = r
		cm.bottom_radius = r
		cm.height = 0.01
		_mesh_only(cm, p + Vector3(0, 0.034, 0), pothole)
	# cone slalom on segment 2
	var v2: Vector3 = vertex(2)
	var v3: Vector3 = vertex(3)
	var d2: Vector3 = (v3 - v2).normalized()
	var r2: Vector3 = d2.cross(Vector3.UP)
	for i in range(8):
		var p: Vector3 = v2 + d2 * (80.0 + float(i) * 14.0) + r2 * (2.0 if i % 2 == 0 else -2.0)
		var rb := RigidBody3D.new()
		rb.mass = 4.0
		rb.add_to_group("obstacle")
		rb.position = p + Vector3(0, 0.4, 0)
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.22
		cyl.height = 0.8
		cs.shape = cyl
		rb.add_child(cs)
		var cm := CylinderMesh.new()
		cm.top_radius = 0.04
		cm.bottom_radius = 0.24
		cm.height = 0.8
		cm.radial_segments = 10
		var mi := MeshInstance3D.new()
		mi.mesh = cm
		mi.material_override = orange
		rb.add_child(mi)
		add_child(rb)
	# concrete barriers along an inner kerb on segment 5
	var v5: Vector3 = vertex(5)
	var v6: Vector3 = vertex(6)
	var d5: Vector3 = (v6 - v5).normalized()
	var r5: Vector3 = d5.cross(Vector3.UP)
	var yaw5: float = atan2(-d5.x, -d5.z)
	for i in range(6):
		_solid(Vector3(0.7, 0.9, 3.0), v5 + d5 * (100.0 + float(i) * 3.3) + r5 * (ROAD_WIDTH * 0.5 - 1.0) + Vector3(0, 0.45, 0), grey, yaw5)
	# a few Arabic road signs (decorative in phase 1)
	var signs := [[1, "دمنهور"], [3, "أبو حمص"], [5, "كفر الدوار"], [7, "رشيد"]]
	for s in signs:
		var k2: int = s[0]
		var a: Vector3 = vertex(k2)
		var b: Vector3 = vertex(k2 + 1)
		var dd: Vector3 = (b - a).normalized()
		var rr: Vector3 = dd.cross(Vector3.UP)
		var yw: float = atan2(-dd.x, -dd.z)
		var pos: Vector3 = a + dd * 40.0 + rr * (ROAD_WIDTH * 0.5 + 2.0)
		_solid(Vector3(0.15, 3.0, 0.15), pos + Vector3(0, 1.5, 0), grey, yw)
		var board := _solid(Vector3(3.6, 1.2, 0.12), pos + Vector3(0, 3.2, 0), MicrobusBuilder.mat(Color(0.05, 0.4, 0.2), 0.6), yw)
		var lb := Label3D.new()
		lb.text = s[1]
		lb.font_size = 96
		lb.pixel_size = 0.012
		lb.modulate = Color(1, 1, 1)
		lb.position = Vector3(0, 0, 0.07)
		lb.font = load("res://fonts/Cairo.ttf")
		board.add_child(lb)

# ------------------------------------------------------------ fuel station
func _build_fuel_station() -> void:
	var v0: Vector3 = vertex(0)
	var v1: Vector3 = vertex(1)
	var d: Vector3 = (v1 - v0).normalized()
	var right: Vector3 = d.cross(Vector3.UP)
	var yaw: float = atan2(-d.x, -d.z)
	var c: Vector3 = v0 + d * 80.0 + right * (ROAD_WIDTH * 0.5 + 12.0)
	station_center = c
	var concrete := MicrobusBuilder.mat(Color(0.62, 0.62, 0.6), 0.95)
	var red := MicrobusBuilder.mat(Color(0.8, 0.1, 0.1), 0.5)
	var white := MicrobusBuilder.mat(Color(0.95, 0.95, 0.95), 0.6)
	var pad := _solid(Vector3(22.0, 0.2, 30.0), c + Vector3(0, -0.12, 0), concrete, yaw, "road")
	# canopy
	_solid(Vector3(8.0, 0.5, 18.0), c + Vector3(0, 5.2, 0), red, yaw, "obstacle")
	for sx in [-8.0, 8.0]:
		_solid(Vector3(0.5, 5.0, 0.5), c + d * sx + right * 3.2 + Vector3(0, 2.5, 0), white, yaw)
	# pumps
	for i in range(3):
		var pp: Vector3 = c + d * (-5.0 + float(i) * 5.0) + right * 0.0
		_solid(Vector3(0.5, 1.5, 0.7), pp + Vector3(0, 0.75, 0), MicrobusBuilder.mat(Color(0.95, 0.8, 0.1), 0.5), yaw)
	# small shop behind the pumps
	_solid(Vector3(5.0, 4.0, 14.0), c + right * 8.0 + Vector3(0, 2.0, 0), _wall_materials[0], yaw)
	var sign_label := Label3D.new()
	sign_label.text = "محطة بنزين"
	sign_label.font_size = 110
	sign_label.pixel_size = 0.016
	sign_label.position = c + Vector3(0, 6.6, 0) - right * 0.0
	sign_label.rotation.y = yaw - PI * 0.5
	sign_label.font = load("res://fonts/Cairo.ttf")
	sign_label.modulate = Color(1, 0.9, 0.2)
	sign_label.no_depth_test = false
	add_child(sign_label)
	station_area = Area3D.new()
	station_area.position = c + Vector3(0, 1.5, 0)
	station_area.rotation.y = yaw
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(12.0, 4.0, 20.0)
	cs.shape = bs
	station_area.add_child(cs)
	add_child(station_area)
	pad.name = "StationPad"

## Vector data for the minimap (the same data the phase-4 map will extend).
func map_data() -> Dictionary:
	var ring: Array = []
	for k in range(SIDES + 1):
		ring.append(vertex(k))
	return {
		"roads": [ring], "road_width": ROAD_WIDTH,
		"pois": [{"pos": station_center, "kind": "fuel", "label": "بنزين"}],
	}
