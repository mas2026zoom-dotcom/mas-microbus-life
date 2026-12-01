class_name MicrobusBuilder
extends RefCounted
## Builds the 3D microbus (body, glass, doors, seats, steering wheel, mirrors,
## lights, wheels) from primitives. Front of the bus is -Z, driver on the left.

const CREAM := Color(0.86, 0.84, 0.76)
const WHITE := Color(0.88, 0.88, 0.87)
const STRIPE := Color(0.10, 0.28, 0.62)
const DARK := Color(0.08, 0.08, 0.09)
const GLASS := Color(0.45, 0.62, 0.72, 0.22)

static func mat(c: Color, rough: float = 0.7, emissive: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emissive > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emissive
	return m

static func box(parent: Node, nm: String, size: Vector3, pos: Vector3, m: Material, shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

## Returns references the vehicle controller needs.
static func build(bus: VehicleBody3D) -> Dictionary:
	var refs := {}
	var body := Node3D.new()
	body.name = "Model"
	bus.add_child(body)
	refs["model"] = body

	var paint := mat(CREAM, 0.45)
	var white := mat(WHITE, 0.5)
	var stripe := mat(STRIPE, 0.5)
	var dark := mat(DARK, 0.9)
	var glass := mat(GLASS, 0.1)
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED

	# --- v0.3 rounded shell: lofted body, glass band, roof cap, details ---
	var pm := VMesh.mat(CREAM, 0.28, 0.3)
	var wm := VMesh.mat(WHITE, 0.3, 0.3)
	var shell := VMesh.loft([
		{"z": -3.22, "hw": 0.78, "y0": -0.34, "y1": 0.12, "tw": 0.76, "ch": 0.12},
		{"z": -3.02, "hw": 0.93, "y0": -0.4, "y1": 0.38, "tw": 0.91, "ch": 0.13},
		{"z": -2.2, "hw": 0.97, "y0": -0.42, "y1": 0.5, "tw": 0.95, "ch": 0.1},
		{"z": -1.62, "hw": 0.98, "y0": -0.42, "y1": 0.62, "tw": 0.95, "ch": 0.1},
		{"z": -1.05, "hw": 0.98, "y0": -0.42, "y1": 1.4, "tw": 0.92, "ch": 0.14},
		{"z": 2.4, "hw": 0.98, "y0": -0.42, "y1": 1.4, "tw": 0.92, "ch": 0.14},
		{"z": 2.64, "hw": 0.9, "y0": -0.36, "y1": 1.3, "tw": 0.84, "ch": 0.14},
	])
	VMesh.add_mesh(body, shell, pm, Vector3.ZERO, true).name = "Shell"
	# glass band (transparent, so the interior shows)
	var glass_band := VMesh.loft([
		{"z": -1.55, "hw": 0.93, "y0": 0.6, "y1": 0.64, "tw": 0.93, "ch": 0.02},
		{"z": -1.08, "hw": 1.0, "y0": 0.52, "y1": 1.3, "tw": 0.94, "ch": 0.04},
		{"z": 2.42, "hw": 1.0, "y0": 0.52, "y1": 1.3, "tw": 0.94, "ch": 0.04},
	])
	var gm := VMesh.mat(Color(0.2, 0.32, 0.42, 0.34), 0.05, 0.3)
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	VMesh.add_mesh(body, glass_band, gm)
	# roof cap + roof rack
	var roof_cap := VMesh.loft([
		{"z": -1.12, "hw": 0.93, "y0": 1.3, "y1": 1.44, "tw": 0.88, "ch": 0.05},
		{"z": 2.45, "hw": 0.93, "y0": 1.3, "y1": 1.44, "tw": 0.88, "ch": 0.05},
	])
	VMesh.add_mesh(body, roof_cap, wm, Vector3.ZERO, true)
	var chrome := VMesh.mat(Color(0.8, 0.82, 0.86), 0.2, 0.9)
	box(body, "RackFloor", Vector3(1.5, 0.04, 2.6), Vector3(0, 1.5, 0.6), dark, false)
	for sx in [-0.74, 0.74]:
		box(body, "RackRail", Vector3(0.04, 0.12, 2.6), Vector3(sx, 1.55, 0.6), chrome, false)
	# blue belt stripe on the sides
	box(body, "Stripe", Vector3(1.99, 0.16, 4.7), Vector3(0, 0.16, 0.3), stripe, false)
	# pillars between the windows
	for z in [-0.4, 0.9, 2.3]:
		box(body, "PillarL", Vector3(0.05, 0.8, 0.12), Vector3(-0.985, 0.92, z), wm, false)
		box(body, "PillarR", Vector3(0.05, 0.8, 0.12), Vector3(0.985, 0.92, z), wm, false)
	# bumpers, grille, plates
	box(body, "FrontBumper", Vector3(1.9, 0.22, 0.2), Vector3(0, -0.28, -3.24), dark)
	box(body, "RearBumper", Vector3(1.9, 0.22, 0.2), Vector3(0, -0.28, 2.64), dark)
	box(body, "Grill", Vector3(0.9, 0.22, 0.05), Vector3(0, 0.02, -3.16), dark, false)
	for gy in [-0.04, 0.02, 0.08]:
		box(body, "GrillBar", Vector3(0.86, 0.015, 0.06), Vector3(0, gy, -3.17), chrome, false)
	box(body, "PlateF", Vector3(0.44, 0.12, 0.04), Vector3(0, -0.27, -3.35), mat(Color(0.9, 0.85, 0.45), 0.6), false)
	box(body, "PlateR", Vector3(0.44, 0.12, 0.04), Vector3(0, -0.2, 2.68), mat(Color(0.9, 0.85, 0.45), 0.6), false)
	# wheel arches (dark discs behind the wheels)
	for sx in [-1.0, 1.0]:
		for z in [-1.75, 1.35]:
			var arch := VMesh.add_disc(body, 0.5, 0.04, Vector3(sx * 0.985, -0.15, z), dark, 18)
			arch.name = "Arch"
	# --- interior: floor, ceiling, dashboard, seats ---
	box(body, "Floor", Vector3(1.8, 0.04, 4.6), Vector3(0, -0.4, 0.2), mat(Color(0.22, 0.22, 0.24), 0.95), false)
	box(body, "Ceiling", Vector3(1.8, 0.03, 3.9), Vector3(0, 1.31, 0.45), mat(Color(0.8, 0.8, 0.78), 0.95), false)
	box(body, "Dashboard", Vector3(1.8, 0.28, 0.45), Vector3(0, 0.3, -1.38), mat(Color(0.18, 0.18, 0.2), 0.8), false)
	box(body, "Cluster", Vector3(0.5, 0.2, 0.06), Vector3(-0.45, 0.42, -1.14), mat(Color(0.05, 0.12, 0.15), 0.3, 0.4), false)
	var seat_mat := mat(Color(0.25, 0.28, 0.35), 0.9)
	box(body, "DriverSeat", Vector3(0.5, 0.12, 0.5), Vector3(-0.45, -0.18, -0.5), seat_mat, false)
	box(body, "DriverBack", Vector3(0.5, 0.65, 0.1), Vector3(-0.45, 0.14, -0.2), seat_mat, false)
	box(body, "FrontPassSeat", Vector3(0.5, 0.12, 0.5), Vector3(0.45, -0.18, -0.5), seat_mat, false)
	box(body, "FrontPassBack", Vector3(0.5, 0.65, 0.1), Vector3(0.45, 0.14, -0.2), seat_mat, false)
	var row_z: Array = [0.45, 1.2, 1.95]
	for z in row_z:
		box(body, "BenchSeat", Vector3(1.5, 0.12, 0.5), Vector3(-0.1, -0.18, z), seat_mat, false)
		box(body, "BenchBack", Vector3(1.5, 0.6, 0.1), Vector3(-0.1, 0.12, z + 0.25), seat_mat, false)
	# --- steering wheel (rotates with steering) ---
	var sw := Node3D.new()
	sw.name = "SteeringWheel"
	sw.position = Vector3(-0.45, 0.33, -1.0)
	sw.rotation_degrees.x = -60.0
	body.add_child(sw)
	var tm := TorusMesh.new()
	tm.inner_radius = 0.14
	tm.outer_radius = 0.19
	tm.rings = 16
	tm.ring_segments = 8
	var swm := MeshInstance3D.new()
	swm.mesh = tm
	swm.material_override = dark
	swm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sw.add_child(swm)
	box(sw, "SpokeH", Vector3(0.3, 0.02, 0.03), Vector3.ZERO, dark, false)
	refs["steering_wheel"] = sw
	# --- mirrors ---
	for sx in [-1.0, 1.0]:
		box(body, "MirrorArm", Vector3(0.22, 0.03, 0.03), Vector3(sx * 1.05, 0.62, -1.45), dark, false)
		box(body, "Mirror", Vector3(0.05, 0.24, 0.16), Vector3(sx * 1.17, 0.62, -1.45), mat(Color(0.7, 0.78, 0.85), 0.05), false)
	# --- sliding passenger door (right side) and driver door ---
	var door := Node3D.new()
	door.name = "SlidingDoor"
	door.position = Vector3(0.99, 0.5, 0.0)
	body.add_child(door)
	box(door, "Panel", Vector3(0.05, 0.72, 1.05), Vector3(0, -0.39, 0.2), paint, false)
	box(door, "Window", Vector3(0.06, 0.55, 0.9), Vector3(0, 0.26, 0.2), glass, false)
	box(door, "Handle", Vector3(0.07, 0.04, 0.16), Vector3(0.02, -0.3, 0.55), dark, false)
	refs["door"] = door
	var driver_door := box(body, "DriverDoor", Vector3(0.05, 0.6, 0.9), Vector3(-0.99, -0.12, -0.85), paint, false)
	refs["driver_door"] = driver_door
	# --- lights ---
	var head_m := mat(Color(1.0, 0.95, 0.75), 0.2, 0.5)
	for sx in [-0.7, 0.7]:
		box(body, "Headlight", Vector3(0.3, 0.16, 0.05), Vector3(sx, 0.02, -3.18), head_m, false)
	var tail_m := mat(Color(0.55, 0.0, 0.0), 0.3, 0.3)
	refs["tail_mat"] = tail_m
	for sx in [-0.8, 0.8]:
		box(body, "Taillight", Vector3(0.2, 0.3, 0.05), Vector3(sx, 0.1, 2.58), tail_m, false)
	var ind_off := Color(0.35, 0.2, 0.0)
	var ind_l := mat(ind_off, 0.3, 0.2)
	var ind_r := mat(ind_off, 0.3, 0.2)
	refs["ind_l_mat"] = ind_l
	refs["ind_r_mat"] = ind_r
	box(body, "IndFL", Vector3(0.16, 0.1, 0.05), Vector3(-0.92, 0.0, -3.18), ind_l, false)
	box(body, "IndRL", Vector3(0.16, 0.1, 0.05), Vector3(-0.92, -0.1, 2.58), ind_l, false)
	box(body, "IndFR", Vector3(0.16, 0.1, 0.05), Vector3(0.92, 0.0, -3.18), ind_r, false)
	box(body, "IndRR", Vector3(0.16, 0.1, 0.05), Vector3(0.92, -0.1, 2.58), ind_r, false)
	refs["head_mat"] = head_m
	var lights: Array = []
	for sx in [-0.7, 0.7]:
		var sp := SpotLight3D.new()
		sp.position = Vector3(sx, 0.05, -3.3)
		sp.rotation_degrees.x = -4.0
		sp.spot_range = 45.0
		sp.spot_angle = 38.0
		sp.light_energy = 2.2
		sp.visible = false
		body.add_child(sp)
		lights.append(sp)
	refs["spots"] = lights
	return refs

## Four wheels. Returns the VehicleWheel3D nodes: [FL, FR, RL, RR].
static func build_wheels(bus: VehicleBody3D) -> Array:
	var wheels: Array = []
	var defs := [
		[Vector3(-0.88, -0.15, -1.75), true, false],
		[Vector3(0.88, -0.15, -1.75), true, false],
		[Vector3(-0.88, -0.15, 1.35), false, true],
		[Vector3(0.88, -0.15, 1.35), false, true],
	]
	var tire := mat(Color(0.05, 0.05, 0.05), 0.95)
	var hub := mat(Color(0.6, 0.6, 0.62), 0.4)
	for d in defs:
		var w := VehicleWheel3D.new()
		w.position = d[0]
		w.use_as_steering = d[1]
		w.use_as_traction = d[2]
		w.wheel_radius = 0.38
		w.wheel_rest_length = 0.2
		w.suspension_travel = 0.28
		w.suspension_stiffness = 52.0
		w.suspension_max_force = 9000.0
		w.damping_compression = 2.6
		w.damping_relaxation = 3.2
		w.wheel_friction_slip = 3.2
		w.wheel_roll_influence = 0.12
		bus.add_child(w)
		var cm := CylinderMesh.new()
		cm.top_radius = 0.38
		cm.bottom_radius = 0.38
		cm.height = 0.26
		cm.radial_segments = 20
		var mi := MeshInstance3D.new()
		mi.mesh = cm
		mi.material_override = tire
		mi.rotation_degrees.z = 90.0
		w.add_child(mi)
		for side in [-1.0, 1.0]:
			for sp in range(5):
				var spoke := MeshInstance3D.new()
				var sb := BoxMesh.new()
				sb.size = Vector3(0.03, 0.3, 0.06)
				spoke.mesh = sb
				spoke.material_override = hub
				spoke.position.x = side * 0.14
				spoke.rotation_degrees.x = float(sp) * 36.0
				spoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				w.add_child(spoke)
		var hm := CylinderMesh.new()
		hm.top_radius = 0.24
		hm.bottom_radius = 0.24
		hm.height = 0.28
		hm.radial_segments = 10
		var hi := MeshInstance3D.new()
		hi.mesh = hm
		hi.material_override = hub
		hi.rotation_degrees.z = 90.0
		hi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w.add_child(hi)
		wheels.append(w)
	return wheels
