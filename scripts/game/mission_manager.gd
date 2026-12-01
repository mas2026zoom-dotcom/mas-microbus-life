class_name MissionManager
extends Node
## Missions and achievements (spec section 28): a progress chain plus daily
## missions, with money/point rewards. State persists in GameState.missions.

## Progress missions, in order. check keys are evaluated by _check().
const PROGRESS := [
	{"id": "go_station", "title": "روح موقف دمنهور", "hint": "قرب من الموقف", "money": 50, "points": 10},
	{"id": "first_passenger", "title": "حمّل أول راكب", "hint": "قف جنب ركاب وهما هيركبوا", "money": 50, "points": 15},
	{"id": "deliver5", "title": "انقل 5 ركاب", "hint": "وصّل الركاب لمحطاتهم", "money": 150, "points": 30},
	{"id": "pick_line", "title": "اختار خط بين مدينتين", "hint": "من أي موقف اضغط زرار الخط", "money": 100, "points": 20},
	{"id": "upgrade1", "title": "طوّر المكروباص من الورشة", "hint": "ادخل ورشة واشتري تطوير", "money": 200, "points": 25},
	{"id": "buy_food", "title": "اشتري أكل من السوبر ماركت", "hint": "انزل وامشي لأقرب ماركت", "money": 100, "points": 15},
	{"id": "fares1000", "title": "اكسب 1000 ج أجور", "hint": "كمّل شغل وخطوط", "money": 400, "points": 50},
	{"id": "buy_house", "title": "اشتري بيت", "hint": "وفّر فلوس واشتري عقار", "money": 1000, "points": 100},
	{"id": "drive100k", "title": "اسوق 100 كم جوه اللعبة", "hint": "مسافة إجمالية", "money": 500, "points": 60},
]

const DAILY := [
	{"id": "d_deliver", "title": "انقل 8 ركاب النهاردة", "target": 8, "money": 200, "points": 30},
	{"id": "d_fares", "title": "اكسب 250 ج أجرة النهاردة", "target": 250, "money": 150, "points": 20},
]

var passengers: PassengerManager
var _tick := 0.0
var _last_delivered := 0
var _last_fares := 0

func _ready() -> void:
	_last_delivered = GameState.passengers_delivered
	_last_fares = GameState.total_fares
	_ensure_state()

func _ensure_state() -> void:
	if not GameState.missions.has("done"):
		GameState.missions["done"] = []
	if not GameState.missions.has("daily"):
		GameState.missions["daily"] = {"date": _today(), "delivered": 0, "fares": 0, "done": []}

func _today() -> String:
	var d: Dictionary = Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [d["year"], d["month"], d["day"]]

func _physics_process(dt: float) -> void:
	_tick += dt
	if _tick < 1.0:
		return
	_tick = 0.0
	_ensure_state()
	# daily reset
	var daily: Dictionary = GameState.missions["daily"]
	if daily["date"] != _today():
		GameState.missions["daily"] = {"date": _today(), "delivered": 0, "fares": 0, "done": []}
		daily = GameState.missions["daily"]
		GameState.message.emit("مهام يومية جديدة اتاحت - شوف زرار مهام", "info")
	# accumulate daily counters from stat deltas
	var dd: int = GameState.passengers_delivered - _last_delivered
	var df: int = GameState.total_fares - _last_fares
	_last_delivered = GameState.passengers_delivered
	_last_fares = GameState.total_fares
	if dd > 0:
		daily["delivered"] = int(daily["delivered"]) + dd
	if df > 0:
		daily["fares"] = int(daily["fares"]) + df
	_check_progress()
	_check_daily()

func _check_progress() -> void:
	var done: Array = GameState.missions["done"]
	for m in PROGRESS:
		if done.has(m["id"]):
			continue
		# chain: only the first unfinished mission can complete
		if _progress_met(m["id"]):
			_complete(m)
		break

func _progress_met(id: String) -> bool:
	match id:
		"go_station":
			return passengers != null and passengers.bus.global_position.distance_to(passengers.stops["الموقف"]) < 35.0
		"first_passenger":
			return passengers != null and (passengers.riding.size() + GameState.passengers_delivered) >= 1
		"deliver5":
			return GameState.passengers_delivered >= 5
		"pick_line":
			return GameState.current_line != ""
		"upgrade1":
			var u: Dictionary = GameState.upgrades
			return int(u.get("speed", 0)) + int(u.get("engine", 0)) + int(u.get("fuel_eco", 0)) >= 1
		"buy_food":
			for k in GameState.inventory:
				if int(GameState.inventory[k]) > 0:
					return true
			return GameState.missions.get("bought_food", false) == true
		"fares1000":
			return GameState.total_fares >= 1000
		"buy_house":
			return GameState.houses.size() >= 1
		"drive100k":
			return GameState.total_distance_m >= 100000.0
	return false

func _check_daily() -> void:
	var daily: Dictionary = GameState.missions["daily"]
	var done: Array = daily["done"]
	for m in DAILY:
		if done.has(m["id"]):
			continue
		var cur: int = int(daily["delivered"]) if m["id"] == "d_deliver" else int(daily["fares"])
		if cur >= int(m["target"]):
			done.append(m["id"])
			_complete(m)

func _complete(m: Dictionary) -> void:
	var done: Array = GameState.missions["done"]
	if not done.has(m["id"]) and not m["id"].begins_with("d_"):
		done.append(m["id"])
	GameState.add_money(int(m["money"]), "مكافأة مهمة")
	GameState.add_points(int(m["points"]), "مهمة كاملة")
	GameState.message.emit("مهمة كاملة: %s (+%d ج، +%d نقطة)" % [m["title"], m["money"], m["points"]], "good")

## UI data: [{"title","status","reward"}...] for the missions panel.
func panel_data() -> Array:
	_ensure_state()
	var out: Array = []
	var done: Array = GameState.missions["done"]
	var locked := false
	for m in PROGRESS:
		var st := "✅"
		if not done.has(m["id"]):
			st = "🔒" if locked else "▶"
			locked = true
		out.append({"title": m["title"], "status": st, "reward": "%d ج" % m["money"], "hint": m["hint"]})
	var daily: Dictionary = GameState.missions["daily"]
	for m in DAILY:
		var cur: int = int(daily["delivered"]) if m["id"] == "d_deliver" else int(daily["fares"])
		var st: String = "✅" if daily["done"].has(m["id"]) else "%d/%d" % [cur, m["target"]]
		out.append({"title": m["title"] + " (يومي)", "status": st, "reward": "%d ج" % m["money"], "hint": ""})
	return out

func mark_food_bought() -> void:
	GameState.missions["bought_food"] = true
