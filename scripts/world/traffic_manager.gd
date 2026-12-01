class_name TrafficManager
extends Node3D
## Spawns and drives NPC traffic over the City grid (sections 12-13).
## Vehicles follow right-hand lanes, pick random turns at intersections,
## stop at red lights and keep distance to the vehicle ahead.

const COUNT := 14
const LANE_LAT := 3.2          # right-hand lane offset from street centre
const STOP_DIST := 9.0         # braking distance before a red stop line
const FOLLOW_GAP := 7.0

var city: City
var bus: Microbus
var vehicles: Array = []
var _rng := RandomNumberGenerator.new()

class Lane:
	# a directed lane: from node a to node b
	var a: Vector3
	var b: Vector3
	var dir: Vector3
	var right: Vector3
	var length: float
	func _init(pa: Vector3, pb: Vector3) -> void:
		a = pa
		b = pb
		dir = (pb - pa).normalized()
		right = dir.cross(Vector3.UP)
		length = pa.distance_to(pb)
	func point(t: float) -> Vector3:
		return a + dir * t + right * LANE_LAT

func _ready() -> void:
	_rng.seed = 77
	var kinds := ["car", "car", "car", "taxi", "taxi", "microbus", "microbus", "tuktuk", "pickup", "truck", "donkey"]
	for i in range(COUNT):
		var v := NpcVehicle.new()
		v.setup(kinds[_rng.randi() % kinds.size()], _rng)
		add_child(v)
		var lane := _random_lane()
		vehicles.append({"v": v, "lane": lane, "t": _rng.randf_range(10.0, lane.length - 10.0), "speed": 0.0})
		_place(vehicles[-1])

func _random_lane() -> Lane:
	var horizontal: bool = _rng.randf() < 0.5
	var c: float = float(_rng.randi_range(0, City.GRID)) * City.BLOCK
	var t0: float = float(_rng.randi_range(0, City.GRID - 1)) * City.BLOCK
	var a: Vector3
	var b: Vector3
	if horizontal:
		a = Vector3(t0, 0, c)
		b = Vector3(t0 + City.BLOCK, 0, c)
	else:
		a = Vector3(c, 0, t0)
		b = Vector3(c, 0, t0 + City.BLOCK)
	if _rng.randf() < 0.5:
		return Lane.new(b, a)
	return Lane.new(a, b)

func _place(e: Dictionary) -> void:
	var lane: Lane = e["lane"]
	var p: Vector3 = lane.point(e["t"])
	var v: NpcVehicle = e["v"]
	v.position = p
	v.rotation.y = atan2(-lane.dir.x, -lane.dir.z)

## Phase 8: quality scaling - extra vehicles sleep (hidden + skipped).
func set_max_active(n: int) -> void:
	for i in range(vehicles.size()):
		var on: bool = i < n
		vehicles[i]["active"] = on
		(vehicles[i]["v"] as NpcVehicle).visible = on

func _physics_process(dt: float) -> void:
	for e in vehicles:
		if not e.get("active", true):
			continue
		var v: NpcVehicle = e["v"]
		var lane: Lane = e["lane"]
		var want: float = v.cruise_ms
		# stop at red lights: stop line sits LANE_LAT into the approach, 8 m before the node
		for tl in city.traffic_lights:
			var rel: Vector3 = v.position - tl.global_position
			var along: float = rel.dot(lane.dir)
			var axis: int = 1 if absf(lane.dir.x) > 0.5 else 0
			var centre_side: float = absf(rel.x) if axis == 0 else absf(rel.z)
			if centre_side < 7.0 and along < 0.0 and along > -60.0:
				var dist_to_line: float = -along - 8.0
				if dist_to_line > -2.0 and dist_to_line < STOP_DIST and tl.state_for(axis) != "green":
					want = 0.0 if dist_to_line < 3.0 else minf(want, dist_to_line * 0.5)
		# keep distance to the vehicle ahead in the same lane
		for o in vehicles:
			if o == e or not o.get("active", true):
				continue
			var ov: NpcVehicle = o["v"]
			var rel2: Vector3 = ov.position - v.position
			var ahead: float = rel2.dot(lane.dir)
			var lat: float = (rel2 - lane.dir * ahead).length()
			if ahead > 0.0 and ahead < FOLLOW_GAP + ov.half_length() and lat < 2.5:
				want = minf(want, maxf(0.0, (ahead - FOLLOW_GAP) * 0.6))
		# slow near the player's bus if it blocks the lane
		if bus != null:
			var rel3: Vector3 = bus.global_position - v.position
			var ahead3: float = rel3.dot(lane.dir)
			var lat3: float = (rel3 - lane.dir * ahead3).length()
			if ahead3 > 0.0 and ahead3 < FOLLOW_GAP + 3.0 and lat3 < 3.0:
				want = 0.0
		# accelerate / brake
		var target: float = want
		if target > e["speed"]:
			e["speed"] = minf(e["speed"] + 6.0 * dt, target)
		else:
			e["speed"] = maxf(e["speed"] - 12.0 * dt, target)
		e["t"] += e["speed"] * dt
		if e["t"] >= lane.length - 6.0:
			# reached the intersection: pick a new lane starting at this node
			var node: Vector3 = lane.b
			var nl := _lane_from(node, lane.dir)
			e["lane"] = nl
			e["t"] = 6.0
		_place(e)

func _lane_from(node: Vector3, prev_dir: Vector3) -> Lane:
	# mostly go straight, sometimes turn; never reverse
	var options: Array = []
	for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		if d == -prev_dir:
			continue
		var nxt: Vector3 = node + d * City.BLOCK
		if nxt.x < -1.0 or nxt.z < -1.0 or nxt.x > City.BLOCK * City.GRID + 1.0 or nxt.z > City.BLOCK * City.GRID + 1.0:
			continue
		var w: int = 3 if d == prev_dir else 1
		for k in range(w):
			options.append(Lane.new(node, nxt))
	if options.is_empty():
		return Lane.new(node, node - prev_dir * City.BLOCK)
	return options[_rng.randi() % options.size()]
