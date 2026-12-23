class_name AppGames
# Взлом и защита

class Route extends App:
	const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
	var W := 9
	var H := 5
	var CELL := 72.0
	var host := ""
	var tiles := {}
	var solution := {}
	var lit := {}
	var hover := Vector2i(-1, -1)
	var left := 0.0
	var limit := 120.0
	var running := false
	var round_n := 1
	var rounds := 1
	var area: Control
	var bar: ProgressBar
	var info: Label
	var again: Button
	func setup() -> void:
		info = UI.wrap("", 16)
		add_child(info)
		bar = ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size.y = 16
		bar.max_value = 1.0
		bar.step = 0.001
		bar.add_theme_stylebox_override("fill", UI.box(UI.RED))
		add_child(bar)
		area = Control.new()
		area.custom_minimum_size = Vector2(W * CELL + 160, H * CELL + 8)
		area.draw.connect(_paint)
		area.gui_input.connect(_input_area)
		add_child(area)
		again = UI.button("Подключиться ещё раз", start)
		add_child(again)
	func open(h: Variant) -> void:
		host = str(h)
		rounds = 3 if host == "cannery" else 1
		limit = 75.0 if host == "cannery" else 120.0
		round_n = 1
		start()
	func start() -> void:
		again.hide()
		while true:
			_generate()
			if not is_done():
				break
		left = limit
		running = true
		area.queue_redraw()
	func hidden() -> void:
		running = false
	func mid() -> int:
		return H / 2
	func inside(p: Vector2i) -> bool:
		return p.x >= 0 and p.y >= 0 and p.x < W and p.y < H
	func rot(m: int) -> int:
		return ((m << 1) | (m >> 3)) & 15
	func _generate() -> void:
		tiles.clear()
		var s := Vector2i(0, mid())
		var stack := [s]
		tiles[s] = 8
		while not stack.is_empty():
			var c: Vector2i = stack.back()
			var o := []
			for d in 4:
				var n: Vector2i = c + DIRS[d]
				if inside(n) and not tiles.has(n):
					o.append(d)
			if o.is_empty():
				stack.pop_back()
				continue
			var d2: int = o.pick_random()
			var nn: Vector2i = c + DIRS[d2]
			tiles[c] |= 1 << d2
			tiles[nn] = 1 << ((d2 + 2) % 4)
			stack.append(nn)
		tiles[Vector2i(W - 1, mid())] |= 2
		solution = tiles.duplicate()
		for k in tiles:
			for i in randi() % 4:
				tiles[k] = rot(tiles[k])
		_flood()
	func _flood() -> void:
		lit.clear()
		var s := Vector2i(0, mid())
		if not tiles[s] & 8:
			return
		var q := [s]
		lit[s] = true
		while not q.is_empty():
			var c: Vector2i = q.pop_back()
			for d in 4:
				if tiles[c] & (1 << d):
					var n: Vector2i = c + DIRS[d]
					if inside(n) and not lit.has(n) and tiles[n] & (1 << ((d + 2) % 4)):
						lit[n] = true
						q.append(n)
	func is_done() -> bool:
		var e := Vector2i(W - 1, mid())
		return lit.has(e) and bool(tiles[e] & 2)
	func turn(p: Vector2i, n := 1) -> void:
		if not running or not inside(p):
			return
		for i in n:
			tiles[p] = rot(tiles[p])
		Sfx.play("tile", -2, randf_range(0.94, 1.08))
		_flood()
		area.queue_redraw()
		if is_done():
			running = false
			Sfx.play("ok")
			if round_n < rounds:
				round_n += 1
				await get_tree().create_timer(0.8 / Game.speed).timeout
				start()
			else:
				info.text = "Сигнал прошёл."
				await get_tree().create_timer(0.9 / Game.speed).timeout
				win.hide()
				os.enter_host(host)
	func _input_area(e: InputEvent) -> void:
		if e is InputEventMouse:
			hover = Vector2i(((e.position - Vector2(80, 4)) / CELL).floor())
			area.queue_redraw()
		if e is InputEventMouseButton and e.pressed:
			if e.button_index == MOUSE_BUTTON_LEFT:
				turn(hover)
			elif e.button_index == MOUSE_BUTTON_RIGHT:
				turn(hover, 3)
	func _process(d: float) -> void:
		if not running or not win.visible:
			return
		var b := ceili(left)
		left -= d
		if ceili(left) != b and left < 15:
			Sfx.play("tick")
		bar.value = 1.0 - left / limit
		info.text = ("Фильтр %d из %d. " % [round_n, rounds] if rounds > 1 else "") + "Клик поворачивает плитку. Доведи сигнал до шлюза. Тебя заметят через %d с" % ceili(left)
		if left <= 0:
			running = false
			Sfx.play("alarm")
			info.text = "Тебя заметили и отключили. Пароль всё ещё подходит, схема будет новая."
			again.show()
	func _paint() -> void:
		var o := Vector2(80, 4)
		area.draw_rect(Rect2(Vector2.ZERO, area.size), UI.NIGHT)
		for p in tiles:
			var r := Rect2(o + Vector2(p) * CELL, Vector2(CELL, CELL)).grow(-2)
			area.draw_rect(r, Color("23424a") if p == hover else Color("15262b"))
			var on := lit.has(p)
			var c := r.get_center()
			for pass_n in 2:
				var col: Color = (Color(UI.AMBER, 0.25) if on else Color(0, 0, 0, 0.4)) if pass_n == 0 else (UI.AMBER if on else Color("56757a"))
				var w := 20.0 if pass_n == 0 else 9.0
				for d in 4:
					if tiles[p] & (1 << d):
						area.draw_line(c, c + Vector2(DIRS[d]) * CELL / 2, col, w)
				area.draw_circle(c, w * 0.85, col)
		for s in 2:
			var ok := s == 0 or (not tiles.is_empty() and is_done())
			var col := UI.AMBER if ok else UI.RED
			var cx := 40.0 if s == 0 else area.size.x - 40
			var cy := 4 + (mid() + 0.5) * CELL
			area.draw_line(Vector2(cx, cy), Vector2(80 if s == 0 else area.size.x - 80, cy), col, 9)
			area.draw_rect(Rect2(cx - 28, cy - 26, 56, 52), col)
			area.draw_string(UI.bold, Vector2(cx - 28, cy + 6), "ТЫ" if s == 0 else "ШЛЮЗ", HORIZONTAL_ALIGNMENT_CENTER, 56, 16, UI.INK)

class Lock extends App:
	const TRIES := 8
	var code := ""
	var used := 0
	var rows: VBoxContainer
	var input: LineEdit
	var info: Label
	var host := ""
	func setup() -> void:
		add_child(UI.wrap("Четыре разные цифры. После каждой попытки замок отвечает:\n● цифра на своём месте    ○ цифра есть, но место другое", 16))
		var p := UI.panel(UI.bevel(UI.NIGHT, false, 14))
		p.custom_minimum_size.y = 290
		p.size_flags_vertical = SIZE_EXPAND_FILL
		add_child(p)
		rows = UI.col(5)
		p.add_child(rows)
		var h := UI.row(8)
		add_child(h)
		input = LineEdit.new()
		input.max_length = 4
		input.placeholder_text = "Код"
		input.size_flags_horizontal = SIZE_EXPAND_FILL
		input.keep_editing_on_text_submit = true
		input.text_submitted.connect(try_code)
		h.add_child(input)
		h.add_child(UI.button("Проверить", func(): try_code(input.text)))
		info = UI.wrap("", 16)
		add_child(info)
	func open(h: Variant) -> void:
		host = str(h)
		if code == "":
			new_code()
			info.text = "Попыток: %d" % TRIES
		input.grab_focus.call_deferred()
	func new_code() -> void:
		var d := range(10)
		d.shuffle()
		code = "%d%d%d%d" % [d[0], d[1], d[2], d[3]]
		used = 0
		UI.clear(rows)
	static func score(s: String, g: String) -> Vector2i:
		var r := Vector2i.ZERO
		for i in 4:
			if g[i] == s[i]: r.x += 1
			elif g[i] in s: r.y += 1
		return r
	func try_code(g: String) -> void:
		var u := {}
		for ch in g:
			if ch in "0123456789":
				u[ch] = true
		if g.length() != 4 or u.size() != 4:
			info.text = "Нужны четыре разные цифры, например 1234. Попытка не потрачена."
			Sfx.play("err")
			return
		input.clear()
		used += 1
		var s := score(code, g)
		var m := "●".repeat(s.x) + "○".repeat(s.y)
		rows.add_child(UI.label("%d.  %s    %s" % [used, g, m if m != "" else "ничего"], 20, UI.GREEN if s.x == 4 else UI.TEXT, UI.mono))
		if s.x == 4:
			info.text = "Замок открыт."
			Sfx.play("ok")
			await get_tree().create_timer(0.9 / Game.speed).timeout
			win.hide()
			os.enter_host(host)
		elif used >= TRIES:
			var old := code
			new_code()
			info.text = "Был код %s. Замок сменил его, начинай заново. Попыток: %d" % [old, TRIES]
			Sfx.play("alarm")
		else:
			info.text = "Осталось попыток: %d" % (TRIES - used)
			Sfx.play("tile")

class Restore extends App:
	const W := 5
	const H := 4
	var path := ""
	var id := ""
	var order: Array = []
	var pick := -1
	var area: Control
	var tex: Texture2D
	var info: Label
	var C := Vector2(152, 142)
	func setup() -> void:
		info = UI.wrap("Файл повреждён. Выбери кусочек, потом другой, и они поменяются местами. Правильные закрепляются.", 16)
		add_child(info)
		area = Control.new()
		area.custom_minimum_size = Vector2(W, H) * C
		area.draw.connect(_paint)
		area.gui_input.connect(func(e):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				tap(int(e.position.x / C.x) + int(e.position.y / C.y) * W))
		add_child(area)
	func open(p: Variant) -> void:
		path = str(p)
		id = DFiles.F[path].id
		tex = load("res://img/%s.jpg" % id)
		if order.is_empty():
			order = range(W * H)
			while range(W * H).any(func(i): return order[i] == i):
				order.shuffle()
		area.queue_redraw()
	func tap(i: int) -> void:
		if i < 0 or i >= W * H or order[i] == i:
			return
		if pick < 0:
			pick = i
			Sfx.play("click")
		elif pick == i:
			pick = -1
		else:
			var t: int = order[i]
			order[i] = order[pick]
			order[pick] = t
			var good: bool = order[i] == i or order[pick] == pick
			pick = -1
			Sfx.play("ok" if good else "tile", -8 if good else 0)
			if range(W * H).all(func(k): return order[k] == k):
				Sfx.play("win")
				info.text = "Фото восстановлено."
				Game.set_flag(DFiles.F[path].flag)
				await get_tree().create_timer(1.2 / Game.speed).timeout
				win.hide()
				os.launch("photo", id)
		area.queue_redraw()
	func _paint() -> void:
		if tex == null:
			return
		var s := tex.get_size() / Vector2(W, H)
		for i in W * H:
			var r := Rect2(Vector2(i % W, i / W) * C, C)
			var k: int = order[i]
			area.draw_texture_rect_region(tex, r, Rect2(Vector2(k % W, k / W) * s, s), Color.WHITE if k == i else Color(0.78, 0.85, 0.85))
			if k != i:
				area.draw_rect(r.grow(-1), Color(0, 0, 0, 0.7), false, 2)
			if i == pick:
				area.draw_rect(r.grow(-2), UI.AMBER, false, 5)

class Tuner extends App:
	var kind := ""
	var target := [3.0, 0.7, 0.3]
	var sl: Array[HSlider] = []
	var area: Control
	var info: Label
	var t := 0.0
	var held := 0.0
	var round_n := 1
	var rounds := 1
	var done := true
	func setup() -> void:
		info = UI.wrap("", 16)
		add_child(info)
		area = Control.new()
		area.custom_minimum_size = Vector2(720, 260)
		area.draw.connect(_paint)
		add_child(area)
		for d in [["Частота", 1.0, 8.0], ["Высота", 0.1, 1.0], ["Сдвиг", 0.0, 1.0]]:
			var h := UI.row(8)
			var l := UI.label(d[0], 16)
			l.custom_minimum_size.x = 90
			h.add_child(l)
			var s := HSlider.new()
			s.min_value = d[1]
			s.max_value = d[2]
			s.step = 0.01
			s.size_flags_horizontal = SIZE_EXPAND_FILL
			s.custom_minimum_size.y = 30
			h.add_child(s)
			sl.append(s)
			add_child(h)
	func open(k: Variant) -> void:
		kind = str(k)
		rounds = 3 if kind == "air" else 1
		round_n = 1
		Sfx.loop("static", -20, "Sfx", 0.2)
		_new()
	func hidden() -> void:
		done = true
		Sfx.unloop("static")
	func _new() -> void:
		done = false
		held = 0
		target = [randf_range(2.0, 7.2), randf_range(0.35, 0.95), randf_range(0.1, 0.9)]
		sl[0].value = 1.0 if target[0] > 4 else 8.0
		sl[1].value = 0.2
		sl[2].value = 0.0
	func quality() -> float:
		var a: float = absf(sl[0].value - target[0]) / 0.14
		var b: float = absf(sl[1].value - target[1]) / 0.08
		var c: float = absf(wrapf(sl[2].value - target[2], -0.5, 0.5)) / 0.06
		return maxf(a, maxf(b, c))
	func _process(d: float) -> void:
		if done or not win.visible:
			return
		t += d
		var q := quality()
		Sfx.loop("static", clampf(-34 + q * 3, -34, -14), "Sfx", 0.0)
		held = held + d * Game.speed if q < 1.0 else 0.0
		info.text = ("Волна %d из %d. " % [round_n, rounds] if rounds > 1 else "") + ("Держи… почти поймано." if held > 0 else "Подгони янтарную волну под зелёную.")
		if held > 0.7:
			Sfx.play("ok")
			if round_n < rounds:
				round_n += 1
				_new()
			else:
				done = true
				Sfx.unloop("static")
				if kind == "air":
					Game.set_flag("onair")
					os.glitch(0.8)
				else:
					Game.set_flag("memo")
				win.hide()
				if kind != "air":
					os.launch("audio", "memo_1109")
		area.queue_redraw()
	func _wave(f: float, a: float, p: float, col: Color, w: float, n: float) -> void:
		var pts := PackedVector2Array()
		for i in 181:
			var x := i / 180.0
			pts.append(Vector2(x * area.size.x, area.size.y / 2 - sin(TAU * (x * f + p)) * a * area.size.y * 0.44 + randf_range(-n, n)))
		area.draw_polyline(pts, col, w, true)
	func _paint() -> void:
		area.draw_rect(Rect2(Vector2.ZERO, area.size), UI.NIGHT)
		for i in range(1, 12):
			area.draw_line(Vector2(i * area.size.x / 12, 0), Vector2(i * area.size.x / 12, area.size.y), Color(1, 1, 1, 0.05))
		for i in range(1, 6):
			area.draw_line(Vector2(0, i * area.size.y / 6), Vector2(area.size.x, i * area.size.y / 6), Color(1, 1, 1, 0.05))
		var q := clampf(quality(), 0, 6)
		_wave(target[0], target[1], target[2], UI.GREEN, 4, 1.0 + q * 1.4)
		_wave(sl[0].value, sl[1].value, sl[2].value, UI.AMBER, 3, 0.0)

class Defense extends App:
	const GOOD := ["owl_core", "mail", "sound", "video", "lantern", "radio", "disk", "printer", "clock", "modem", "notes", "tape"]
	const BAD := ["ow1_core", "owl_c0re", "mai1", "maiil", "s0und", "sound_", "vide0", "vidio", "lantem", "1antern", "radi0", "dlsk", "prlnter", "cl0ck", "modern", "n0tes", "tape2", "owl_cone"]
	var procs := []
	var leak := 0.0
	var left := 45.0
	var spawn := 0.0
	var running := false
	var list: GridContainer
	var bar: ProgressBar
	var info: Label
	var btn: Button
	func setup() -> void:
		info = UI.wrap("В систему лезут чужие процессы. Они маскируются под обычные программы, но в названии есть ошибка. Кликни, чтобы закрыть. Настоящие не трогай.", 16)
		add_child(info)
		bar = ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size.y = 20
		bar.add_theme_stylebox_override("fill", UI.box(UI.RED))
		add_child(bar)
		var p := UI.panel(UI.bevel(UI.NIGHT, false, 10))
		p.size_flags_vertical = SIZE_EXPAND_FILL
		add_child(p)
		list = GridContainer.new()
		list.columns = 4
		list.add_theme_constant_override("h_separation", 8)
		list.add_theme_constant_override("v_separation", 8)
		p.add_child(list)
		btn = UI.button("Начать защиту", start, "shield")
		add_child(btn)
	func start() -> void:
		btn.hide()
		UI.clear(list)
		procs = []
		leak = 0
		left = 45.0
		spawn = 0.5
		running = true
		Sfx.play("alarm")
		for g in GOOD:
			_add(g, false)
	func _add(n: String, bad: bool) -> void:
		var b := Button.new()
		b.text = n
		b.custom_minimum_size = Vector2(172, 42)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_override("font", UI.mono)
		b.add_theme_font_size_override("font_size", 19)
		var e := {"n": n, "bad": bad, "b": b}
		b.pressed.connect(kill.bind(e))
		procs.append(e)
		list.add_child(b)
		list.move_child(b, randi() % list.get_child_count())
	func kill(e: Dictionary) -> void:
		if not running:
			return
		if e.bad:
			Sfx.play("tile", 0, 1.3)
			procs.erase(e)
			e.b.queue_free()
		else:
			Sfx.play("err")
			leak += 12
			os.glitch(0.25)
	func _process(d: float) -> void:
		if not running:
			return
		left -= d * Game.speed
		spawn -= d * Game.speed
		var hard := 1.25 if Game.has("told_heron") else 1.0
		var bad := procs.filter(func(p): return p.bad)
		if spawn <= 0 and left > 3 and procs.size() < 28:
			var used := bad.map(func(p): return p.n)
			var pool := BAD.filter(func(n): return not n in used)
			if not pool.is_empty():
				_add(pool.pick_random(), true)
			spawn = lerpf(2.6, 1.1, 1.0 - left / 45.0) / hard
		leak += bad.size() * d * 1.9 * hard * Game.speed
		bar.value = leak
		info.text = "Украдено данных: %d%%. Продержись ещё %d с. Чужие имена отличаются одной буквой." % [int(leak), maxi(0, ceili(left))]
		if leak >= 100:
			running = false
			Sfx.play("alarm")
			info.text = "Они успели скопировать часть диска, и пришлось выдернуть модем. Попробуй ещё раз."
			btn.text = "Ещё раз"
			btn.show()
		elif left <= 0:
			running = false
			Sfx.play("win")
			Game.set_flag("defended")
			win.hide()
