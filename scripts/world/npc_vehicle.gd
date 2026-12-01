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
	var body_mat := MicrobusBuilder.mat(col, 0.6)
	var dark := MicrobusBuilder.mat(Color(0.08, 0.09, 0.12), 0.4)
	MicrobusBuilder.box(self, "body", sz, Vector3(0, sz.y * 0.5 + 0.25, 0), body_mat)
	if k == "taxi":
		MicrobusBuilder.box(self, "stripe", Vector3(sz.x + 0.02, 0.25, sz.z * 0.8), Vector3(0, sz.y * 0.5 + 0.25, 0), dark)
	if k == "car" or k == "taxi":
		MicrobusBuilder.box(self, "cabin", Vector3(sz.x * 0.85, 0.55, sz.z * 0.5), Vector3(0, sz.y + 0.5, -0.2), dark)
	elif k == "tuktuk":
		MicrobusBuilder.box(self, "roof", Vector3(sz.x, 0.12, sz.z), Vector3(0, sz.y + 0.35, 0), dark)
	elif k == "truck":
		MicrobusBuilder.box(self, "cab", Vector3(sz.x * 0.9, 1.2, 1.6), Vector3(0, sz.y * 0.5 + 0.95, -sz.z * 0.38), dark)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz + Vector3(0, 0.3, 0)
	cs.shape = bs
	cs.position = Vector3(0, sz.y * 0.5 + 0.25, 0)
	add_child(cs)

func half_length() -> float:
	return TYPES[kind]["size"].z * 0.5
