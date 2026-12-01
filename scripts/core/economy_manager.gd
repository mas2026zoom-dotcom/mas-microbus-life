extends Node
## Economy Manager: the single source of truth for prices, fares and the
## stage / level progression. Nothing else may hard-code a price.

const POINTS_PER_LEVEL := 500
const LEVELS_PER_STAGE := 10
const STAGE1_FARES := [20, 30, 40, 50, 60, 70, 80, 90, 95, 100]

const START_MONEY := 500
const DEFAULT_FUEL_PRICE := 20.0          # EGP per litre (editable in settings)

## Speed upgrades: [target top speed km/h, price EGP]
const SPEED_UPGRADES := [[100, 250], [120, 500], [140, 750]]
const BASE_TOP_SPEED := 80
## Engine tiers. index 0 is the stock engine.
const ENGINE_TIERS := [
	{"name": "محرك عادي", "price": 0, "power": 1.0, "fuel": 1.0, "speed_limit": 80},
	{"name": "محرك عادي محسن", "price": 150, "power": 1.10, "fuel": 0.98, "speed_limit": 92},
	{"name": "محرك متوسط", "price": 300, "power": 1.25, "fuel": 0.96, "speed_limit": 104},
	{"name": "محرك متوسط محسن", "price": 450, "power": 1.40, "fuel": 0.94, "speed_limit": 116},
	{"name": "محرك محترف", "price": 600, "power": 1.60, "fuel": 0.92, "speed_limit": 128},
	{"name": "محرك محترف محسن", "price": 750, "power": 1.85, "fuel": 0.90, "speed_limit": 140},
]
## Fuel economy upgrades: [fuel saving fraction, price]
const FUEL_ECO_UPGRADES := [[0.25, 300], [0.50, 600], [0.75, 1000]]

const HOUSE_PRICES := {
	"house_improved": 5000, "house_small_mid": 7000, "house_big": 12000,
	"house_compound": 15000, "villa_small": 25000, "villa_mid": 40000, "villa_big": 80000,
}

## Supermarket products (spec section 23): price and energy restore.
const SHOP_PRODUCTS := [
	{"id": "eesh", "name": "عيش", "price": 10, "energy": 12},
	{"id": "maya", "name": "مياه", "price": 5, "energy": 5},
	{"id": "shay", "name": "شاي", "price": 15, "energy": 9},
	{"id": "wagba", "name": "وجبة", "price": 40, "energy": 35},
	{"id": "moz", "name": "موز", "price": 12, "energy": 10},
	{"id": "hzm", "name": "احتياجات منزل", "price": 60, "energy": 0},
]

const FINE_RED_LIGHT_MONEY := 50
const FINE_RED_LIGHT_POINTS := 5
const FINE_CAR_CRASH_POINTS := 10
const FINE_PERSON_MONEY := 20
const FINE_PERSON_POINTS := 20

## Progress for a given point total.
func progress(points: int) -> Dictionary:
	var per_stage := POINTS_PER_LEVEL * LEVELS_PER_STAGE
	var p: int = max(points, 0)
	var stage: int = p / per_stage + 1
	var level: int = (p % per_stage) / POINTS_PER_LEVEL + 1
	var lo: int = (stage - 1) * per_stage + (level - 1) * POINTS_PER_LEVEL
	return {"stage": stage, "level": level, "fare": fare(stage, level),
		"level_min": lo, "level_max": lo + POINTS_PER_LEVEL}

func fare(stage: int, level: int) -> int:
	if stage <= 1:
		return STAGE1_FARES[clampi(level, 1, LEVELS_PER_STAGE) - 1]
	# Stage 2 level 1 = 110 and +10 per level, continuing in every later stage.
	return 100 + 10 * ((stage - 2) * LEVELS_PER_STAGE + level)

func fuel_price() -> float:
	return float(GameState.settings.get("fuel_price", DEFAULT_FUEL_PRICE))

func max_speed_kmh(upgrades: Dictionary) -> float:
	var tier: int = clampi(int(upgrades.get("speed", 0)), 0, SPEED_UPGRADES.size())
	var cap: float = BASE_TOP_SPEED if tier == 0 else float(SPEED_UPGRADES[tier - 1][0])
	var eng: Dictionary = ENGINE_TIERS[clampi(int(upgrades.get("engine", 0)), 0, ENGINE_TIERS.size() - 1)]
	return minf(cap, float(eng["speed_limit"]))

func engine_power(upgrades: Dictionary) -> float:
	return float(ENGINE_TIERS[clampi(int(upgrades.get("engine", 0)), 0, ENGINE_TIERS.size() - 1)]["power"])

func fuel_use_multiplier(upgrades: Dictionary) -> float:
	var eng: Dictionary = ENGINE_TIERS[clampi(int(upgrades.get("engine", 0)), 0, ENGINE_TIERS.size() - 1)]
	var eco_tier: int = clampi(int(upgrades.get("fuel_eco", 0)), 0, FUEL_ECO_UPGRADES.size())
	var saving: float = 0.0 if eco_tier == 0 else float(FUEL_ECO_UPGRADES[eco_tier - 1][0])
	return float(eng["fuel"]) * (1.0 - saving)
