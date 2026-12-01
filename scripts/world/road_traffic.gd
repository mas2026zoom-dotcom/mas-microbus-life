class_name RoadTraffic
extends Node3D
## Intercity and town traffic (v0.3): cars, taxis, microbuses, pickups,
## trucks, tuktuks and donkey carts drive along every road, in their own
## right-hand lane. Only vehicles near the player are shown and simulated.

const SHOW_DIST := 520.0
const FOLLOW_GAP := 10.0

var bus: Node3D
var segs: Array = []     # {a, b, lane, dir, right, len, vehicles: Array}
var items: Array = []    # {v, seg, t, fwd, speed, cruise}
var _rng := RandomNumberGenerator.new()
var max_active := 22
var _acc := 0.0

func add_segment(a: Vector3, b: Vector3, lane: float, count: int, margin: float, kinds: Array) -> void:
	var d := b - a
	d.y = 0.0
	var len := d.length()
	if len < margin * 2.0 + 40.0:
		return
	d = d.normalized()
	var seg := {"a": a, "dir": d, "right": d.cross(Vector3.UP), "lane": lane, "len": len, "margin": margin, "list": []}
	segs.append(seg)
	for i in range(count):
		var kind: String = kinds[_rng.randi() % kinds.size()]
		var fwd := (i % 2 == 0)
		var base: float = float(NpcVehicle.TYPES[kind]["speed"]) * _rng.randf_range(0.85, 1.15)
		var e := {"v": null, "kind": kind, "seed": _rng.randi(), "seg": seg, "t": _rng.randf_range(margin, len - margin), "fwd": fwd, "speed": 0.0, "cruise": base * (1.4 if lane < 4.0 else 1.0)}
		items.append(e)
		seg["list"].append(e)

func _ready() -> void:
	_rng.seed = 4242

func _place(e: Dictionary) -> void:
	var seg: Dictionary = e["seg"]
	var d: Vector3 = seg["dir"]
	var side: float = 1.0 if e["fwd"] else -1.0
	var p: Vector3 = seg["a"] + d * float(e["t"]) + (seg["right"] as Vector3) * float(seg["lane"]) * side
	var mv: Vector3 = d * side
	var v: NpcVehicle = e["v"]
	if v == null:
		return
	v.global_transform = Transform3D(Basis(Vector3.UP, atan2(-mv.x, -mv.z)), Vector3(p.x, 0.0, p.z))

func set_max_active(n: int) -> void:
	max_active = n

func _physics_process(dt: float) -> void:
	if bus == null:
		return
	var bp: Vector3 = bus.global_position
	var shown := 0
	for e in items:
		var seg: Dictionary = e["seg"]
		var d: Vector3 = seg["dir"]
		var pos: Vector3 = (seg["a"] as Vector3) + d * float(e["t"])
		var near: bool = pos.distance_to(bp) < SHOW_DIST and shown < max_active
		if near:
			shown += 1
			if e["v"] == null:
				var nv := NpcVehicle.new()
				var r2 := RandomNumberGenerator.new()
				r2.seed = int(e["seed"])
				nv.setup(e["kind"], r2)
				add_child(nv)
				e["v"] = nv
		var v: NpcVehicle = e["v"]
		if v != null and v.visible != near:
			v.visible = near
		var want: float = e["cruise"]
		if near:
			var side: float = 1.0 if e["fwd"] else -1.0
			var mv: Vector3 = d * side
			# keep distance to the vehicle ahead in this lane
			for o in seg["list"]:
				if o == e or o["fwd"] != e["fwd"]:
					continue
				var gap: float = (float(o["t"]) - float(e["t"])) * side
				if gap > 0.0 and gap < FOLLOW_GAP + 6.0:
					want = minf(want, maxf(0.0, (gap - FOLLOW_GAP) * 0.7))
			# stop behind the player's bus when it blocks the lane
			var rel: Vector3 = bp - v.position
			var ahead: float = rel.dot(mv)
			var lat: float = (rel - mv * ahead).length()
			if ahead > 0.0 and ahead < FOLLOW_GAP + 8.0 and lat < 3.2:
				want = minf(want, maxf(0.0, (ahead - FOLLOW_GAP + 2.0) * 0.6))
		if want > e["speed"]:
			e["speed"] = minf(e["speed"] + 5.0 * dt, want)
		else:
			e["speed"] = maxf(e["speed"] - 14.0 * dt, want)
		var side2: float = 1.0 if e["fwd"] else -1.0
		e["t"] += float(e["speed"]) * dt * side2
		var margin: float = seg["margin"]
		if e["t"] > float(seg["len"]) - margin:
			e["t"] = float(seg["len"]) - margin
			e["fwd"] = false
		elif e["t"] < margin:
			e["t"] = margin
			e["fwd"] = true
		if near:
			_place(e)
