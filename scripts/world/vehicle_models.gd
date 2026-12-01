class_name VehicleModels
extends RefCounted
## Detailed NPC vehicle models (v0.3): rounded lofted bodies, glass, wheels
## with rims, lights, plates. Front is -Z; ground is y = 0.

static var _glass: StandardMaterial3D
static var _trim: StandardMaterial3D
static var _head: StandardMaterial3D
static var _tail: StandardMaterial3D
static var _chrome: StandardMaterial3D
static var _plate: StandardMaterial3D

static func _init_mats() -> void:
	if _glass != null:
		return
	_glass = VMesh.mat(Color(0.10, 0.17, 0.24, 0.62), 0.05, 0.4)
	_trim = VMesh.mat(Color(0.07, 0.07, 0.08), 0.85)
	_head = VMesh.mat(Color(1.0, 0.97, 0.82), 0.15, 0.0, 1.0)
	_tail = VMesh.mat(Color(0.9, 0.06, 0.05), 0.3, 0.0, 0.8)
	_chrome = VMesh.mat(Color(0.8, 0.82, 0.86), 0.2, 0.9)
	_plate = VMesh.mat(Color(0.9, 0.85, 0.45), 0.6)

static func _wheels(parent: Node3D, r: float, w: float, x: float, zs: Array) -> void:
	for sx in [-1.0, 1.0]:
		for z in zs:
			var wh := VMesh.wheel(r, w)
			wh.position = Vector3(sx * x, r, z)
			parent.add_child(wh)

static func _lights(parent: Node3D, x: float, y: float, zf: float, zr: float, wl: float = 0.3) -> void:
	for sx in [-1.0, 1.0]:
		VMesh.add_box(parent, Vector3(wl, 0.15, 0.08), Vector3(sx * x, y, zf), _head)
		VMesh.add_box(parent, Vector3(wl, 0.13, 0.08), Vector3(sx * x, y, zr), _tail)
	VMesh.add_box(parent, Vector3(0.44, 0.12, 0.05), Vector3(0, y - 0.18, zf), _plate)
	VMesh.add_box(parent, Vector3(0.44, 0.12, 0.05), Vector3(0, y - 0.18, zr), _plate)

static func _bumpers(parent: Node3D, w: float, y: float, zf: float, zr: float) -> void:
	VMesh.add_box(parent, Vector3(w, 0.18, 0.14), Vector3(0, y, zf), _trim)
	VMesh.add_box(parent, Vector3(w, 0.18, 0.14), Vector3(0, y, zr), _trim)

static func _mirrors(parent: Node3D, x: float, y: float, z: float, body: Material) -> void:
	for sx in [-1.0, 1.0]:
		VMesh.add_box(parent, Vector3(0.14, 0.12, 0.1), Vector3(sx * x, y, z), body)

## sedan / hatchback / taxi
static func car(parent: Node3D, col: Color, taxi: bool = false, hatch: bool = false) -> void:
	_init_mats()
	var paint := VMesh.mat(col, 0.28, 0.35)
	var rz := 1.1 if not hatch else 1.0
	var body := VMesh.loft([
		{"z": -2.1, "hw": 0.72, "y0": 0.34, "y1": 0.7, "tw": 0.7, "ch": 0.14},
		{"z": -1.85, "hw": 0.88, "y0": 0.28, "y1": 0.82, "tw": 0.84, "ch": 0.12},
		{"z": -0.95, "hw": 0.91, "y0": 0.26, "y1": 0.92, "tw": 0.87, "ch": 0.1},
		{"z": 1.0, "hw": 0.91, "y0": 0.26, "y1": 0.94, "tw": 0.87, "ch": 0.1},
		{"z": 1.85, "hw": 0.88, "y0": 0.28, "y1": 0.9 if not hatch else 0.96, "tw": 0.84, "ch": 0.12},
		{"z": 2.1, "hw": 0.74, "y0": 0.34, "y1": 0.78, "tw": 0.7, "ch": 0.14},
	])
	VMesh.add_mesh(parent, body, paint, Vector3.ZERO, true)
	# glass greenhouse + roof
	var gh_back := 1.25 if not hatch else 1.75
	var green := VMesh.loft([
		{"z": -0.85, "hw": 0.8, "y0": 0.9, "y1": 0.95, "tw": 0.74, "ch": 0.03},
		{"z": -0.3, "hw": 0.8, "y0": 0.9, "y1": 1.4, "tw": 0.68, "ch": 0.08},
		{"z": gh_back - 0.45, "hw": 0.8, "y0": 0.9, "y1": 1.4, "tw": 0.68, "ch": 0.08},
		{"z": gh_back + (0.3 if not hatch else 0.2), "hw": 0.8, "y0": 0.9, "y1": 0.98, "tw": 0.72, "ch": 0.03},
	])
	VMesh.add_mesh(parent, green, _glass)
	var roof := VMesh.loft([
		{"z": -0.45, "hw": 0.7, "y0": 1.37, "y1": 1.45, "tw": 0.66, "ch": 0.04},
		{"z": gh_back - 0.55, "hw": 0.7, "y0": 1.37, "y1": 1.45, "tw": 0.66, "ch": 0.04},
	])
	VMesh.add_mesh(parent, roof, paint, Vector3.ZERO, true)
	# pillars
	for sx in [-1.0, 1.0]:
		VMesh.add_box(parent, Vector3(0.06, 0.52, 0.08), Vector3(sx * 0.78, 1.16, gh_back - 0.5), paint)
	_wheels(parent, 0.33, 0.24, 0.84, [-1.25, 1.3])
	_lights(parent, 0.58, 0.64, -2.12, 2.12)
	_bumpers(parent, 1.7, 0.4, -2.12, 2.14)
	VMesh.add_box(parent, Vector3(0.7, 0.1, 0.05), Vector3(0, 0.62, -2.1), _chrome)
	_mirrors(parent, 0.95, 1.0, -0.7, paint)
	if taxi:
		VMesh.add_box(parent, Vector3(1.84, 0.12, 4.0), Vector3(0, 0.62, 0), VMesh.mat(Color(0.05, 0.05, 0.06), 0.6))
		VMesh.add_box(parent, Vector3(0.5, 0.18, 0.3), Vector3(0, 1.55, 0.3), VMesh.mat(Color(1.0, 0.85, 0.1), 0.4, 0.0, 0.5))

## Egyptian microbus (Toyota Hiace style), NPC version.
static func microbus(parent: Node3D, col: Color, stripe_col: Color = Color(0.1, 0.28, 0.62)) -> void:
	_init_mats()
	var paint := VMesh.mat(col, 0.3, 0.3)
	var stripe := VMesh.mat(stripe_col, 0.4, 0.2)
	var body := VMesh.loft([
		{"z": -2.5, "hw": 0.78, "y0": 0.34, "y1": 0.95, "tw": 0.76, "ch": 0.14},
		{"z": -2.3, "hw": 0.92, "y0": 0.3, "y1": 1.15, "tw": 0.9, "ch": 0.14},
		{"z": -1.75, "hw": 0.96, "y0": 0.28, "y1": 1.25, "tw": 0.94, "ch": 0.1},
		{"z": -1.15, "hw": 0.97, "y0": 0.28, "y1": 2.0, "tw": 0.9, "ch": 0.14},
		{"z": 2.3, "hw": 0.97, "y0": 0.28, "y1": 2.06, "tw": 0.9, "ch": 0.14},
		{"z": 2.5, "hw": 0.88, "y0": 0.34, "y1": 1.95, "tw": 0.82, "ch": 0.14},
	])
	VMesh.add_mesh(parent, body, paint, Vector3.ZERO, true)
	# window band along the sides + windshield
	var glass := VMesh.loft([
		{"z": -1.7, "hw": 0.9, "y0": 1.3, "y1": 1.35, "tw": 0.9, "ch": 0.02},
		{"z": -1.18, "hw": 0.99, "y0": 1.32, "y1": 1.92, "tw": 0.92, "ch": 0.04},
		{"z": 2.35, "hw": 0.99, "y0": 1.32, "y1": 1.92, "tw": 0.92, "ch": 0.04},
	])
	VMesh.add_mesh(parent, glass, _glass)
	# stripe band
	VMesh.add_box(parent, Vector3(1.99, 0.16, 4.2), Vector3(0, 1.08, 0.5), stripe)
	for sx in [-1.0, 1.0]:
		for z in [-0.5, 0.9, 2.1]:
			VMesh.add_box(parent, Vector3(0.05, 0.62, 0.07), Vector3(sx * 0.975, 1.62, z), paint)
	_wheels(parent, 0.37, 0.26, 0.86, [-1.55, 1.5])
	_lights(parent, 0.62, 0.78, -2.5, 2.52, 0.34)
	_bumpers(parent, 1.9, 0.44, -2.52, 2.54)
	VMesh.add_box(parent, Vector3(0.8, 0.22, 0.05), Vector3(0, 0.78, -2.51), _trim)
	_mirrors(parent, 1.07, 1.3, -1.45, _trim)
	# roof rack
	VMesh.add_box(parent, Vector3(1.6, 0.05, 2.4), Vector3(0, 2.14, 0.6), _trim)

## Tuktuk (3 wheeler): open cab, canopy roof, single front wheel.
static func tuktuk(parent: Node3D, col: Color) -> void:
	_init_mats()
	var paint := VMesh.mat(col, 0.35, 0.2)
	var body := VMesh.loft([
		{"z": -1.25, "hw": 0.1, "y0": 0.3, "y1": 0.9, "tw": 0.1, "ch": 0.03},
		{"z": -0.95, "hw": 0.55, "y0": 0.3, "y1": 0.95, "tw": 0.5, "ch": 0.1},
		{"z": 0.3, "hw": 0.62, "y0": 0.25, "y1": 0.85, "tw": 0.6, "ch": 0.1},
		{"z": 1.2, "hw": 0.68, "y0": 0.25, "y1": 1.15, "tw": 0.66, "ch": 0.1},
		{"z": 1.3, "hw": 0.62, "y0": 0.28, "y1": 1.05, "tw": 0.6, "ch": 0.1},
	])
	VMesh.add_mesh(parent, body, paint, Vector3.ZERO, true)
	# canopy roof + posts
	var roof := VMesh.loft([
		{"z": -0.95, "hw": 0.66, "y0": 1.78, "y1": 1.86, "tw": 0.62, "ch": 0.04},
		{"z": 1.3, "hw": 0.72, "y0": 1.78, "y1": 1.88, "tw": 0.68, "ch": 0.04},
	])
	VMesh.add_mesh(parent, roof, VMesh.mat(Color(0.08, 0.1, 0.14), 0.7), Vector3.ZERO, true)
	for sx in [-1.0, 1.0]:
		VMesh.add_box(parent, Vector3(0.05, 0.9, 0.05), Vector3(sx * 0.62, 1.34, -0.75), _trim)
		VMesh.add_box(parent, Vector3(0.05, 0.9, 0.05), Vector3(sx * 0.7, 1.34, 1.2), _trim)
	VMesh.add_box(parent, Vector3(1.05, 0.5, 0.05), Vector3(0, 1.3, -0.78), _glass)
	VMesh.add_box(parent, Vector3(1.1, 0.4, 0.5), Vector3(0, 0.62, 0.7), VMesh.mat(Color(0.3, 0.2, 0.14), 0.9))
	_wheels(parent, 0.26, 0.16, 0.58, [1.0])
	var fw := VMesh.wheel(0.26, 0.16)
	fw.position = Vector3(0, 0.26, -1.05)
	parent.add_child(fw)
	VMesh.add_box(parent, Vector3(0.22, 0.12, 0.08), Vector3(0, 0.8, -1.1), _head)

## Box truck / lorry with a cab and a cargo bed.
static func truck(parent: Node3D, col: Color) -> void:
	_init_mats()
	var cab_paint := VMesh.mat(col, 0.4, 0.25)
	var cab := VMesh.loft([
		{"z": -3.5, "hw": 0.95, "y0": 0.5, "y1": 1.9, "tw": 0.92, "ch": 0.15},
		{"z": -3.3, "hw": 1.05, "y0": 0.45, "y1": 2.2, "tw": 1.0, "ch": 0.14},
		{"z": -2.0, "hw": 1.07, "y0": 0.45, "y1": 2.45, "tw": 1.0, "ch": 0.12},
		{"z": -1.7, "hw": 1.07, "y0": 0.45, "y1": 2.4, "tw": 1.0, "ch": 0.12},
	])
	VMesh.add_mesh(parent, cab, cab_paint, Vector3.ZERO, true)
	VMesh.add_box(parent, Vector3(1.9, 0.75, 0.06), Vector3(0, 1.85, -3.3), _glass)
	for sx in [-1.0, 1.0]:
		VMesh.add_box(parent, Vector3(0.06, 0.7, 1.0), Vector3(sx * 1.06, 1.85, -2.55), _glass)
	# chassis + cargo box
	VMesh.add_box(parent, Vector3(1.6, 0.3, 6.6), Vector3(0, 0.62, 0), _trim)
	var cargo := VMesh.mat(Color(0.55, 0.45, 0.3), 0.9)
	VMesh.add_box(parent, Vector3(2.1, 0.12, 4.9), Vector3(0, 0.95, 1.0), cargo, true)
	for sx in [-1.0, 1.0]:
		VMesh.add_box(parent, Vector3(0.1, 0.9, 4.9), Vector3(sx * 1.0, 1.45, 1.0), cargo, true)
	VMesh.add_box(parent, Vector3(2.1, 0.9, 0.1), Vector3(0, 1.45, 3.4), cargo, true)
	VMesh.add_box(parent, Vector3(2.0, 0.9, 0.1), Vector3(0, 1.45, -1.4), cargo, true)
	# load: sacks / crates
	VMesh.add_box(parent, Vector3(1.8, 0.8, 1.6), Vector3(0, 1.6, 0.4), VMesh.mat(Color(0.8, 0.72, 0.52), 0.95), true)
	VMesh.add_box(parent, Vector3(1.8, 0.7, 1.4), Vector3(0, 1.55, 2.3), VMesh.mat(Color(0.6, 0.4, 0.25), 0.95), true)
	_wheels(parent, 0.5, 0.3, 0.95, [-2.6, 1.6, 2.7])
	_lights(parent, 0.7, 0.85, -3.5, 3.45, 0.34)
	_bumpers(parent, 2.1, 0.55, -3.52, 3.5)

## Pickup (Nasr / Hilux style).
static func pickup(parent: Node3D, col: Color) -> void:
	_init_mats()
	var paint := VMesh.mat(col, 0.35, 0.3)
	var cab := VMesh.loft([
		{"z": -2.3, "hw": 0.8, "y0": 0.38, "y1": 0.85, "tw": 0.78, "ch": 0.14},
		{"z": -2.05, "hw": 0.92, "y0": 0.32, "y1": 1.0, "tw": 0.9, "ch": 0.12},
		{"z": -1.0, "hw": 0.94, "y0": 0.3, "y1": 1.1, "tw": 0.9, "ch": 0.1},
		{"z": -0.9, "hw": 0.94, "y0": 0.3, "y1": 1.85, "tw": 0.82, "ch": 0.1},
		{"z": 0.2, "hw": 0.94, "y0": 0.3, "y1": 1.85, "tw": 0.82, "ch": 0.1},
		{"z": 0.3, "hw": 0.94, "y0": 0.3, "y1": 1.1, "tw": 0.9, "ch": 0.1},
		{"z": 2.3, "hw": 0.92, "y0": 0.3, "y1": 1.1, "tw": 0.9, "ch": 0.1},
	])
	VMesh.add_mesh(parent, cab, paint, Vector3.ZERO, true)
	VMesh.add_box(parent, Vector3(1.7, 0.6, 0.05), Vector3(0, 1.45, -0.95), _glass)
	for sx in [-1.0, 1.0]:
		VMesh.add_box(parent, Vector3(0.05, 0.55, 0.9), Vector3(sx * 0.9, 1.5, -0.3), _glass)
	VMesh.add_box(parent, Vector3(1.6, 0.1, 1.7), Vector3(0, 0.95, 1.4), VMesh.mat(Color(0.2, 0.2, 0.22), 0.8))
	VMesh.add_box(parent, Vector3(1.4, 0.5, 1.2), Vector3(0, 1.2, 1.4), VMesh.mat(Color(0.76, 0.66, 0.42), 0.95), true)
	_wheels(parent, 0.36, 0.25, 0.85, [-1.4, 1.5])
	_lights(parent, 0.62, 0.7, -2.3, 2.32, 0.3)
	_bumpers(parent, 1.8, 0.42, -2.32, 2.34)

## A donkey cart: wooden cart, big wheels, small donkey. Slow rural charm.
static func donkey_cart(parent: Node3D) -> void:
	_init_mats()
	var wood := VMesh.mat(Color(0.5, 0.33, 0.18), 0.95)
	VMesh.add_box(parent, Vector3(1.4, 0.12, 2.0), Vector3(0, 0.8, 0.8), wood, true)
	for sx in [-1.0, 1.0]:
		VMesh.add_box(parent, Vector3(0.08, 0.5, 2.0), Vector3(sx * 0.7, 1.1, 0.8), wood)
	VMesh.add_box(parent, Vector3(1.4, 0.5, 0.08), Vector3(0, 1.1, 1.8), wood)
	VMesh.add_box(parent, Vector3(1.2, 0.5, 1.2), Vector3(0, 1.1, 1.0), VMesh.mat(Color(0.45, 0.6, 0.2), 0.95))
	_wheels(parent, 0.5, 0.1, 0.78, [0.9])
	var dk := VMesh.mat(Color(0.45, 0.4, 0.36), 0.9)
	VMesh.add_box(parent, Vector3(0.45, 0.6, 1.1), Vector3(0, 0.95, -1.4), dk, true)
	VMesh.add_box(parent, Vector3(0.3, 0.4, 0.5), Vector3(0, 1.4, -2.0), dk)
	for sx in [-1.0, 1.0]:
		VMesh.add_box(parent, Vector3(0.1, 0.7, 0.1), Vector3(sx * 0.15, 0.35, -1.0), dk)
		VMesh.add_box(parent, Vector3(0.1, 0.7, 0.1), Vector3(sx * 0.15, 0.35, -1.8), dk)
	VMesh.add_box(parent, Vector3(0.06, 0.06, 1.6), Vector3(0.3, 0.9, -0.6), wood)
	VMesh.add_box(parent, Vector3(0.06, 0.06, 1.6), Vector3(-0.3, 0.9, -0.6), wood)
