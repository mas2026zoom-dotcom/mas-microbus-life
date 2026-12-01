class_name ModalPanels
extends RefCounted
## Settings and fuel-station dialogs. Built in code, standard Controls.

static func _base(title: String, size: Vector2) -> Dictionary:
	var vp: Vector2 = Engine.get_main_loop().root.get_visible_rect().size
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.1, 0.14, 0.96)
	sb.set_corner_radius_all(18)
	sb.set_border_width_all(2)
	sb.border_color = Color(1, 1, 1, 0.3)
	sb.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = size
	panel.size = size
	panel.position = (vp - size) * 0.5
	shade.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var t := Label.new()
	t.text = title
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 30)
	t.add_theme_color_override("font_color", Color(1, 0.9, 0.4))
	box.add_child(t)
	return {"shade": shade, "panel": panel, "box": box}

static func _btn(text: String, px: int = 22, minw: float = 0.0) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", px)
	b.custom_minimum_size = Vector2(minw, 52)
	return b

static func _row(box: Control, caption: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var l := Label.new()
	l.text = caption
	l.custom_minimum_size = Vector2(230, 48)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 22)
	h.add_child(l)
	box.add_child(h)
	return h

static func _slider(row: HBoxContainer, lo: float, hi: float, val: float, step: float, cb: Callable) -> HSlider:
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = val
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size = Vector2(260, 48)
	s.value_changed.connect(cb)
	row.add_child(s)
	return s

## on_close is called when the dialog closes. Returns the root control to add with Hud.add_modal.
static func settings(hud: Hud, on_apply: Callable, on_close: Callable, on_edit: Callable, on_reset_progress: Callable) -> Control:
	var d: Dictionary = _base("الإعدادات", Vector2(760, 640))
	var box: VBoxContainer = d["box"]
	var cfg: Dictionary = GameState.settings
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 8)
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(inner)

	var r1 := _row(inner, "حجم الأزرار")
	_slider(r1, 0.7, 1.25, float(cfg["button_scale"]), 0.05, func(v): cfg["button_scale"] = v; on_apply.call())
	var r2 := _row(inner, "مكان الأزرار")
	var edit := _btn("تعديل", 22, 150)
	edit.pressed.connect(func(): on_edit.call())
	r2.add_child(edit)
	var rst := _btn("إعادة ضبط", 22, 150)
	rst.pressed.connect(func(): hud.reset_layout())
	r2.add_child(rst)
	var r3 := _row(inner, "حساسية الكاميرا")
	_slider(r3, 0.4, 2.5, float(cfg["camera_sensitivity"]), 0.1, func(v): cfg["camera_sensitivity"] = v; on_apply.call())
	var r4 := _row(inner, "مستوى الصوت")
	_slider(r4, 0.0, 1.0, float(cfg["master_volume"]), 0.05, func(v): cfg["master_volume"] = v; on_apply.call())
	var r5 := _row(inner, "الرسومات")
	var gfx_names := ["منخفضة", "متوسطة", "عالية"]
	var gfx_buttons: Array = []
	for i in range(3):
		var b := _btn(gfx_names[i], 20, 110)
		b.toggle_mode = true
		b.button_pressed = int(cfg["graphics_quality"]) == i
		var idx: int = i
		b.pressed.connect(func():
			cfg["graphics_quality"] = idx
			for j in range(gfx_buttons.size()):
				gfx_buttons[j].button_pressed = j == idx
			on_apply.call())
		gfx_buttons.append(b)
		r5.add_child(b)
	var r6 := _row(inner, "الإطارات في الثانية")
	var fps_buttons: Array = []
	for fps in [30, 60]:
		var fb := _btn(str(fps), 20, 110)
		fb.toggle_mode = true
		fb.button_pressed = int(cfg["fps_cap"]) == fps
		var val: int = fps
		fb.pressed.connect(func():
			cfg["fps_cap"] = val
			for j in range(fps_buttons.size()):
				fps_buttons[j].button_pressed = (30 if j == 0 else 60) == val
			on_apply.call())
		fps_buttons.append(fb)
		r6.add_child(fb)
	var r7 := _row(inner, "سعر لتر البنزين (ج)")
	var price := Label.new()
	price.add_theme_font_size_override("font_size", 24)
	price.custom_minimum_size = Vector2(90, 48)
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	price.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	price.text = "%.0f" % float(cfg["fuel_price"])
	var minus := _btn("-", 26, 70)
	minus.pressed.connect(func():
		cfg["fuel_price"] = maxf(float(cfg["fuel_price"]) - 1.0, 5.0)
		price.text = "%.0f" % float(cfg["fuel_price"]))
	var plus := _btn("+", 26, 70)
	plus.pressed.connect(func():
		cfg["fuel_price"] = minf(float(cfg["fuel_price"]) + 1.0, 100.0)
		price.text = "%.0f" % float(cfg["fuel_price"]))
	r7.add_child(minus)
	r7.add_child(price)
	r7.add_child(plus)
	var r8 := _row(inner, "حفظ اللعبة")
	var sv := _btn("احفظ دلوقتي", 22, 200)
	sv.pressed.connect(func():
		SaveSystem.save_game()
		GameState.message.emit("اللعبة اتحفظت", "good"))
	r8.add_child(sv)
	var r9 := _row(inner, "مسح التقدم")
	var wipe := _btn("ابدأ من الأول", 22, 200)
	var armed := [false]
	wipe.pressed.connect(func():
		if not armed[0]:
			armed[0] = true
			wipe.text = "اضغط تاني للتأكيد"
		else:
			on_reset_progress.call())
	r9.add_child(wipe)
	var close := _btn("إغلاق", 26)
	close.pressed.connect(func(): on_close.call())
	box.add_child(close)
	return d["shade"]

## Fuel station dialog. on_close is called when done.
static func station(bus: Microbus, on_close: Callable) -> Control:
	var d: Dictionary = _base("محطة بنزين", Vector2(620, 470))
	var box: VBoxContainer = d["box"]
	var info := Label.new()
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_font_size_override("font_size", 22)
	box.add_child(info)
	var receipt := Label.new()
	receipt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	receipt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	receipt.custom_minimum_size = Vector2(560, 100)
	receipt.add_theme_font_size_override("font_size", 21)
	receipt.add_theme_color_override("font_color", Color(0.6, 1.0, 0.7))
	var refresh := func():
		info.text = "سعر اللتر: %.0f ج   |   البنزين: %.1f / %.0f لتر   |   فلوسك: %d ج" % [Economy.fuel_price(), GameState.fuel, GameState.FUEL_CAPACITY, GameState.money]
	refresh.call()
	var fill := func(litres: float):
		var rc: Dictionary = bus.fuel.refuel(litres)
		if rc["ok"]:
			receipt.text = "فاتورة\n%.1f لتر × %.0f ج = %d ج\nالباقي معاك: %d ج" % [rc["litres"], rc["price"], rc["total"], GameState.money]
			receipt.add_theme_color_override("font_color", Color(0.6, 1.0, 0.7))
		else:
			receipt.text = rc["reason"]
			receipt.add_theme_color_override("font_color", Color(1.0, 0.6, 0.5))
		refresh.call()
	for opt in [["10 لتر", 10.0], ["20 لتر", 20.0], ["ملا الخزان", 100.0]]:
		var b := _btn(opt[0], 24)
		var amount: float = opt[1]
		b.pressed.connect(func(): fill.call(amount))
		box.add_child(b)
	box.add_child(receipt)
	var close := _btn("خروج", 26)
	close.pressed.connect(func(): on_close.call())
	box.add_child(close)
	return d["shade"]

## Route-line picker shown inside a station (spec section 3: نظام الخريطة/الخطوط).
## lines: [{"to": String, "km": float}]; on_pick(to) gets "" for the city line.
static func lines(station_town: String, lines: Array, on_pick: Callable, on_close: Callable) -> Control:
	var d: Dictionary = _base("موقف " + station_town + " - اختر الخط", Vector2(620, 520))
	var box: VBoxContainer = d["box"]
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(560, 330)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(vb)
	box.add_child(scroll)
	var city_btn := _btn("خط داخلي - جوه " + station_town, 22)
	city_btn.pressed.connect(func(): on_pick.call(""))
	vb.add_child(city_btn)
	for ln in lines:
		var b := _btn("خط %s - %s   (%.1f كم)" % [station_town, ln["to"], ln["km"]], 22)
		var dest: String = ln["to"]
		b.pressed.connect(func(): on_pick.call(dest))
		vb.add_child(b)
	var close := _btn("خروج", 26)
	close.pressed.connect(func(): on_close.call())
	box.add_child(close)
	return d["shade"]

## Supermarket (spec section 23): buy products into the inventory, use items
## from the bag. life is the LifeManager; on_change refreshes HUD stats.
static func shop(shop_name: String, life: LifeManager, on_close: Callable) -> Control:
	var d: Dictionary = _base(shop_name, Vector2(640, 560))
	var box: VBoxContainer = d["box"]
	var info := Label.new()
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_font_size_override("font_size", 20)
	box.add_child(info)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(580, 330)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(vb)
	box.add_child(scroll)
	var refresh := func():
		info.text = "فلوسك: %d ج   |   الطاقة: %d%%" % [GameState.money, int(GameState.energy)]
	var buy_title := Label.new()
	buy_title.text = "- اشتري -"
	buy_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	buy_title.add_theme_font_size_override("font_size", 20)
	vb.add_child(buy_title)
	for p in Economy.SHOP_PRODUCTS:
		var b := _btn("%s - %d ج (+%d طاقة)" % [p["name"], p["price"], p["energy"]], 20)
		var prod: Dictionary = p
		b.pressed.connect(func():
			if life.buy_product(prod):
				refresh.call()
			else:
				GameState.message.emit("فلوسك مش كفاية", "bad"))
		vb.add_child(b)
	var use_title := Label.new()
	use_title.text = "- الشنطة (كل / اشرب) -"
	use_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	use_title.add_theme_font_size_override("font_size", 20)
	vb.add_child(use_title)
	var use_row := HBoxContainer.new()
	use_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(use_row)
	var rebuild_bag := func():
		for c in use_row.get_children():
			c.queue_free()
		for p in Economy.SHOP_PRODUCTS:
			var n: int = int(GameState.inventory.get(p["id"], 0))
			if n <= 0:
				continue
			var b := _btn("%s x%d" % [p["name"], n], 18)
			var pid: String = p["id"]
			b.pressed.connect(func():
				life.use_product(pid)
				refresh.call())
			use_row.add_child(b)
	refresh.call()
	rebuild_bag.call()
	# rebuild the bag counts after every buy/use
	var timer := Timer.new()
	timer.wait_time = 1.0
	timer.autostart = true
	timer.timeout.connect(func(): refresh.call(); rebuild_bag.call())
	d["shade"].add_child(timer)
	var close := _btn("خروج", 26)
	close.pressed.connect(func(): on_close.call())
	box.add_child(close)
	return d["shade"]

## House door (spec section 24): buy the house or enter it when owned.
static func house_door(h: Dictionary, life: LifeManager, on_enter: Callable, on_close: Callable) -> Control:
	var d: Dictionary = _base(h["name"], Vector2(560, 330))
	var box: VBoxContainer = d["box"]
	var info := Label.new()
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_font_size_override("font_size", 22)
	info.text = "بيتك - ادخل براحتك" if h["owned"] else "السعر: %d ج   |   فلوسك: %d ج" % [h["price"], GameState.money]
	box.add_child(info)
	if h["owned"]:
		var enter := _btn("دخول البيت", 24)
		enter.pressed.connect(func(): on_enter.call())
		box.add_child(enter)
	else:
		var buy := _btn("اشتري البيت", 24)
		buy.pressed.connect(func():
			if life.buy_house(h):
				GameState.message.emit("مبروك! البيت بقى بتاعك", "good")
				on_close.call()
			else:
				GameState.message.emit("فلوسك مش كفاية للبيت ده", "bad"))
		box.add_child(buy)
	var close := _btn("خروج", 26)
	close.pressed.connect(func(): on_close.call())
	box.add_child(close)
	return d["shade"]

## Inside an owned house: rest, save, leave.
static func house_inside(h: Dictionary, on_sleep: Callable, on_save: Callable, on_exit: Callable) -> Control:
	var d: Dictionary = _base("بيتك - " + h["name"], Vector2(560, 360))
	var box: VBoxContainer = d["box"]
	var info := Label.new()
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_font_size_override("font_size", 20)
	box.add_child(info)
	var refresh := func():
		info.text = "الطاقة: %d%%   |   فلوسك: %d ج" % [int(GameState.energy), GameState.money]
	refresh.call()
	var sleep_btn := _btn("نام (ترجع الطاقة كاملة)", 22)
	sleep_btn.pressed.connect(func():
		on_sleep.call()
		refresh.call())
	box.add_child(sleep_btn)
	var save_btn := _btn("احفظ اللعبة", 22)
	save_btn.pressed.connect(func(): on_save.call())
	box.add_child(save_btn)
	var exit_btn := _btn("اخرج من البيت", 24)
	exit_btn.pressed.connect(func(): on_exit.call())
	box.add_child(exit_btn)
	return d["shade"]

## Workshop (spec section 25): engine / speed / fuel-economy upgrades.
## Prices come only from EconomyManager.
static func workshop(bus: Microbus, on_close: Callable) -> Control:
	var d: Dictionary = _base("الورشة - تطوير المكروباص", Vector2(640, 560))
	var box: VBoxContainer = d["box"]
	var info := Label.new()
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_font_size_override("font_size", 20)
	box.add_child(info)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(580, 350)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(vb)
	box.add_child(scroll)
	var refresh := func():
		var u: Dictionary = GameState.upgrades
		var eng: Dictionary = Economy.ENGINE_TIERS[clampi(int(u.get("engine", 0)), 0, Economy.ENGINE_TIERS.size() - 1)]
		info.text = "فلوسك: %d ج   |   المحرك: %s   |   أقصى سرعة: %d كم/س" % [GameState.money, eng["name"], int(Economy.max_speed_kmh(u))]
	# engine tiers
	for i in range(1, Economy.ENGINE_TIERS.size()):
		var t: Dictionary = Economy.ENGINE_TIERS[i]
		var idx := i
		var b := _btn("محرك: %s - %d ج" % [t["name"], t["price"]], 19)
		b.pressed.connect(func():
			if int(GameState.upgrades.get("engine", 0)) >= idx:
				GameState.message.emit("عندك المحرك ده أو أحسن", "info")
			elif GameState.money < int(t["price"]):
				GameState.message.emit("فلوسك مش كفاية", "bad")
			else:
				GameState.add_money(-int(t["price"]), t["name"])
				GameState.upgrades["engine"] = idx
				GameState.message.emit("اتركب: " + str(t["name"]), "good")
				SaveSystem.save_game()
			refresh.call())
		vb.add_child(b)
	# speed upgrades
	for i in range(Economy.SPEED_UPGRADES.size()):
		var su: Array = Economy.SPEED_UPGRADES[i]
		var idx := i + 1
		var b := _btn("سرعة قصوى %d كم/س - %d ج" % [su[0], su[1]], 19)
		b.pressed.connect(func():
			if int(GameState.upgrades.get("speed", 0)) >= idx:
				GameState.message.emit("التطوير ده عندك خلاص", "info")
			elif GameState.money < int(su[1]):
				GameState.message.emit("فلوسك مش كفاية", "bad")
			else:
				GameState.add_money(-int(su[1]), "تطوير سرعة")
				GameState.upgrades["speed"] = idx
				GameState.message.emit("السرعة القصوى بقت %d كم/س" % su[0], "good")
				SaveSystem.save_game()
			refresh.call())
		vb.add_child(b)
	# fuel economy
	for i in range(Economy.FUEL_ECO_UPGRADES.size()):
		var fe: Array = Economy.FUEL_ECO_UPGRADES[i]
		var idx := i + 1
		var b := _btn("توفير بنزين %d%% - %d ج" % [int(fe[0] * 100), fe[1]], 19)
		b.pressed.connect(func():
			if int(GameState.upgrades.get("fuel_eco", 0)) >= idx:
				GameState.message.emit("التطوير ده عندك خلاص", "info")
			elif GameState.money < int(fe[1]):
				GameState.message.emit("فلوسك مش كفاية", "bad")
			else:
				GameState.add_money(-int(fe[1]), "توفير بنزين")
				GameState.upgrades["fuel_eco"] = idx
				GameState.message.emit("استهلاك البنزين قل %d%%" % int(fe[0] * 100), "good")
				SaveSystem.save_game()
			refresh.call())
		vb.add_child(b)
	refresh.call()
	var close := _btn("خروج", 26)
	close.pressed.connect(func(): on_close.call())
	box.add_child(close)
	return d["shade"]

## Missions panel (spec section 28): progress chain + daily missions.
static func missions(mgr: MissionManager, on_close: Callable) -> Control:
	var d: Dictionary = _base("المهام والإنجازات", Vector2(640, 560))
	var box: VBoxContainer = d["box"]
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(580, 400)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(vb)
	box.add_child(scroll)
	for m in mgr.panel_data():
		var row := Label.new()
		row.text = "%s  %s   (%s)" % [m["status"], m["title"], m["reward"]]
		row.add_theme_font_size_override("font_size", 22)
		vb.add_child(row)
		if m["hint"] != "" and m["status"] == "▶":
			var hint := Label.new()
			hint.text = "      " + m["hint"]
			hint.add_theme_font_size_override("font_size", 18)
			hint.add_theme_color_override("font_color", Color(0.8, 0.8, 0.6))
			vb.add_child(hint)
	var close := _btn("خروج", 26)
	close.pressed.connect(func(): on_close.call())
	box.add_child(close)
	return d["shade"]
