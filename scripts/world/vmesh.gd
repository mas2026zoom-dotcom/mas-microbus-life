class_name VMesh
extends RefCounted
## Procedural mesh helpers for rounded vehicle bodies (v0.3).
## A "loft" is a chain of chamfered-rectangle rings along Z, which gives cars,
## microbuses and trucks real rounded silhouettes instead of plain boxes.
## ring = {z, hw, y0, y1, tw (top half width), ch (chamfer), yo (optional bottom lift)}

static var _cache: Dictionary = {}

static func _profile(r: Dictionary) -> Array:
	var hw: float = r["hw"]
	var tw: float = r.get("tw", hw)
	var y0: float = r["y0"]
	var y1: float = r["y1"]
	var ch: float = minf(float(r.get("ch", 0.1)), (y1 - y0) * 0.45)
	ch = minf(ch, tw * 0.9)
	var z: float = r["z"]
	# going around the section, seen from the front
	return [
		Vector3(-hw + ch, y0, z), Vector3(hw - ch, y0, z),
		Vector3(hw, y0 + ch, z), Vector3(tw, y1 - ch, z),
		Vector3(tw - ch, y1, z), Vector3(-tw + ch, y1, z),
		Vector3(-tw, y1 - ch, z), Vector3(-hw, y0 + ch, z),
	]

## Build an ArrayMesh from the rings (front ring first, i.e. most negative Z).
static func loft(rings: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var profs: Array = []
	for r in rings:
		profs.append(_profile(r))
	var n := 8
	for i in range(profs.size() - 1):
		var a: Array = profs[i]
		var b: Array = profs[i + 1]
		for k in range(n):
			var k2 := (k + 1) % n
			# two triangles per quad, clockwise = front face in Godot
			st.add_vertex(a[k])
			st.add_vertex(b[k])
			st.add_vertex(b[k2])
			st.add_vertex(a[k])
			st.add_vertex(b[k2])
			st.add_vertex(a[k2])
	# end caps
	var f: Array = profs[0]
	var l: Array = profs[profs.size() - 1]
	for k in range(1, n - 1):
		st.add_vertex(f[0])
		st.add_vertex(f[k])
		st.add_vertex(f[k + 1])
		st.add_vertex(l[0])
		st.add_vertex(l[k + 1])
		st.add_vertex(l[k])
	st.generate_normals()
	return st.commit()

static func mat(c: Color, rough: float = 0.5, metal: float = 0.0, emissive: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	m.metallic_specular = 0.6
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emissive > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emissive
	return m

static func add_mesh(parent: Node, mesh: Mesh, m: Material, pos: Vector3 = Vector3.ZERO, shadow: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func add_box(parent: Node, size: Vector3, pos: Vector3, m: Material, shadow: bool = false) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	return add_mesh(parent, bm, m, pos, shadow)

## Cylinder lying along X (wheels, round lights).
static func add_disc(parent: Node, radius: float, width: float, pos: Vector3, m: Material, segs: int = 16) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = width
	cm.radial_segments = segs
	cm.rings = 1
	var mi := add_mesh(parent, cm, m, pos)
	mi.rotation_degrees.z = 90.0
	return mi

## A full wheel: tyre, rim, hub cap. Rotates around X when spun.
static func wheel(radius: float, width: float) -> Node3D:
	var w := Node3D.new()
	var tyre := mat(Color(0.05, 0.05, 0.055), 0.95)
	var rim := mat(Color(0.72, 0.74, 0.78), 0.3, 0.7)
	add_disc(w, radius, width, Vector3.ZERO, tyre, 18)
	add_disc(w, radius * 0.62, width + 0.02, Vector3.ZERO, rim, 12)
	add_disc(w, radius * 0.25, width + 0.04, Vector3.ZERO, mat(Color(0.3, 0.3, 0.33), 0.4, 0.6), 8)
	return w

## Bevelled pillar-less rounded box (shortcut for a one-ring-pair loft).
static func rounded_box(size: Vector3, ch: float = 0.08) -> ArrayMesh:
	var hw := size.x * 0.5
	return loft([
		{"z": -size.z * 0.5, "hw": hw * 0.9, "y0": -size.y * 0.5, "y1": size.y * 0.5, "ch": ch},
		{"z": -size.z * 0.5 + ch, "hw": hw, "y0": -size.y * 0.5, "y1": size.y * 0.5, "ch": ch},
		{"z": size.z * 0.5 - ch, "hw": hw, "y0": -size.y * 0.5, "y1": size.y * 0.5, "ch": ch},
		{"z": size.z * 0.5, "hw": hw * 0.9, "y0": -size.y * 0.5, "y1": size.y * 0.5, "ch": ch},
	])
