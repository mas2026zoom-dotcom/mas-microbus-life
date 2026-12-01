class_name LifeManager
extends Node3D
## Personal-life systems (spec sections 22-24): energy, supermarkets with a
## real purchase UI, and buyable houses with an enterable interior.

const INTERIOR_POS := Vector3(0, -120, 0)
const INTERACT_RANGE := 4.0

var walker: PlayerWalker
var city: City

var _shops: Array = []        # {"name": String, "pos": Vector3}
var _houses: Array = []       # {"id","name","pos","price","owned","label"}
var _interior: Node3D
var _inside_house: Dictionary = {}
var _energy_tick := 0.0
var _warn_cd := 0.0

func _ready() -> void:
	_build_interior()

func setup_shops(city_positions: Array, town_stations: Dictionary) -> void:
	for i in range(city_positions.size()):
		_add_shop(city_positions[i], "سوبر ماركت " + str(i + 1))
	for tname in town_stations:
		if tname == "دمنهور":
			continue
		var sp: Vector3 = town_stations[tname]
		_add_shop(sp + Vector3(14.0, 0, -8.0), "ماركت " + tname)

func setup_houses(city_houses: Array, town_stations: Dictionary) -> void:
	for h in city_houses:
		_add_house(h["id"], h["name"], h["pos"], h["price"])
	var town_types := [["house_improved", "بيت محسن", 5000], ["house_small_mid", "بيت متوسط", 7000]]
	var i := 0
	for tname in town_stations:
		if tname == "دمنهور":
			continue
		var tt: Array = town_types[i % town_types.size()]
		var sp: Vector3 = town_stations[tname]
		_add_house(str(tt[0]) + "_" + tname, str(tt[1]) + " - " + tname, sp + Vector3(-16.0, 0, 12.0), int(tt[2]))
		i += 1

func _add_shop(pos: Vector3, sname: String) -> void:
	# small storefront with a sign
	var b := StaticBody3D.new()
	b.position = pos + Vector3(0, 2.0, 0)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(8.0, 4.0, 6.0)
	mi.mesh = bm
	mi.material_override = MicrobusBuilder.mat(Color(0.85, 0.6, 0.3), 0.85)
	b.add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = bm.size
	cs.shape = bs
	b.add_child(cs)
	b.add_to_group("building")
	add_child(b)
	var sign := Label3D.new()
	sign.text = "🛒 " + sname
	sign.font_size = 90
	sign.pixel_size = 0.02
	sign.position = pos + Vector3(0, 4.6, 0)
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.font = load("res://fonts/Cairo.ttf")
	add_child(sign)
	_shops.append({"name": sname, "pos": pos})

func _add_house(id: String, hname: String, pos: Vector3, price: int) -> void:
	var b := StaticBody3D.new()
	b.position = pos + Vector3(0, 2.5, 0)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(9.0, 5.0, 7.0)
	mi.mesh = bm
	mi.material_override = MicrobusBuilder.mat(Color(0.75, 0.68, 0.6), 0.9)
	b.add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = bm.size
	cs.shape = bs
	b.add_child(cs)
	b.add_to_group("building")
	add_child(b)
	var sign := Label3D.new()
	sign.font_size = 80
	sign.pixel_size = 0.02
	sign.position = pos + Vector3(0, 5.8, 0)
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.font = load("res://fonts/Cairo.ttf")
	add_child(sign)
	var h := {"id": id, "name": hname, "pos": pos, "price": price, "owned": GameState.houses.has(id), "label": sign}
	_houses.append(h)
	_refresh_house_label(h)

func _refresh_house_label(h: Dictionary) -> void:
	h["owned"] = GameState.houses.has(h["id"])
	if h["owned"]:
		h["label"].text = "🏠 بيتك: " + h["name"]
	else:
		h["label"].text = "🏠 للبيع %d ج: %s" % [h["price"], h["name"]]
	h["label"].modulate = Color(0.5, 1.0, 0.6) if h["owned"] else Color(1.0, 0.9, 0.4)

func _build_interior() -> void:
	# one shared simple interior room; the player teleports here
	_interior = Node3D.new()
	_interior.position = INTERIOR_POS
	add_child(_interior)
	var floor_mat := MicrobusBuilder.mat(Color(0.6, 0.5, 0.4), 0.9)
	var wall_mat := MicrobusBuilder.mat(Color(0.8, 0.78, 0.72), 0.95)
	_room_part(Vector3(8, 0.3, 8), Vector3(0, -0.15, 0), floor_mat)
	_room_part(Vector3(8, 3, 0.3), Vector3(0, 1.5, -4), wall_mat)
	_room_part(Vector3(8, 3, 0.3), Vector3(0, 1.5, 4), wall_mat)
	_room_part(Vector3(0.3, 3, 8), Vector3(-4, 1.5, 0), wall_mat)
	_room_part(Vector3(0.3, 3, 8), Vector3(4, 1.5, 0), wall_mat)
	_room_part(Vector3(8, 0.3, 8), Vector3(0, 3.05, 0), wall_mat)
	# bed + table
	_room_part(Vector3(2.2, 0.5, 1.4), Vector3(-2.4, 0.25, -2.6), MicrobusBuilder.mat(Color(0.4, 0.3, 0.6), 0.9))
	_room_part(Vector3(1.4, 0.8, 0.9), Vector3(2.4, 0.4, -2.4), MicrobusBuilder.mat(Color(0.5, 0.35, 0.2), 0.9))
	# light inside
	var l := OmniLight3D.new()
	l.position = Vector3(0, 2.6, 0)
	l.light_energy = 1.2
	l.omni_range = 9.0
	_interior.add_child(l)

func _room_part(size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	_interior.add_child(mi)
	var sb := StaticBody3D.new()
	sb.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	_interior.add_child(sb)

# ------------------------------------------------------------------ runtime
func _physics_process(dt: float) -> void:
	if walker == null or not walker.active:
		return
	# energy slowly drains (spec: gradual, not annoying)
	_energy_tick += dt
	if _energy_tick >= 90.0:
		_energy_tick = 0.0
		GameState.energy = maxf(0.0, GameState.energy - 1.0)
		if GameState.energy <= 25.0 and _warn_cd <= 0.0:
			_warn_cd = 120.0
			var has_food := false
			for k in GameState.inventory:
				if int(GameState.inventory[k]) > 0:
					has_food = true
			GameState.message.emit("طاقتك قلت - كُل من الشنطة" if has_food else "طاقتك قلت - اشتري أكل من سوبر ماركت", "warn")
	_warn_cd = maxf(0.0, _warn_cd - dt)

## Nearest interactable to the walker: {"kind": "shop"|"house"|"exit", ...}
func nearest_interactable() -> Dictionary:
	if walker == null or not walker.active:
		return {}
	var wp: Vector3 = walker.global_position
	if _inside_house.size() > 0:
		return {"kind": "exit", "name": "خروج من البيت"}
	var best := {}
	var best_d := INTERACT_RANGE
	for s in _shops:
		var d: float = wp.distance_to(s["pos"])
		if d < best_d:
			best_d = d
			best = {"kind": "shop", "data": s, "name": s["name"]}
	for h in _houses:
		var d: float = wp.distance_to(h["pos"])
		if d < best_d + 2.0:
			best_d = d
			best = {"kind": "house", "data": h, "name": h["name"]}
	return best

func enter_house(h: Dictionary) -> void:
	_inside_house = h
	walker.global_position = INTERIOR_POS + Vector3(0, 0.4, 2.5)
	walker.rotation.y = PI

func exit_house() -> void:
	if _inside_house.is_empty():
		return
	var h: Dictionary = _inside_house
	_inside_house = {}
	walker.global_position = h["pos"] + Vector3(0, 0.4, 6.0)

func in_house() -> bool:
	return _inside_house.size() > 0

func buy_house(h: Dictionary) -> bool:
	if GameState.money < h["price"]:
		return false
	GameState.add_money(-h["price"], "شراء " + h["name"])
	GameState.houses.append(h["id"])
	_refresh_house_label(h)
	SaveSystem.save_game()
	return true

func buy_product(p: Dictionary) -> bool:
	if GameState.money < int(p["price"]):
		return false
	GameState.add_money(-int(p["price"]), p["name"])
	GameState.inventory[p["id"]] = int(GameState.inventory.get(p["id"], 0)) + 1
	GameState.missions["bought_food"] = true
	return true

func use_product(pid: String) -> bool:
	if int(GameState.inventory.get(pid, 0)) <= 0:
		return false
	GameState.inventory[pid] -= 1
	for p in Economy.SHOP_PRODUCTS:
		if p["id"] == pid:
			GameState.energy = minf(100.0, GameState.energy + float(p["energy"]))
	return true
