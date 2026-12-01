class_name City
extends Node3D
## Phase 2: first district of Damanhur (دمنهور). A grid of main and side
## streets with intersections, sidewalks, Egyptian buildings, a microbus
## station (موقف), a fuel station, traffic lights, lamps, palms and signs.
## Road graph doubles as NPC lane data and minimap vector data.

const BLOCK := 90.0            # distance between intersections
const GRID := 4                # blocks per axis (GRID+1 nodes)
const ROAD_WIDTH := 14.0
const SIDEWALK_W := 3.0

var spawn_transform: Transform3D
var station_area: Area3D
var station_center: Vector3
var sun: DirectionalLight3D
var env: Environment
var traffic_lights: Array = []
var fuel_areas: Array = []
var _rng := RandomNumberGenerator.new()
var _wall_materials: Array = []
var _nodes: Array = []         # Vector3 per grid node

func _ready() -> void:
	_rng.seed = 44
	_build_environment()
	_build_ground()
	_build_roads()
	_build_buildings()
	_build_trees_and_lamps()
	_build_station()
	_build_fuel_station()
	_build_traffic_lights()
	_build_signs()

func node_pos(i: int, j: int) -> Vector3:
	return Vector3(float(i) * BLOCK, 0.0, float(j) * BLOCK)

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

func _multimesh(mesh: Mesh, transforms: Array, m: Material) -> void:
	if transforms.is_empty():
		return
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

func _tex_mat(c: Color, tex: Texture2D, uv_scale: float, rough: float = 0.95) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.albedo_texture = tex
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * uv_scale
	m.roughness = rough
	return m

# ------------------------------------------------------------ environment
func _build_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.19, 0.46, 0.86)
	sky_mat.sky_horizon_color = Color(0.74, 0.85, 0.94)
	sky_mat.ground_horizon_color = Color(0.82, 0.84, 0.78)
	sky_mat.ground_bottom_color = Color(0.48, 0.52, 0.4)
	sky_mat.sun_angle_max = 30.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.18
	env.adjustment_contrast = 1.08
	env.fog_enabled = true
	env.fog_light_color = Color(0.78, 0.84, 0.9)
	env.fog_density = 0.0011
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, 35.0, 0.0)
	sun.light_color = Color(1.0, 0.96, 0.87)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 110.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)

func _build_ground() -> void:
	var m := _tex_mat(Color(0.42, 0.5, 0.28), GameTextures.grass(), 0.125, 1.0)
	var g := _solid(Vector3(4000, 2, 4000), Vector3(BLOCK * GRID * 0.5, -1.03, BLOCK * GRID * 0.5), m, 0.0, "ground")
	var pm := PhysicsMaterial.new()
	pm.friction = 1.0
	g.physics_material_override = pm

# ------------------------------------------------------------ roads
func _build_roads() -> void:
	var asphalt := _tex_mat(Color(0.24, 0.24, 0.26), GameTextures.asphalt(), 0.25, 0.95)
	var white := MicrobusBuilder.mat(Color(0.92, 0.92, 0.9), 0.8)
	var walk := _tex_mat(Color(0.75, 0.72, 0.67), GameTextures.sidewalk(), 0.3125, 0.95)
	var span: float = BLOCK * GRID
	var center: float = span * 0.5
	# one long slab per street, plus a sidewalk strip on each side
	for i in range(GRID + 1):
		var c: float = float(i) * BLOCK
		# street along Z at x = c
		_solid(Vector3(ROAD_WIDTH, 0.5, span + ROAD_WIDTH), Vector3(c, -0.23, center), asphalt, 0.0, "road")
		_mesh_only(_box(0.22, 0.01, span), Vector3(c - ROAD_WIDTH * 0.5 + 0.6, 0.032, center), white)
		_mesh_only(_box(0.22, 0.01, span), Vector3(c + ROAD_WIDTH * 0.5 - 0.6, 0.032, center), white)
		_solid(Vector3(SIDEWALK_W, 0.24, span + ROAD_WIDTH), Vector3(c - ROAD_WIDTH * 0.5 - SIDEWALK_W * 0.5, 0.0 - 0.1, center), walk, 0.0, "sidewalk")
		_solid(Vector3(SIDEWALK_W, 0.24, span + ROAD_WIDTH), Vector3(c + ROAD_WIDTH * 0.5 + SIDEWALK_W * 0.5, 0.0 - 0.1, center), walk, 0.0, "sidewalk")
		# street along X at z = c
		_solid(Vector3(span + ROAD_WIDTH, 0.5, ROAD_WIDTH), Vector3(center, -0.22, c), asphalt, 0.0, "road")
		_mesh_only(_box(span, 0.01, 0.22), Vector3(center, 0.033, c - ROAD_WIDTH * 0.5 + 0.6), white)
		_mesh_only(_box(span, 0.01, 0.22), Vector3(center, 0.033, c + ROAD_WIDTH * 0.5 - 0.6), white)
		_solid(Vector3(span + ROAD_WIDTH, 0.24, SIDEWALK_W), Vector3(center, 0.0 - 0.1, c - ROAD_WIDTH * 0.5 - SIDEWALK_W * 0.5), walk, 0.0, "sidewalk")
		_solid(Vector3(span + ROAD_WIDTH, 0.24, SIDEWALK_W), Vector3(center, 0.0 - 0.1, c + ROAD_WIDTH * 0.5 + SIDEWALK_W * 0.5), walk, 0.0, "sidewalk")
	# intersection discs
	var disc := CylinderMesh.new()
	disc.top_radius = ROAD_WIDTH * 0.5
	disc.bottom_radius = ROAD_WIDTH * 0.5
	disc.height = 0.5
	for i in range(GRID + 1):
		for j in range(GRID + 1):
			var n := node_pos(i, j)
			_nodes.append(n)
			var db := StaticBody3D.new()
			db.add_to_group("road")
			db.position = n + Vector3(0, -0.21, 0)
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
	# dashed centre lines on main streets (every other street)
	var dash_mesh := BoxMesh.new()
	dash_mesh.size = Vector3(0.25, 0.01, 3.0)
	var dashes: Array = []
	for i in range(0, GRID + 1, 2):
		var c: float = float(i) * BLOCK
		var t: float = 12.0
		while t < span - 8.0:
			if _near_intersection(Vector3(c, 0, t)) > 10.0:
				dashes.append(Transform3D(Basis(), Vector3(c, 0.034, t)))
			if _near_intersection(Vector3(t, 0, c)) > 10.0:
				dashes.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(t, 0.034, c)))
			t += 9.0
	_multimesh(dash_mesh, dashes, white)
	# spawn: right-hand lane of the first street, heading +Z
	spawn_transform = Transform3D(Basis(Vector3.UP, PI), Vector3(3.2, 1.0, 30.0))

func _box(w: float, h: float, d: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(w, h, d)
	return b

func _near_intersection(p: Vector3) -> float:
	var best := 1e9
	for n in _nodes:
		best = minf(best, Vector2(p.x - n.x, p.z - n.z).length())
	return best

# ------------------------------------------------------------ buildings
func _build_buildings() -> void:
	# Egyptian street palette: cream, brick, pastel, white
	var tints := [Color(0.95, 0.88, 0.72), Color(0.78, 0.48, 0.34), Color(0.95, 0.82, 0.82), Color(0.72, 0.84, 0.92), Color(0.94, 0.93, 0.84), Color(0.86, 0.68, 0.5), Color(0.68, 0.78, 0.6), Color(0.9, 0.76, 0.6)]
	for c in tints:
		_wall_materials.append(_tex_mat(c, GameTextures.facade(_wall_materials.size()), 0.15625, 0.95))
	var shop_tints := [Color(0.95, 0.9, 0.8), Color(0.85, 0.85, 0.9), Color(0.9, 0.85, 0.75)]
	var shop_mats: Array = []
	for c in shop_tints:
		shop_mats.append(_tex_mat(c, GameTextures.shop(), 0.3125, 0.9))
	var parapet := MicrobusBuilder.mat(Color(0.45, 0.38, 0.32), 0.95)
	# fill each block's inner edges with buildings; keep block (0,0) clear for
	# the microbus station and the fuel station block clear too
	for bi in range(GRID):
		for bj in range(GRID):
			if bi == 0 and bj == 0:
				continue  # موقف دمنهور
			if bi == GRID - 1 and bj == 0:
				continue  # fuel station block
			var bx: float = float(bi) * BLOCK
			var bz: float = float(bj) * BLOCK
			# buildings along the block's west and south street frontage
			var t: float = 14.0
			while t < BLOCK - 10.0:
				var w: float = _rng.randf_range(12.0, 18.0)
				var dep: float = _rng.randf_range(10.0, 16.0)
				var h: float = _rng.randf_range(9.0, 27.0)
				var off: float = ROAD_WIDTH * 0.5 + SIDEWALK_W + 1.0 + dep * 0.5
				var mat: StandardMaterial3D = _wall_materials[_rng.randi() % _wall_materials.size()]
				_dressed_building(Vector3(bx + t, 0, bz + off), Vector3(w, h, dep), mat, parapet, shop_mats, 0)
				var h2: float = _rng.randf_range(9.0, 24.0)
				var w2: float = _rng.randf_range(10.0, 16.0)
				_dressed_building(Vector3(bx + off, 0, bz + t), Vector3(dep, h2, w2), _wall_materials[_rng.randi() % _wall_materials.size()], parapet, shop_mats, 1)
				t += _rng.randf_range(24.0, 32.0)

## One building plus its dressing: roof parapet and a street-level shopfront
## strip facing the street. face: 0 = front is -Z, 1 = front is -X.
func _dressed_building(base: Vector3, size: Vector3, mat: Material, parapet: Material, shop_mats: Array, face: int) -> void:
	_solid(size, base + Vector3(0, size.y * 0.5, 0), mat, 0.0, "obstacle", 320.0)
	_mesh_only(_box(size.x + 0.35, 0.7, size.z + 0.35), base + Vector3(0, size.y + 0.3, 0), parapet)
	if _rng.randf() < 0.55:
		var sm: Material = shop_mats[_rng.randi() % shop_mats.size()]
		if face == 0:
			_mesh_only(_box(size.x * 0.92, 3.0, 0.28), base + Vector3(0, 1.5, -size.z * 0.5 - 0.06), sm)
		else:
			_mesh_only(_box(0.28, 3.0, size.z * 0.92), base + Vector3(-size.x * 0.5 - 0.06, 1.5, 0), sm)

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
	var span: float = BLOCK * GRID
	for i in range(GRID + 1):
		var c: float = float(i) * BLOCK
		var t: float = 20.0
		while t < span - 10.0:
			if _near_intersection(Vector3(c, 0, t)) > 20.0:
				var p := Vector3(c + ROAD_WIDTH * 0.5 + SIDEWALK_W * 0.5, 0, t)
				trunks.append(Transform3D(Basis(), p + Vector3(0, 3.5, 0)))
				for k in range(6):
					var b := Basis(Vector3.UP, TAU * float(k) / 6.0) * Basis(Vector3.RIGHT, deg_to_rad(18.0))
					leaves.append(Transform3D(b, p + Vector3(0, 7.0, 0) + b * Vector3(0, 0, -2.0)))
				var cs := CollisionShape3D.new()
				var cyl := CylinderShape3D.new()
				cyl.radius = 0.3
				cyl.height = 7.0
				cs.shape = cyl
				cs.position = p + Vector3(0, 3.5, 0)
				body.add_child(cs)
			t += _rng.randf_range(30.0, 48.0)
		t = 30.0
		while t < span - 10.0:
			poles.append(Transform3D(Basis(), Vector3(c - ROAD_WIDTH * 0.5 - 1.2, 4.0, t)))
			t += 60.0
	_multimesh(trunk_mesh, trunks, MicrobusBuilder.mat(Color(0.42, 0.3, 0.2), 1.0))
	_multimesh(leaf_mesh, leaves, MicrobusBuilder.mat(Color(0.2, 0.45, 0.18), 0.9))
	_multimesh(pole_mesh, poles, MicrobusBuilder.mat(Color(0.35, 0.35, 0.38), 0.7))

# ------------------------------------------------------------ microbus station (موقف دمنهور)
func _build_station() -> void:
	var c := Vector3(45, 0, 45)   # centre of block (0,0)
	station_center = c
	var concrete := MicrobusBuilder.mat(Color(0.62, 0.62, 0.6), 0.95)
	var blue := MicrobusBuilder.mat(Color(0.1, 0.3, 0.6), 0.6)
	var white := MicrobusBuilder.mat(Color(0.95, 0.95, 0.95), 0.6)
	# open paved yard
	_solid(Vector3(58.0, 0.2, 58.0), c + Vector3(0, -0.12, 0), concrete, 0.0, "road")
	# waiting shelter: roof on 4 poles + benches
	_solid(Vector3(14.0, 0.4, 6.0), c + Vector3(0, 3.4, -18.0), blue, 0.0, "obstacle")
	for sx in [-6.0, 6.0]:
		for sz in [-2.4, 2.4]:
			_solid(Vector3(0.35, 3.4, 0.35), c + Vector3(sx, 1.7, -18.0 + sz), white)
	_solid(Vector3(10.0, 0.5, 1.2), c + Vector3(0, 0.6, -18.0), MicrobusBuilder.mat(Color(0.5, 0.35, 0.2), 0.9))
	# bays where microbuses load (marked lanes on the yard)
	var bay := MicrobusBuilder.mat(Color(0.95, 0.85, 0.2), 0.8)
	for k in range(4):
		_mesh_only(_box(0.2, 0.01, 22.0), c + Vector3(-13.5 + float(k) * 9.0, 0.02, 8.0), bay)
	var sign := Label3D.new()
	sign.text = "موقف دمنهور"
	sign.font_size = 120
	sign.pixel_size = 0.02
	sign.modulate = Color(1, 1, 1)
	sign.position = c + Vector3(0, 5.2, -18.0)
	sign.font = load("res://fonts/Cairo.ttf")
	add_child(sign)
	station_area = Area3D.new()
	station_area.position = c + Vector3(0, 1.5, 8.0)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(40.0, 4.0, 34.0)
	cs.shape = bs
	station_area.add_child(cs)
	add_child(station_area)

# ------------------------------------------------------------ fuel station
func _build_fuel_station() -> void:
	var c := Vector3(BLOCK * GRID - 45.0, 0, 45.0)  # block (GRID-1, 0)
	var concrete := MicrobusBuilder.mat(Color(0.62, 0.62, 0.6), 0.95)
	var red := MicrobusBuilder.mat(Color(0.8, 0.1, 0.1), 0.5)
	var white := MicrobusBuilder.mat(Color(0.95, 0.95, 0.95), 0.6)
	_solid(Vector3(30.0, 0.2, 22.0), c + Vector3(0, -0.12, 0), concrete, 0.0, "road")
	_solid(Vector3(18.0, 0.5, 8.0), c + Vector3(0, 5.2, 0), red, 0.0, "obstacle")
	for sx in [-3.2, 3.2]:
		for sz in [-8.0, 8.0]:
			_solid(Vector3(0.5, 5.0, 0.5), c + Vector3(sx, 2.5, sz), white)
	for i in range(3):
		_solid(Vector3(0.7, 1.5, 0.5), c + Vector3(0, 0.75, -5.0 + float(i) * 5.0), MicrobusBuilder.mat(Color(0.95, 0.8, 0.1), 0.5))
	_solid(Vector3(14.0, 4.0, 5.0), c + Vector3(8.0, 2.0, 0), _wall_materials[0])
	var sign_label := Label3D.new()
	sign_label.text = "محطة بنزين"
	sign_label.font_size = 110
	sign_label.pixel_size = 0.016
	sign_label.position = c + Vector3(0, 6.6, 0)
	sign_label.rotation.y = -PI * 0.5
	sign_label.font = load("res://fonts/Cairo.ttf")
	sign_label.modulate = Color(1, 0.9, 0.2)
	add_child(sign_label)
	var fa := Area3D.new()
	fa.position = c + Vector3(0, 1.5, 0)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(20.0, 4.0, 12.0)
	cs.shape = bs
	fa.add_child(cs)
	add_child(fa)
	fa.add_to_group("fuel_area")
	fuel_areas.append(fa)

# ------------------------------------------------------------ traffic lights
func _build_traffic_lights() -> void:
	# major intersections: inner 2x2, with staggered timing (section 11)
	var idx := 0
	for i in [1, 2]:
		for j in [1, 2]:
			var tl := TrafficLight.new()
			tl.position = node_pos(i, j)
			tl.offset = float(idx) * 8.75   # stagger the four lights
			add_child(tl)
			traffic_lights.append(tl)
			idx += 1

# ------------------------------------------------------------ signs
func _build_signs() -> void:
	var grey := MicrobusBuilder.mat(Color(0.6, 0.6, 0.6), 0.95)
	var span: float = BLOCK * GRID
	var signs := [[Vector3(3.2 + 9.0, 0, 20.0), 0.0, "دمنهور"], [Vector3(span - 3.2 - 9.0, 0, span - 20.0), PI, "أبو حمص"], [Vector3(20.0, 0, span - 3.2 - 9.0), PI * 0.5, "كفر الدوار"]]
	for s in signs:
		var pos: Vector3 = s[0]
		var yw: float = s[1]
		_solid(Vector3(0.15, 3.0, 0.15), pos + Vector3(0, 1.5, 0), grey, yw)
		var board := _solid(Vector3(3.6, 1.2, 0.12), pos + Vector3(0, 3.2, 0), MicrobusBuilder.mat(Color(0.05, 0.4, 0.2), 0.6), yw)
		var lb := Label3D.new()
		lb.text = s[2]
		lb.font_size = 96
		lb.pixel_size = 0.012
		lb.modulate = Color(1, 1, 1)
		lb.position = Vector3(0, 0, 0.07)
		lb.font = load("res://fonts/Cairo.ttf")
		board.add_child(lb)

## True when the bus sits inside any fuel station area.
func in_fuel_area(bus: Node3D) -> bool:
	for a in fuel_areas:
		if a.overlaps_body(bus):
			return true
	return false

## Vector data for the minimap.
func map_data() -> Dictionary:
	var roads: Array = []
	var span: float = BLOCK * GRID
	for i in range(GRID + 1):
		var c: float = float(i) * BLOCK
		roads.append([Vector3(c, 0, 0), Vector3(c, 0, span)])
		roads.append([Vector3(0, 0, c), Vector3(span, 0, c)])
	return {
		"roads": roads, "road_width": ROAD_WIDTH,
		"pois": [
			{"pos": station_center, "kind": "station", "label": "موقف دمنهور"},
			{"pos": Vector3(BLOCK * GRID - 45.0, 0, 45.0), "kind": "fuel", "label": "بنزين"},
		],
	}
