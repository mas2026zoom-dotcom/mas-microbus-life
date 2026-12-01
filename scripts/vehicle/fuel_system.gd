class_name FuelSystem
extends RefCounted
## Fuel is a real resource: it is burned by the running engine, by speed,
## by load and it depends on the engine / economy upgrades.

const IDLE_LPS := 0.004          # litres per second at idle
const THROTTLE_LPS := 0.020      # extra at full throttle
const SPEED_LPS := 0.00045       # extra per km/h
const LOAD_FACTOR := 0.03        # +3% per passenger
const LOW_FRACTION := 0.15

func is_empty() -> bool:
	return GameState.fuel <= 0.0

func is_low() -> bool:
	return GameState.fuel <= GameState.FUEL_CAPACITY * LOW_FRACTION

func fraction() -> float:
	return clampf(GameState.fuel / GameState.FUEL_CAPACITY, 0.0, 1.0)

## Burns fuel for dt seconds. Returns litres burned.
func burn(dt: float, kmh: float, throttle: float, passengers: int, engine_on: bool) -> float:
	if not engine_on or GameState.fuel <= 0.0:
		return 0.0
	var rate: float = IDLE_LPS + throttle * THROTTLE_LPS + kmh * SPEED_LPS
	rate *= 1.0 + LOAD_FACTOR * float(passengers)
	rate *= Economy.fuel_use_multiplier(GameState.upgrades)
	var used: float = minf(rate * dt, GameState.fuel)
	GameState.fuel -= used
	return used

## Buys litres at the editable price. Returns a receipt dictionary.
func refuel(litres: float) -> Dictionary:
	var space: float = GameState.FUEL_CAPACITY - GameState.fuel
	var want: float = minf(litres, space)
	var price: float = Economy.fuel_price()
	var affordable: float = floorf(float(GameState.money) / price * 10.0) / 10.0
	var got: float = minf(want, affordable)
	if got <= 0.0:
		return {"ok": false, "litres": 0.0, "price": price, "total": 0,
			"reason": "الفلوس مش كفاية" if space > 0.0 else "الخزان مليان"}
	var total: int = int(ceilf(got * price))
	GameState.fuel += got
	GameState.money -= total
	GameState.stats_changed.emit()
	return {"ok": true, "litres": got, "price": price, "total": total, "reason": ""}
