class_name Gearbox
extends RefCounted
## Gearbox: manual (4 gears bound to speed bands) and automatic ("hydromatic").
## Manual bands: 1st 0-20, 2nd 20-40, 3rd 40-60, 4th 60-80+ km/h.

const BANDS := [[0.0, 20.0], [20.0, 40.0], [40.0, 60.0], [60.0, 999.0]]
const RATIOS := [3.4, 2.2, 1.5, 1.0]
const IDLE_RPM := 800.0
const REDLINE_RPM := 5800.0

var automatic: bool = true
var gear: int = 1            # 1..4
var reverse: bool = false
var _shift_cooldown: float = 0.0

func gear_label() -> String:
	if reverse:
		return "R"
	return str(gear)

func band_for_speed(kmh: float) -> int:
	for i in range(BANDS.size()):
		if kmh < BANDS[i][1]:
			return i + 1
	return BANDS.size()

## Called every physics frame.
func update(kmh: float, dt: float) -> void:
	_shift_cooldown = maxf(_shift_cooldown - dt, 0.0)
	if reverse or not automatic:
		return
	if _shift_cooldown > 0.0:
		return
	var target: int = band_for_speed(kmh)
	if target > gear and kmh > BANDS[gear - 1][1] + 1.5:
		gear += 1
		_shift_cooldown = 0.35
	elif target < gear and kmh < BANDS[gear - 1][0] - 3.0:
		gear -= 1
		_shift_cooldown = 0.25

## Returns "" when the shift worked, otherwise the Arabic reason it was refused.
func shift_up(kmh: float) -> String:
	if automatic:
		return "الفتيس هيدروماتيك"
	if reverse:
		return "اخرج من الخلفية أولاً"
	if gear >= BANDS.size():
		return "ده آخر غيار"
	if kmh < BANDS[gear][0] - 4.0:
		return "السرعة قليلة للغيار الأعلى"
	gear += 1
	return ""

func shift_down(kmh: float) -> String:
	if automatic:
		return "الفتيس هيدروماتيك"
	if reverse:
		return "اخرج من الخلفية أولاً"
	if gear <= 1:
		return "ده أول غيار"
	if kmh > BANDS[gear - 2][1] + 8.0:
		return "السرعة عالية للغيار الأقل"
	gear -= 1
	return ""

## 1.0 when the gear matches the speed, much lower when the gear is too high
## for the speed (engine lugging). Only matters in manual mode.
func match_factor(kmh: float) -> float:
	if reverse or automatic:
		return 1.0
	var lo: float = BANDS[gear - 1][0]
	if kmh >= lo - 6.0:
		return 1.0
	return clampf(0.25 + (kmh / maxf(lo - 6.0, 1.0)) * 0.75, 0.25, 1.0)

## True when a manual gear is so high for the speed that the engine would stall.
func would_stall(kmh: float, throttle: float) -> bool:
	if reverse or automatic or gear < 3:
		return false
	return kmh < 6.0 and throttle > 0.2

func engine_rpm(kmh: float, throttle: float, current: float, dt: float) -> float:
	var band_lo: float = BANDS[gear - 1][0] if not reverse else 0.0
	var band_hi: float = BANDS[gear - 1][1] if not reverse else 20.0
	band_hi = minf(band_hi, 90.0)
	var frac: float = clampf((kmh - band_lo) / maxf(band_hi - band_lo, 1.0), 0.0, 1.0)
	var target: float = IDLE_RPM + frac * (REDLINE_RPM - IDLE_RPM) * 0.78 + throttle * 1300.0
	if kmh < 4.0:
		target = IDLE_RPM + throttle * 2600.0
	target = clampf(target, IDLE_RPM, REDLINE_RPM)
    return lerpf(current, target, clampf(dt * 6.0, 0.0, 1.0))
