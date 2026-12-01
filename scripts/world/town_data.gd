class_name TownData
extends RefCounted
## Beheira governorate towns with realistic relative positions (spec section 3).
## Scale: 1 km real = 100 m game. Damanhur's station is the world anchor.
## x+ = east, z+ = south. Distances compressed but directions follow reality.

const TOWNS := {
	"دمنهور": {"pos": Vector3(45, 0, 45), "blocks": 0, "seed": 1},
	"حوش عيسى": {"pos": Vector3(-1620, 0, 180), "blocks": 2, "seed": 11},
	"أبو حمص": {"pos": Vector3(-2120, 0, -820), "blocks": 3, "seed": 12},
	"كفر الدوار": {"pos": Vector3(780, 0, -2020), "blocks": 3, "seed": 13},
	"شبراخيت": {"pos": Vector3(80, 0, -2020), "blocks": 2, "seed": 14},
	"الرحمانية": {"pos": Vector3(1980, 0, 180), "blocks": 2, "seed": 15},
	"إيتاي البارود": {"pos": Vector3(180, 0, 2180), "blocks": 3, "seed": 16},
	"الدلنجات": {"pos": Vector3(1580, 0, 1880), "blocks": 2, "seed": 17},
	"المحمودية": {"pos": Vector3(2580, 0, -1920), "blocks": 2, "seed": 18},
	"كوم حمادة": {"pos": Vector3(1380, 0, 3980), "blocks": 2, "seed": 19},
	"أبو المطامير": {"pos": Vector3(-3020, 0, 3380), "blocks": 2, "seed": 20},
	"وادي النطرون": {"pos": Vector3(180, 0, 7680), "blocks": 3, "seed": 21},
	"رشيد": {"pos": Vector3(-620, 0, -5820), "blocks": 3, "seed": 22},
	"إدكو": {"pos": Vector3(1680, 0, -5120), "blocks": 2, "seed": 23},
	"بدر": {"pos": Vector3(4180, 0, 180), "blocks": 2, "seed": 24},
}

## Road network between stations (real intercity roads, simplified to straights).
const ROADS := [
	["دمنهور", "حوش عيسى"], ["حوش عيسى", "أبو حمص"], ["دمنهور", "أبو حمص"],
	["دمنهور", "كفر الدوار"], ["كفر الدوار", "بدر"],
	["دمنهور", "شبراخيت"], ["شبراخيت", "إدكو"], ["شبراخيت", "المحمودية"],
	["المحمودية", "رشيد"],
	["دمنهور", "الرحمانية"], ["الرحمانية", "المحمودية"],
	["دمنهور", "إيتاي البارود"], ["إيتاي البارود", "كوم حمادة"],
	["دمنهور", "الدلنجات"], ["الدلنجات", "كوم حمادة"],
	["دمنهور", "أبو المطامير"], ["كوم حمادة", "وادي النطرون"],
]

static func connected(town: String) -> Array:
	var out: Array = []
	for r in ROADS:
		if r[0] == town:
			out.append(r[1])
		elif r[1] == town:
			out.append(r[0])
	return out
