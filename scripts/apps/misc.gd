class_name AppMisc
# Небольшие программы

class Viewer extends App:
	var t: Label
	func setup() -> void:
		var p := UI.panel(UI.bevel(UI.PAPER, false, 20))
		p.size_flags_vertical = SIZE_EXPAND_FILL
		t = UI.wrap("", 17, UI.INK, UI.mono)
		t.add_theme_constant_override("line_spacing", 4)
		p.add_child(UI.scroll(t))
		add_child(p)
	func open(k: Variant) -> void:
		t.text = DFiles.F[k].text
		win.title_label.text = str(k).get_file()
		(t.get_parent() as ScrollContainer).scroll_vertical = 0
		Sfx.play("paper", -6)
		Game.set_flag(DFiles.F[k].get("flag", ""))

class Notes extends App:
	var e: TextEdit
	func shown() -> void:
		e.grab_focus.call_deferred()
	func setup() -> void:
		e = TextEdit.new()
		e.size_flags_vertical = SIZE_EXPAND_FILL
		e.text = Game.notes
		e.placeholder_text = "Записывай сюда числа, имена и подозрения. Всё сохраняется."
		e.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		e.add_theme_font_override("font", UI.mono)
		e.text_changed.connect(func():
			Game.notes = e.text
			Game.save_game())
		add_child(e)

class Hints extends App:
	var box: VBoxContainer
	func setup() -> void:
		box = UI.col(10)
		add_child(UI.scroll(box))
		Game.flag_set.connect(func(_f): refresh())
		refresh()
	func shown() -> void:
		refresh()
	func refresh() -> void:
		UI.clear(box)
		var left := Game.leads_left()
		if left.is_empty():
			box.add_child(UI.wrap("Все цели ночи выполнены. Ответь на вопросы в «Деле» и выключай компьютер." if Game.night < 7 else "Дальше только твоё решение."))
		else:
			box.add_child(UI.wrap("К каждой цели три подсказки. Третья почти всегда готовый ответ.", 15))
		for l in left:
			var n := int(Game.hints.get(l[0], 0))
			box.add_child(UI.wrap(l[1], 18, UI.INK, UI.weight(UI.sans, 700)))
			for i in n:
				box.add_child(UI.wrap("%d. %s" % [i + 1, l[2][i]], 16))
			if n < 3:
				box.add_child(UI.button("Подсказка %d из 3" % (n + 1), func():
					Game.hints[l[0]] = n + 1
					Game.save_game()
					Sfx.play("paper")
					refresh(), "hint"))
			box.add_child(HSeparator.new())

class Music extends App:
	var now: Label
	func setup() -> void:
		now = UI.wrap("Ничего не играет", 18, UI.INK, UI.weight(UI.sans, 700))
		add_child(now)
		for s in DMisc.SONGS:
			add_child(UI.button("► " + s[1], func():
				Sfx.play_song(s[0])
				refresh()))
		add_child(UI.button("■ Тишина", func():
			Sfx.play_song("")
			refresh()))
		refresh()
	func shown() -> void:
		refresh()
	func refresh() -> void:
		now.text = "Ничего не играет"
		for s in DMisc.SONGS:
			if s[0] == Sfx.song:
				now.text = "Играет: " + s[1]

class System extends App:
	func setup() -> void:
		for s in [["sfx", "Звуки"], ["music", "Музыка"], ["amb", "Шум компьютера и дождь"], ["crt", "Эффект старого монитора"]]:
			add_child(UI.label(s[1], 16))
			var h := HSlider.new()
			h.max_value = 1.0
			h.step = 0.05
			h.value = Game.opt[s[0]]
			h.custom_minimum_size.y = 28
			h.value_changed.connect(func(x):
				Game.opt[s[0]] = x
				Game.apply_audio()
				Game.save_game()
				os.root.apply_options())
			add_child(h)
		add_child(UI.button("Во весь экран (F11)", func(): os.root.toggle_full()))
		add_child(UI.button("Сохранить и выйти в меню", func(): os.root.to_menu()))
		add_child(UI.wrap("Игра сохраняется сама после каждого шага.", 14, UI.DARK.darkened(0.2)))

class Mines extends App:
	const W := 12
	const H := 9
	const N := 16
	var cells := []
	var state := {}
	var over := false
	var msg: Label
	var grid: GridContainer
	func setup() -> void:
		var h := UI.row(8)
		add_child(h)
		msg = UI.wrap("Левая кнопка открывает, правая ставит флажок.", 15)
		h.add_child(msg)
		h.add_child(UI.button("Заново", start))
		grid = GridContainer.new()
		grid.columns = W
		grid.add_theme_constant_override("h_separation", 0)
		grid.add_theme_constant_override("v_separation", 0)
		add_child(grid)
		start()
	func start() -> void:
		UI.clear(grid)
		cells = []
		state = {}
		over = false
		msg.text = "Левая кнопка открывает, правая ставит флажок."
		for i in W * H:
			var b := Button.new()
			b.custom_minimum_size = Vector2(38, 38)
			b.focus_mode = Control.FOCUS_NONE
			b.add_theme_font_override("font", UI.bold)
			b.add_theme_font_size_override("font_size", 18)
			for s in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(s, UI.bevel(UI.FACE, s != "pressed", 2))
			b.gui_input.connect(_click.bind(i))
			grid.add_child(b)
			cells.append(b)
	func near(i: int) -> Array:
		var r := []
		for y in range(-1, 2):
			for x in range(-1, 2):
				var p := Vector2i(i % W + x, i / W + y)
				if (x or y) and p.x >= 0 and p.y >= 0 and p.x < W and p.y < H:
					r.append(p.y * W + p.x)
		return r
	func _click(e: InputEvent, i: int) -> void:
		if over or not (e is InputEventMouseButton and e.pressed):
			return
		if not state.has("mines"):
			var pool := range(W * H).filter(func(k): return k != i and not k in near(i))
			pool.shuffle()
			state.mines = pool.slice(0, N)
			state.open = {}
			state.flag = {}
		if e.button_index == MOUSE_BUTTON_RIGHT and not state.open.has(i):
			if state.flag.has(i): state.flag.erase(i)
			else: state.flag[i] = true
			cells[i].text = "▲" if state.flag.has(i) else ""
			cells[i].add_theme_color_override("font_color", UI.RED)
			Sfx.play("tile")
		elif e.button_index == MOUSE_BUTTON_LEFT and not state.flag.has(i):
			if i in state.mines:
				over = true
				for m in state.mines:
					cells[m].text = "●"
				msg.text = "Бум. Уолт говорит, в войну было так же."
				Sfx.play("err")
				return
			_reveal(i)
			Sfx.play("tick", -6)
			if state.open.size() == W * H - N:
				over = true
				msg.text = "Фарватер чист!"
				Sfx.play("win")
	func _reveal(i: int) -> void:
		var q := [i]
		while not q.is_empty():
			var c: int = q.pop_back()
			if state.open.has(c):
				continue
			state.open[c] = true
			state.flag.erase(c)
			var n := near(c).filter(func(k): return k in state.mines).size()
			cells[c].text = str(n) if n else ""
			cells[c].add_theme_color_override("font_color", [UI.INK, Color("1f5fa8"), Color("2f7d3a"), Color("b5301a"), Color("5a2a8a"), Color("7a4a12"), UI.TEAL, UI.INK, UI.INK][n])
			for s in ["normal", "hover", "pressed"]:
				cells[c].add_theme_stylebox_override(s, UI.box(UI.PAPER, UI.DARK, 1))
			if n == 0:
				q.append_array(near(c))

class Eel extends App:
	const W := 26
	const H := 17
	const C := 22.0
	var body: Array = []
	var dir := Vector2i.RIGHT
	var want := Vector2i.RIGHT
	var food := Vector2i(18, 8)
	var t := 0.0
	var alive := false
	var area: Control
	var msg: Label
	func setup() -> void:
		msg = UI.wrap("Стрелки или WASD. Пробел: начать. Рекорд Бисквита: 24", 15)
		add_child(msg)
		area = Control.new()
		area.custom_minimum_size = Vector2(W, H) * C
		area.draw.connect(_paint)
		add_child(area)
		start(false)
	func start(go := true) -> void:
		body = [Vector2i(8, 8), Vector2i(7, 8), Vector2i(6, 8)]
		dir = Vector2i.RIGHT
		want = dir
		alive = go
		area.queue_redraw()
	func hidden() -> void:
		alive = false
	func _unhandled_key_input(e: InputEvent) -> void:
		if not win.visible or not win.active or not e.is_pressed():
			return
		var d: Variant = {KEY_UP: Vector2i.UP, KEY_W: Vector2i.UP, KEY_DOWN: Vector2i.DOWN, KEY_S: Vector2i.DOWN, KEY_LEFT: Vector2i.LEFT, KEY_A: Vector2i.LEFT, KEY_RIGHT: Vector2i.RIGHT, KEY_D: Vector2i.RIGHT}.get(e.physical_keycode if e.physical_keycode else e.keycode)
		if d != null and d != -dir:
			want = d
		elif e.keycode == KEY_SPACE and not alive:
			start()
	func _process(dt: float) -> void:
		if not alive or not win.visible:
			return
		t += dt
		if t < maxf(0.06, 0.14 - body.size() * 0.0025):
			return
		t = 0
		dir = want
		var h: Vector2i = body[0] + dir
		if h.x < 0 or h.y < 0 or h.x >= W or h.y >= H or h in body.slice(0, -1):
			alive = false
			Sfx.play("err")
			var n := body.size() - 3
			var best := maxi(n, int(Game.records.snake))
			Game.records.snake = best
			Game.save_game()
			msg.text = "Съедено: %d. Твой рекорд: %d. %s Пробел: ещё раз." % [n, best, "Бисквит в ярости!" if n > 24 else "Рекорд Бисквита: 24."]
			return
		body.push_front(h)
		if h == food:
			Sfx.play("ok", -8)
			while food in body:
				food = Vector2i(randi() % W, randi() % H)
			msg.text = "Съедено: %d" % (body.size() - 3)
		else:
			body.pop_back()
		area.queue_redraw()
	func _paint() -> void:
		area.draw_rect(Rect2(Vector2.ZERO, Vector2(W, H) * C), UI.NIGHT)
		for i in range(body.size() - 1, -1, -1):
			area.draw_circle((Vector2(body[i]) + Vector2(0.5, 0.5)) * C, C * (0.5 if i == 0 else 0.42), UI.GREEN if i else UI.GREEN.lightened(0.3))
		area.draw_circle((Vector2(body[0]) + Vector2(0.5, 0.5)) * C + Vector2(dir) * 4, 3, UI.INK)
		area.draw_circle((Vector2(food) + Vector2(0.5, 0.5)) * C, C * 0.34, UI.AMBER)
