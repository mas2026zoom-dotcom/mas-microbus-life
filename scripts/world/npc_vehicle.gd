class_name NpcVehicle
extends AnimatableBody3D
## One NPC vehicle (section 12): follows the right-hand lane of city streets,
## slows in congestion, stops at red lights and behind the vehicle ahead.
## Visual variety: private car, taxi, microbus, tuktuk, truck.

const TYPES := {
	"car": {"size": Vector3(1.8, 1.3, 4.2), "speed": 13.0, "colors": [Color(0.7, 0.1, 0.1), Color(0.1, 0.2, 0.6), Color(0.85, 0.85, 0.85), Color(0.2, 0.2, 0.2), Color(0.9, 0.6, 0.1)]},
	"taxi": {"size": Vector3(1.8, 1.3, 4.2), "speed": 12.0, "colors": [Color(0.92, 0.92, 0.92)]},
	"microbus": {"size": Vector3(2.0, 2.2, 5.0), "speed": 11.0, "colors": [Color(0.9, 0.9, 0.88)]},
	"tuktuk": {"size": Vector3(1.4, 1.9, 2.7), "speed": 8.0, "colors": [Color(0.1, 0.35, 0.6), Color(0.75, 0.1, 0.1)]},
	"pickup": {"size": Vector3(1.9, 1.9, 4.7), "speed": 12.0, "colors": [Color(0.85, 0.85, 0.85), Color(0.15, 0.3, 0.55), Color(0.6, 0.12, 0.1)]},
	"donkey": {"size": Vector3(1.4, 1.7, 4.4), "speed": 2.6, "colors": [Color.WHITE]},
	"truck": {"size": Vector3(2.2, 2.7, 7.0), "speed": 9.0, "colors": [Color(0.5, 0.5, 0.55), Color(0.35, 0.45, 0.3)]},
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
	match k:
		"car":
			VehicleModels.car(self, col, false, rng.randf() < 0.4)
		"taxi":
			VehicleModels.car(self, Color(0.98, 0.78, 0.08), true)
		"microbus":
			VehicleModels.microbus(self, Color(0.94, 0.94, 0.92), [Color(0.1, 0.28, 0.62), Color(0.75, 0.12, 0.1), Color(0.1, 0.5, 0.3)][rng.randi() % 3])
		"tuktuk":
			VehicleModels.tuktuk(self, col)
		"truck":
			VehicleModels.truck(self, col)
		"pickup":
			VehicleModels.pickup(self, col)
		"donkey":
			VehicleModels.donkey_cart(self)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	cs.position = Vector3(0, sz.y * 0.5 + 0.3, 0)
	add_child(cs)

func half_length() -> float:
	return TYPES[kind]["size"].z * 0.5
