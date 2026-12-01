extends Node
## Global player state. Everything that must survive a restart lives here
## and is written by SaveSystem.

signal message(text: String, kind: String)   # kind: info, good, warn, bad
signal stats_changed

const SAVE_VERSION := 1
const FUEL_CAPACITY := 60.0

var money: int = 500
var points: int = 0
var fuel: float = 45.0
var upgrades: Dictionary = {"speed": 0, "engine": 0, "fuel_eco": 0}
var vehicle_id: String = "microbus_basic"
var player_pos: Array = []          # [x, y, z]
var player_yaw: float = 0.0
var current_line: String = ""       # set by the passenger system (phase 3)
var houses: Array = []
var inventory: Dictionary = {}
var missions: Dictionary = {}
var total_distance_m: float = 0.0
var passengers_delivered: int = 0
var total_fares: int = 0
var total_fines: int = 0
var fuel_spent: int = 0
var energy: float = 100.0
var time_of_day: float = 10.0    # game clock hours 0-24 (weather phase)
var settings: Dictionary = {}

func _init() -> void:
	settings = default_settings()

static func default_settings() -> Dictionary:
	return {
		"button_scale": 1.0,
		"button_offsets": {},
		"camera_sensitivity": 1.0,
		"master_volume": 0.8,
		"graphics_quality": 1,     # 0 low, 1 medium, 2 high
		"fps_cap": 60,
		"fuel_price": 20.0,
		"transmission": "auto",    # auto or manual
		"camera_mode": 1,
	}

func add_money(amount: int, reason: String = "") -> void:
	money += amount
	if reason != "":
		message.emit(reason, "good" if amount >= 0 else "bad")
	stats_changed.emit()

func add_points(amount: int, reason: String = "") -> void:
	points = max(points + amount, 0)
	if reason != "":
		message.emit(reason, "good" if amount >= 0 else "bad")
	stats_changed.emit()

func to_dict() -> Dictionary:
	return {
		"version": SAVE_VERSION, "money": money, "points": points, "fuel": fuel,
		"upgrades": upgrades, "vehicle_id": vehicle_id, "player_pos": player_pos,
		"player_yaw": player_yaw, "current_line": current_line, "houses": houses,
		"inventory": inventory, "missions": missions,
		"total_distance_m": total_distance_m, "settings": settings, "energy": energy,
		"passengers_delivered": passengers_delivered, "total_fares": total_fares,
		"total_fines": total_fines, "fuel_spent": fuel_spent,
		"time_of_day": time_of_day,
	}

## Missing keys keep their defaults, so saves from older versions keep working.
func from_dict(d: Dictionary) -> void:
	money = int(d.get("money", money))
	points = int(d.get("points", points))
	fuel = clampf(float(d.get("fuel", fuel)), 0.0, FUEL_CAPACITY)
	var up: Dictionary = d.get("upgrades", {})
	for k in upgrades.keys():
		upgrades[k] = int(up.get(k, upgrades[k]))
	vehicle_id = str(d.get("vehicle_id", vehicle_id))
	player_pos = d.get("player_pos", player_pos)
	player_yaw = float(d.get("player_yaw", player_yaw))
	current_line = str(d.get("current_line", current_line))
	houses = d.get("houses", houses)
	inventory = d.get("inventory", inventory)
	missions = d.get("missions", missions)
	total_distance_m = float(d.get("total_distance_m", total_distance_m))
	passengers_delivered = int(d.get("passengers_delivered", passengers_delivered))
	total_fares = int(d.get("total_fares", total_fares))
	total_fines = int(d.get("total_fines", total_fines))
	fuel_spent = int(d.get("fuel_spent", fuel_spent))
	energy = clampf(float(d.get("energy", energy)), 0.0, 100.0)
	time_of_day = fmod(float(d.get("time_of_day", time_of_day)), 24.0)
	var s: Dictionary = d.get("settings", {})
	var base: Dictionary = default_settings()
	for k in base.keys():
		settings[k] = s.get(k, base[k])
	stats_changed.emit()

## Back to a fresh game (used by "start over" in settings).
func reset() -> void:
	money = Economy.START_MONEY
	points = 0
	fuel = 45.0
	upgrades = {"speed": 0, "engine": 0, "fuel_eco": 0}
	vehicle_id = "microbus_basic"
	player_pos = []
	player_yaw = 0.0
	current_line = ""
	houses = []
	inventory = {}
	missions = {}
	total_distance_m = 0.0
	settings = default_settings()
	stats_changed.emit()
