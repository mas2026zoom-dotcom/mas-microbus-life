class_name NpcVehicle
extends AnimatableBody3D
## One NPC vehicle (section 12): follows the right-hand lane of city streets,
## slows in congestion, stops at red lights and behind the vehicle ahead.
## Visual variety: private car, taxi, microbus, tuktuk, truck.

const TYPES := {
	"car": {"size": Vector3(1.8, 1.3, 4.2), "speed": 13.0, "colors": [Color(0.7, 0.1, 0.1), Color(0.1, 0.2, 0.6), Color(0.85, 0.85, 0.85), Color(0.2, 0.2, 0.2), Color(0.9, 0.6, 0.1)]},
	"taxi": {"size": Vector3(1.8, 1.3, 4.2), "speed": 12.0, "colors": [Color(0.92, 0.92, 0.92)]},
	"microbus": {"size": Vector3(2.0, 2.2, 5.0), "speed": 11.0, "colors": [Color(0.9, 0.9, 0.88)]},
	"tuktuk": {"size": Vector3(1.4, 1.6, 2.6), "speed": 8.0, "colors": [Color(0.1, 0.35, 0.6), Color(0.75, 0.1, 0.1)]},
	"truck": {"size": Vector3(2.2, 2.6, 7.0), "speed": 9.0, "colors": [Color(0.5, 0.5, 0.55), Color(0.35, 0.45, 0.3)]},
}

var kind: String = "car"
var cruise_ms: float = 12.0
var speed_ms: float = 0.0
var blocked: bool = false          # set by the manager (red light / vehicle ahead)

func setup(k: String, rng: RandomNumberGenerator) -> void:
	kind = k
	var t: Dictionary = TYPES[k]
	cruise_ms = float(t["speed"]) * rng.randf_range(0.85, 1.15)
	var col: Color = t["colors"][rng.randi() % t["colors"].size()]
	var sz: Vector3 = t["size"]
	var body_mat := MicrobusBuilder.mat(col, 0.55)
	var dark := MicrobusBuilder.mat(Color(0.08, 0.09, 0.12), 0.4)
	var glass := MicrobusBuilder.mat(Color(0.16, 0.24, 0.32), 0.15)
	var tyre := MicrobusBuilder.mat(Color(0.06, 0.06, 0.07), 0.95)
	var headl := MicrobusBuilder.mat(Color(1.0, 0.98, 0.85), 0.3, 0.9)
	var taill := MicrobusBuilder.mat(Color(0.85, 0.08, 0.06), 0.4, 0.7)
	if k == "tuktuk":
		# 3-wheeler: rear box, open cabin, canvas roof, single front wheel
		MicrobusBuilder.box(self, "body", Vector3(sz.x, 0.5, sz.z), Vector3(0, 0.55, 0), body_mat)
		MicrobusBuilder.box(self, "back", Vector3(sz.x, 0.7, 0.5), Vector3(0, 1.05, sz.z * 0.32), body_mat)
		MicrobusBuilder.box(self, "roof", Vector3(sz.x + 0.06, 0.1, sz.z * 0.95), Vector3(0, sz.y + 0.3, 0.05), dark)
		MicrobusBuilder.box(self, "shield", Vector3(sz.x * 0.9, 0.5, 0.06), Vector3(0, 1.25, -sz.z * 0.32), glass)
		MicrobusBuilder.box(self, "wheel_f", Vector3(0.14, 0.5, 0.5), Vector3(0, 0.28, -sz.z * 0.42), tyre)
		for sx in [-1.0, 1.0]:
			MicrobusBuilder.box(self, "wheel_r", Vector3(0.14, 0.5, 0.5), Vector3(sx * (sz.x * 0.5 - 0.05), 0.28, sz.z * 0.3), tyre)
		MicrobusBuilder.box(self, "head", Vector3(0.2, 0.14, 0.06), Vector3(0, 0.75, -sz.z * 0.5), headl)
	else:
		MicrobusBuilder.box(self, "body", sz, Vector3(0, sz.y * 0.5 + 0.25, 0), body_mat)
		# glass band
		MicrobusBuilder.box(self, "glass", Vector3(sz.x * 0.9, 0.42, sz.z * 0.55), Vector3(0, sz.y + 0.32, -0.15), glass)
		if k == "taxi":
			MicrobusBuilder.box(self, "stripe", Vector3(sz.x + 0.02, 0.25, sz.z * 0.8), Vector3(0, sz.y * 0.5 + 0.25, 0), dark)
			MicrobusBuilder.box(self, "sign", Vector3(0.5, 0.18, 0.3), Vector3(0, sz.y + 0.68, -0.15), MicrobusBuilder.mat(Color(0.95, 0.8, 0.1), 0.5, 0.4))
		if k == "truck":
			MicrobusBuilder.box(self, "cab", Vector3(sz.x * 0.9, 1.2, 1.6), Vector3(0, sz.y * 0.5 + 0.95, -sz.z * 0.38), body_mat)
			MicrobusBuilder.box(self, "shield", Vector3(sz.x * 0.8, 0.5, 0.08), Vector3(0, sz.y * 0.5 + 1.35, -sz.z * 0.38 - 0.82), glass)
		# wheels
		for sx in [-1.0, 1.0]:
			for szz in [-1.0, 1.0]:
				MicrobusBuilder.box(self, "wheel", Vector3(0.22, 0.55, 0.55), Vector3(sx * (sz.x * 0.5 - 0.02), 0.28, szz * (sz.z * 0.5 - 0.75)), tyre)
		# lights
		for sx in [-1.0, 1.0]:
			MicrobusBuilder.box(self, "head", Vector3(0.28, 0.16, 0.06), Vector3(sx * (sz.x * 0.5 - 0.35), 0.55, -sz.z * 0.5 - 0.03), headl)
			MicrobusBuilder.box(self, "tail", Vector3(0.28, 0.14, 0.06), Vector3(sx * (sz.x * 0.5 - 0.35), 0.55, sz.z * 0.5 + 0.03), taill)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz + Vector3(0, 0.3, 0)
	cs.shape = bs
	cs.position = Vector3(0, sz.y * 0.5 + 0.25, 0)
	add_child(cs)

func half_length() -> float:
	return TYPES[kind]["size"].z * 0.5
