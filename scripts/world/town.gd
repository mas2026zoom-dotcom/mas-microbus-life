class_name Town
extends Node3D
## One small procedurally-built town (spec section 3): internal streets,
## homes, a main station (موقف), a fuel station, palms and a name sign.
## Each town gets a slightly different character from its seed.

const T_BLOCK := 60.0
const T_ROAD := 11.0

var town_name := ""
var station_pos := Vector3.ZERO
var _rng := RandomNumberGenerator.new()

func setup(tname: String, pos: Vector3, blocks: int, seed_value: int, city: City) -> void:
	town_name = tname
	position = pos
	_rng.seed = seed_value
	var walk := _tex_mat(Color(0.78, 0.75, 0.7), GameTextures.sidewalk(), 0.3125, 0.95)
	var asphalt := _tex_mat(Color(0.24, 0.24, 0.26), GameTextures.asphalt(), 0.25, 0.9)
	var white := MicrobusBuilder.mat(Color(0.92, 0.92, 0.92), 0.6)
	var n := blocks  # streets per axis
	var span := T_BLOCK * float(n - 1)
	# streets with sidewalks
	for i in range(n):
		var c: float = float(i) * T_BLOCK
		_solid(Vector3(T_ROAD, 0.4, span + T_ROAD), Vector3(c, -0.18, span * 0.5), asphalt, 0.0, "road")
		_solid(Vector3(span + T_ROAD, 0.4, T_ROAD), Vector3(span * 0.5, -0.17, c), asphalt, 0.0, "road")
		_solid(Vector3(2.0, 0.2, span + T_ROAD), Vector3(c - T_ROAD * 0.5 - 1.0, -0.08, span * 0.5), walk, 0.0, "sidewalk")
		_solid(Vector3(span + T_ROAD, 0.2, 2.0), Vector3(span * 0.5, -0.08, c + T_ROAD * 0.5 + 1.0), walk, 0.0, "sidewalk")
	# street markings: edge lines + centre dashes (one MultiMesh for the dashes)
	var dash_t: Array = []
	for i in range(n):
		var c: float = float(i) * T_BLOCK
		for s in [-1.0, 1.0]:
			_mesh_box(Vector3(0.2, 0.02, span), Vector3(c + s * (T_ROAD * 0.5 - 0.5), 0.03, span * 0.5), white)
			_mesh_box(Vector3(span, 0.02, 0.2), Vector3(span * 0.5, 0.03, c + s * (T_ROAD * 0.5 - 0.5)), white)
		var t2: float = 8.0
		while t2 < span - 8.0:
			dash_t.append(Transform3D(Basis(), Vector3(c, 0.03, t2)))
			dash_t.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(t2, 0.03, c)))
			t2 += 9.0
	if not dash_t.is_empty():
		var dm := BoxMesh.new()
		dm.size = Vector3(0.2, 0.02, 3.0)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = dm
		mm.instance_count = dash_t.size()
		for k in range(dash_t.size()):
			mm.set_instance_transform(k, dash_t[k])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = white
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
	# homes: straight rows along every street frontage (v0.2 redesign)
	var palettes := [Color(0.95, 0.88, 0.72), Color(0.78, 0.5, 0.36), Color(0.9, 0.85, 0.8), Color(0.72, 0.84, 0.9), Color(0.86, 0.7, 0.55), Color(0.75, 0.8, 0.65)]
	var house_mats: Array = []
	for c2 in palettes:
		house_mats.append(_tex_mat(c2, GameTextures.facade(house_mats.size()), 0.15625, 0.95))
	var shop_mat := _tex_mat(Color(0.95, 0.9, 0.8), GameTextures.shop(), 0.3125, 0.9)
	var parapet := MicrobusBuilder.mat(Color(0.5, 0.42, 0.35), 0.95)
	for i3 in range(n):
		var c3: float = float(i3) * T_BLOCK
		for side3 in [-1.0, 1.0]:
			_house_row(c3, side3, true, span, house_mats, parapet, shop_mat)
			_house_row(c3, side3, false, span, house_mats, parapet, shop_mat)
	# palms along the first street
	for t in range(0, int(span) + 1, 30):
		_palm(Vector3(-T_ROAD * 0.5 - 2.5, 0, float(t)))
	# station yard on block (0,0)
	var sc := Vector3(T_BLOCK * 0.5 - T_BLOCK * 0.0, 0, T_BLOCK * 0.5) - Vector3(T_BLOCK * 0.5, 0, T_BLOCK * 0.5) + Vector3(T_BLOCK * 0.5, 0, T_BLOCK * 0.5)
	sc = Vector3(T_BLOCK * 0.5, 0, T_BLOCK * 0.5)
	station_pos = pos + sc
	var concrete := MicrobusBuilder.mat(Color(0.62, 0.62, 0.6), 0.95)
	_solid(Vector3(34.0, 0.2, 34.0), sc + Vector3(0, -0.1, 0), concrete, 0.0, "road")
	var blue := MicrobusBuilder.mat(Color(0.1, 0.3, 0.6), 0.6)
	_solid(Vector3(10.0, 0.35, 5.0), sc + Vector3(0, 3.0, -10.0), blue, 0.0, "obstacle")
	for sx in [-4.4, 4.4]:
		for sz in [-2.0, 2.0]:
			_solid(Vector3(0.3, 3.0, 0.3), sc + Vector3(sx, 1.5, -10.0 + sz), white)
	var sign := Label3D.new()
	sign.text = "موقف " + tname
	sign.font_size = 110
	sign.pixel_size = 0.02
	sign.modulate = Color(1, 1, 1)
	sign.position = sc + Vector3(0, 4.6, -10.0)
	sign.font = load("res://fonts/Cairo.ttf")
	add_child(sign)
	# town entrance name sign, tall and visible from the highway
	var big := Label3D.new()
	big.text = tname
	big.font_size = 220
	big.pixel_size = 0.03
	big.modulate = Color(0.2, 0.9, 0.4)
	big.position = Vector3(0, 12.0, 0)
	big.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	big.font = load("res://fonts/Cairo.ttf")
	add_child(big)
	# fuel station registered with the city's fuel areas
	var fa := Area3D.new()
	fa.position = Vector3(span + 12.0, 1.5, span * 0.5)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(16.0, 4.0, 16.0)
	cs.shape = bs
	fa.add_child(cs)
	add_child(fa)
	fa.add_to_group("fuel_area")
	city.fuel_areas.append(fa)
	# small canopy so the fuel station is visible
	_solid(Vector3(10.0, 0.4, 8.0), Vector3(span + 12.0, 3.6, span * 0.5), MicrobusBuilder.mat(Color(0.9, 0.2, 0.15), 0.7), 0.0, "obstacle")

func _tex_mat(c: Color, tex: Texture2D, uv_scale: float, rough: float = 0.95) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.albedo_texture = tex
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * uv_scale
	m.roughness = rough
	return m

func _mesh_box(size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 650.0
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	add_child(mi)

## A straight row of small houses along one side of one street. vertical:
## the street runs along Z at x = c; otherwise along X at z = c.
func _house_row(c: float, side: float, vertical: bool, span: float, mats: Array, parapet: Material, shop_mat: Material) -> void:
	var t: float = 8.0
	while t < span - 6.0:
		var w := _rng.randf_range(7.0, 13.0)
		var dep := _rng.randf_range(6.0, 10.0)
		var h := _rng.randf_range(3.5, 12.0)
		var along := t + w * 0.5
		t += w + _rng.randf_range(2.0, 5.0)
		# keep the station block (0,0) clear
		if c == 0.0 and side > 0.0 and along < 56.0:
			continue
		var off: float = side * (T_ROAD * 0.5 + 1.5 + dep * 0.5)
		var pos := Vector3(c + off, h * 0.5, along) if vertical else Vector3(along, h * 0.5, c + off)
		var sz := Vector3(dep, h, w) if vertical else Vector3(w, h, dep)
		_solid(sz, pos, mats[_rng.randi() % mats.size()], 0.0, "building", 650.0)
		_mesh_box(Vector3(sz.x + 0.3, 0.6, sz.z + 0.3), pos + Vector3(0, h * 0.5 + 0.25, 0), parapet)
		if _rng.randf() < 0.3:
			var fw: float = w * 0.85
			if vertical:
				_mesh_box(Vector3(0.28, 2.6, fw), Vector3(pos.x - side * (dep * 0.5 + 0.06), 1.3, pos.z), shop_mat)
			else:
				_mesh_box(Vector3(fw, 2.6, 0.28), Vector3(pos.x, 1.3, pos.z - side * (dep * 0.5 + 0.06)), shop_mat)

func _solid(size: Vector3, pos: Vector3, mat: Material, y_rot: float = 0.0, layer_name: String = "", visible_range: float = 0.0) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.position = pos
	b.rotation.y = y_rot
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	if visible_range > 0.0:
		mi.visibility_range_end = visible_range
		mi.visibility_range_end_margin = 20.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	b.add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	if layer_name != "":
		b.add_to_group(layer_name)
	add_child(b)
	return b

func _palm(p: Vector3) -> void:
	var trunk := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.12
	cyl.bottom_radius = 0.18
	cyl.height = 5.0
	trunk.mesh = cyl
	trunk.position = p + Vector3(0, 2.5, 0)
	trunk.material_override = MicrobusBuilder.mat(Color(0.45, 0.32, 0.2), 0.95)
	trunk.visibility_range_end = 300.0
	trunk.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	add_child(trunk)
	for a in range(6):
		var leaf := MeshInstance3D.new()
		var lb := BoxMesh.new()
		lb.size = Vector3(0.15, 0.05, 2.4)
		leaf.mesh = lb
		leaf.visibility_range_end = 300.0
		leaf.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		var ang := float(a) * TAU / 6.0
		leaf.position = p + Vector3(cos(ang) * 1.0, 5.1, sin(ang) * 1.0)
		leaf.rotation = Vector3(0.0, -ang + PI * 0.5, -0.5)
		leaf.material_override = MicrobusBuilder.mat(Color(0.15, 0.5, 0.2), 0.9)
		add_child(leaf)
