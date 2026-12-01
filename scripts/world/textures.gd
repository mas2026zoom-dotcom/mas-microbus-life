class_name GameTextures
extends RefCounted
## Procedural textures shared by the world builders (v0.2 graphics pass).
## Everything is generated once at startup and cached in static vars.

static var _facades: Array = []
static var _shop: ImageTexture
static var _asphalt: ImageTexture
static var _sidewalk: ImageTexture
static var _grass: ImageTexture

## One 128x128 tile = 6.4 m x 6.4 m of wall (two floors of windows).
static func facade(idx: int = 0) -> ImageTexture:
	if _facades.is_empty():
		for s in [101, 202, 303]:
			_facades.append(_make_facade(s))
	return _facades[idx % _facades.size()]

static func shop() -> ImageTexture:
	if _shop == null:
		_shop = _make_shop(7)
	return _shop

static func asphalt() -> ImageTexture:
	if _asphalt == null:
		_asphalt = _make_noise(64, 0.10, 11)
	return _asphalt

static func sidewalk() -> ImageTexture:
	if _sidewalk == null:
		_sidewalk = _make_sidewalk()
	return _sidewalk

static func grass() -> ImageTexture:
	if _grass == null:
		_grass = _make_noise(64, 0.12, 23)
	return _grass

static func _make_noise(px: int, amp: float, s: int) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = s
	var img := Image.create(px, px, false, Image.FORMAT_RGB8)
	for y in range(px):
		for x in range(px):
			var v: float = 1.0 + rng.randf_range(-amp, amp)
			img.set_pixel(x, y, Color(v, v, v))
	return ImageTexture.create_from_image(img)

static func _make_facade(s: int) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = s
	var img := Image.create(128, 128, false, Image.FORMAT_RGB8)
	# plaster with soft noise
	for y in range(128):
		for x in range(128):
			var v: float = 1.0 + rng.randf_range(-0.04, 0.04)
			img.set_pixel(x, y, Color(v, v, v))
	# cornice at the top, floor slab in the middle
	for x in range(128):
		for y in range(0, 5):
			img.set_pixel(x, y, Color(1.08, 1.06, 1.02))
		for y in range(60, 66):
			img.set_pixel(x, y, Color(0.78, 0.76, 0.74))
	# windows: two floors, three per floor
	for fy in [8, 72]:
		for wx in [16, 56, 96]:
			_window(img, rng, wx, fy)
	return ImageTexture.create_from_image(img)

static func _window(img: Image, rng: RandomNumberGenerator, x0: int, y0: int) -> void:
	var w := 24
	var h := 34
	var lit: bool = rng.randf() < 0.25
	var curtained: bool = not lit and rng.randf() < 0.3
	var glass: Color = Color(1.0, 0.85, 0.5) if lit else Color(0.22, 0.3, 0.42)
	var frame := Color(0.6, 0.6, 0.6)
	# balcony slab + railing under some windows
	if rng.randf() < 0.4:
		for y in range(y0 + h + 2, y0 + h + 5):
			for x in range(x0 - 3, x0 + w + 3):
				img.set_pixel(x, y, Color(0.72, 0.7, 0.68))
		for x in range(x0 - 3, x0 + w + 3, 3):
			for y in range(y0 + h + 5, y0 + h + 12):
				img.set_pixel(x, y, Color(0.5, 0.5, 0.52))
	# frame
	for y in range(y0 - 2, y0 + h + 2):
		for x in range(x0 - 2, x0 + w + 2):
			img.set_pixel(x, y, frame)
	# glass, with a centre mullion and light curtain tops
	for y in range(y0, y0 + h):
		for x in range(x0, x0 + w):
			var c: Color = glass
			if curtained and y < y0 + 10:
				c = Color(0.92, 0.88, 0.8)
			if x == x0 + w / 2 or y == y0 + h / 2:
				c = frame
			img.set_pixel(x, y, c)
	# AC unit under some windows
	if rng.randf() < 0.35:
		for y in range(y0 + h + 3, y0 + h + 11):
			for x in range(x0 + 2, x0 + 12):
				img.set_pixel(x, y, Color(0.55, 0.56, 0.58))

## 64x64 tile = 3.2 m shopfront strip: sign band, awning, open storefront.
static func _make_shop(s: int) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = s
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	img.fill(Color(0.9, 0.88, 0.84))
	var sign_cols := [Color(0.75, 0.2, 0.15), Color(0.1, 0.4, 0.65), Color(0.85, 0.6, 0.1), Color(0.15, 0.5, 0.25)]
	var sign: Color = sign_cols[rng.randi() % sign_cols.size()]
	# sign band
	for y in range(2, 14):
		for x in range(2, 62):
			img.set_pixel(x, y, sign)
	for y in range(5, 11):
		for x in range(6, 58):
			img.set_pixel(x, y, Color(1, 1, 1))
	# awning stripes
	for y in range(14, 24):
		for x in range(64):
			img.set_pixel(x, y, sign if (x / 6) % 2 == 0 else Color(0.95, 0.95, 0.92))
	# storefront opening with goods on shelves
	for y in range(24, 62):
		for x in range(4, 60):
			img.set_pixel(x, y, Color(0.13, 0.12, 0.12))
	var goods := [Color(0.8, 0.3, 0.2), Color(0.9, 0.7, 0.2), Color(0.3, 0.6, 0.3), Color(0.3, 0.5, 0.8), Color(0.85, 0.85, 0.8)]
	for shelf in [30, 40, 50]:
		for x in range(6, 58):
			img.set_pixel(x, shelf + 6, Color(0.45, 0.32, 0.2))
		var x := 7
		while x < 54:
			var gw: int = rng.randi_range(3, 6)
			var gc: Color = goods[rng.randi() % goods.size()]
			for yy in range(shelf, shelf + 6):
				for xx in range(x, mini(x + gw, 58)):
					img.set_pixel(xx, yy, gc)
			x += gw + rng.randi_range(1, 3)
	# side pillars
	for y in range(64):
		for x in [0, 1, 62, 63]:
			img.set_pixel(x, y, Color(0.75, 0.73, 0.7))
	return ImageTexture.create_from_image(img)

## 64x64 tile = 3.2 m sidewalk: concrete tiles.
static func _make_sidewalk() -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in range(64):
		for x in range(64):
			var v: float = 1.0 + rng.randf_range(-0.05, 0.05)
			if x % 16 == 0 or y % 16 == 0:
				v = 0.72
			img.set_pixel(x, y, Color(v, v, v))
	return ImageTexture.create_from_image(img)
