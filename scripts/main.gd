extends Control
# Экран загрузки, вход, рабочий стол, окна и финал.
var desktop: Control
var layer: Control
var wins := {}
var term: Terminal
var route: RouteGame
var lock: LockGame
var mail_list: VBoxContainer
var mail_body: VBoxContainer
var mail_btn: Button
var hint_box: VBoxContainer
var hint_shown := {}
var cipher_text := ""
var cipher_out: Label
var cipher_state: Label
var slider: HSlider
var overlay: ColorRect
var login_edit: LineEdit
var login_msg: Label
var toast: PanelContainer
var tries := 0
var city: City

func _ready() -> void:
	theme = UI.make_theme()
	city = City.new()
	add_child(city)
	var cl := CanvasLayer.new()
	cl.layer = 10
	add_child(cl)
	overlay = ColorRect.new()
	overlay.set_anchors_preset(PRESET_FULL_RECT)
	overlay.mouse_filter = MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
void fragment(){
	float l = step(0.5, fract(UV.y * 240.0)) * 0.07;
	vec2 d = UV - 0.5;
	float v = smoothstep(0.35, 0.85, length(d)) * 0.55;
	COLOR = vec4(0.0, 0.03, 0.04, clamp(l + v, 0.0, 1.0));
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	overlay.material = m
	overlay.visible = Game.scanlines
	cl.add_child(overlay)
	Game.mail_arrived.connect(_on_mail)
	Game.flag_set.connect(func(_f): _fill_hints())
	if Game.has("login"):
		show_desktop()
	else:
		show_login()

func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_pressed() and e.keycode == KEY_F11:
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)

func _clear_screen() -> void:
	if desktop:
		desktop.queue_free()
	desktop = Control.new()
	desktop.set_anchors_preset(PRESET_FULL_RECT)
	add_child(desktop)
	wins.clear()

# ---------- вход ----------
func show_login() -> void:
	_clear_screen()
	tries = 0
	var clock := StoppedClock.new()
	clock.position = Vector2(270, 215)
	clock.size = Vector2(230, 230)
	desktop.add_child(clock)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.box(UI.PUTTY, UI.INK, 2, 24))
	p.position = Vector2(570, 205)
	p.custom_minimum_size = Vector2(420, 0)
	desktop.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	v.add_child(UI.label("СОВА", 40, UI.INK, UI.bold))
	v.add_child(UI.label("Пользователь: vera", 16))
	login_edit = LineEdit.new()
	login_edit.placeholder_text = "Пароль"
	login_edit.keep_editing_on_text_submit = true
	login_edit.text_changed.connect(func(_t): Sfx.play("key"))
	login_edit.text_submitted.connect(try_login)
	v.add_child(login_edit)
	v.add_child(UI.button("Войти", func(): try_login(login_edit.text)))
	login_msg = UI.wrap(" ", 15)
	login_msg.custom_minimum_size = Vector2(360, 44)
	v.add_child(login_msg)
	var note := PanelContainer.new()
	var ns := UI.box(Color("f0d264"), Color.TRANSPARENT, 0, 16)
	ns.shadow_color = Color(0, 0, 0, 0.3)
	ns.shadow_size = 2
	ns.shadow_offset = Vector2(3, 5)
	note.add_theme_stylebox_override("panel", ns)
	note.position = Vector2(1000, 300)
	note.rotation_degrees = -4
	note.add_child(UI.label("Пароль: время,\nкогда всё остановилось.\nЧетыре цифры.  В.", 28, Color("2b2a55"), UI.hand))
	desktop.add_child(note)
	login_edit.grab_focus()

func try_login(s: String) -> void:
	if Story.fix_layout(s).strip_edges() in Story.LOGIN_OK:
		Sfx.play("ok")
		Game.set_flag("login")
		show_desktop()
		return
	tries += 1
	Sfx.play("err")
	login_edit.clear()
	login_msg.text = "Пароль не подошёл." if tries < 3 else "Не подошёл. Посмотри на часы: сначала час, потом минуты, вместе четыре цифры."

# ---------- рабочий стол ----------
func show_desktop() -> void:
	_clear_screen()
	city.beam = true
	var icons := VBoxContainer.new()
	icons.position = Vector2(24, 24)
	icons.add_theme_constant_override("separation", 10)
	desktop.add_child(icons)
	for a in [["mail", "Почта"], ["term", "Терминал"], ["cipher", "Дешифратор"], ["notes", "Блокнот"], ["hints", "Подсказки"], ["system", "Система"]]:
		var b := UI.button(a[1], open_window.bind(a[0]))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(160, 44)
		b.focus_mode = Control.FOCUS_NONE
		icons.add_child(b)
		if a[0] == "mail":
			mail_btn = b
	layer = Control.new()
	layer.set_anchors_preset(PRESET_FULL_RECT)
	layer.mouse_filter = MOUSE_FILTER_IGNORE
	desktop.add_child(layer)
	_build_mail()
	_build_term()
	_build_cipher()
	_build_notes()
	_build_hints()
	_build_system()
	_build_route()
	_build_lock()
	for w in wins.values():
		w.hide()
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", UI.box(UI.PUTTY, UI.INK, 1, 5))
	bar.position = Vector2(0, 686)
	bar.custom_minimum_size = Vector2(1280, 34)
	desktop.add_child(bar)
	var h := HBoxContainer.new()
	bar.add_child(h)
	var l := UI.label("  СОВА 2.1", 15, UI.INK, UI.bold)
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(l)
	h.add_child(UI.label("F11: во весь экран     03:47  ", 15))
	_refresh_mail()
	if Game.mails.size() > 0:
		open_window("mail")

func _window(id: String, title: String, pos: Vector2, sz: Vector2, content: Control) -> OSWindow:
	var w := OSWindow.new().setup(title, pos, sz)
	layer.add_child(w)
	w.body.add_child(content)
	wins[id] = w
	return w

func open_window(id: String) -> void:
	var w: OSWindow = wins[id]
	w.show()
	_raise(w)
	match id:
		"term": term.line.grab_focus.call_deferred()
		"mail": _refresh_mail()
		"hints": _fill_hints()

func _raise(w: OSWindow) -> void:
	w.move_to_front()
	for o in wins.values():
		o.set_active(o == w)

func _input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and layer and is_instance_valid(layer):
		var kids := layer.get_children()
		kids.reverse()
		for w in kids:
			if w.visible and w.get_global_rect().has_point(e.position):
				_raise(w)
				return

func _build_term() -> void:
	term = Terminal.new()
	var w := _window("term", "Терминал", Vector2(210, 40), Vector2(760, 520), term)
	for m in ["left", "right", "top", "bottom"]:
		w.body.add_theme_constant_override("margin_" + m, 0)
	term.open_cipher.connect(func(t):
		cipher_text = t
		slider.value = 0
		_update_cipher()
		open_window("cipher"))
	term.gate_requested.connect(func(kind):
		open_window(kind)
		if kind == "route":
			route.start()
		else:
			lock.start())

# ---------- почта ----------
func _build_mail() -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	mail_list = VBoxContainer.new()
	mail_list.custom_minimum_size.x = 270
	h.add_child(mail_list)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.box(UI.PUTTY_LIGHT, UI.INK, 1, 16))
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(p)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(sc)
	mail_body = VBoxContainer.new()
	mail_body.size_flags_horizontal = SIZE_EXPAND_FILL
	mail_body.add_theme_constant_override("separation", 10)
	mail_body.add_child(UI.wrap("Выбери письмо слева."))
	sc.add_child(mail_body)
	_window("mail", "Почта", Vector2(230, 60), Vector2(880, 560), h)

func _refresh_mail() -> void:
	for c in mail_list.get_children():
		c.queue_free()
	if Game.mails.is_empty():
		mail_list.add_child(UI.wrap("Писем нет."))
	for i in range(Game.mails.size() - 1, -1, -1):
		var id: String = Game.mails[i]
		var b := UI.button(Story.MAILS[id].subj, show_mail.bind(id))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if not Game.read.has(id):
			b.add_theme_font_override("font", UI.bold)
			b.add_theme_stylebox_override("normal", UI.box(UI.AMBER, UI.INK, 1, 10))
		mail_list.add_child(b)
	var n := Game.unread()
	mail_btn.text = "Почта" if n == 0 else "Почта (%d)" % n

func show_mail(id: String) -> void:
	Game.mark_read(id)
	if is_instance_valid(toast):
		toast.queue_free()
	_refresh_mail()
	for c in mail_body.get_children():
		c.queue_free()
	var m: Dictionary = Story.MAILS[id]
	var s := UI.wrap(m.subj, 20)
	s.add_theme_font_override("font", UI.bold)
	mail_body.add_child(s)
	mail_body.add_child(UI.wrap("От: " + m.from, 15))
	mail_body.add_child(HSeparator.new())
	mail_body.add_child(UI.wrap(m.body))
	if m.has("choice"):
		mail_body.add_child(UI.button("Отправить архив в газету", ending.bind("send")))
		mail_body.add_child(UI.button("Стереть архив", ending.bind("wipe")))

func _on_mail(id: String) -> void:
	if not is_instance_valid(mail_list) or not layer:
		return
	_refresh_mail()
	if is_instance_valid(toast):
		toast.queue_free()
	toast = PanelContainer.new()
	toast.add_theme_stylebox_override("panel", UI.box(UI.PUTTY, UI.INK, 2, 12))
	toast.position = Vector2(930, 580)
	toast.custom_minimum_size = Vector2(326, 0)
	var v := VBoxContainer.new()
	toast.add_child(v)
	v.add_child(UI.wrap("Новое письмо: " + Story.MAILS[id].from, 15))
	v.add_child(UI.button("Прочитать", func():
		open_window("mail")
		show_mail(id)))
	desktop.add_child(toast)
	var tm := Timer.new()
	tm.wait_time = 9.0
	tm.autostart = true
	tm.timeout.connect(toast.queue_free)
	toast.add_child(tm)

# ---------- дешифратор ----------
func _build_cipher() -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	cipher_state = UI.wrap("Файл не выбран. Открой в терминале файл .enc", 15)
	v.add_child(cipher_state)
	slider = HSlider.new()
	slider.max_value = 32
	slider.custom_minimum_size.y = 28
	slider.value_changed.connect(func(_v):
		Sfx.play("tick")
		_update_cipher())
	v.add_child(slider)
	var p := PanelContainer.new()
	p.size_flags_vertical = SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", UI.box(UI.NIGHT, UI.INK, 1, 14))
	v.add_child(p)
	cipher_out = UI.wrap("")
	cipher_out.add_theme_color_override("font_color", UI.PAPER)
	cipher_out.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	cipher_out.size_flags_vertical = SIZE_FILL
	p.add_child(cipher_out)
	_window("cipher", "Дешифратор", Vector2(560, 150), Vector2(600, 460), v)

func _update_cipher() -> void:
	if cipher_text == "":
		return
	var k := int(slider.value)
	cipher_out.text = Story.shift_text(cipher_text, -k)
	var ok := k == Story.CIPHER_KEY
	cipher_state.text = "Сдвиг: %d. %s" % [k, "Текст читается." if ok else "Двигай ползунок, пока текст не станет понятным."]
	cipher_out.add_theme_color_override("font_color", UI.GREEN if ok else UI.PAPER)
	if ok:
		if not Game.has("decoded"):
			Sfx.play("ok")
		Game.set_flag("decoded")

# ---------- блокнот, подсказки, система ----------
func _build_notes() -> void:
	var t := TextEdit.new()
	t.text = Game.notes
	t.placeholder_text = "Записывай сюда адреса и числа. Всё сохраняется."
	t.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	t.text_changed.connect(func():
		Game.notes = t.text
		Game.save_game())
	_window("notes", "Блокнот", Vector2(850, 60), Vector2(380, 360), t)

func _build_hints() -> void:
	hint_box = VBoxContainer.new()
	hint_box.add_theme_constant_override("separation", 12)
	_window("hints", "Подсказки", Vector2(760, 330), Vector2(460, 300), hint_box)
	_fill_hints()

func _fill_hints() -> void:
	if not is_instance_valid(hint_box):
		return
	for c in hint_box.get_children():
		c.queue_free()
	var st := Game.stage()
	var shown: int = hint_shown.get(st, 0)
	var list: Array = Story.HINTS[st]
	if shown == 0:
		hint_box.add_child(UI.wrap("Три подсказки к текущей загадке. Последняя почти всегда готовый ответ."))
	for i in shown:
		hint_box.add_child(UI.wrap("%d. %s" % [i + 1, list[i]]))
	if shown < list.size():
		hint_box.add_child(UI.button("Показать подсказку %d из %d" % [shown + 1, list.size()], func():
			hint_shown[st] = shown + 1
			_fill_hints()))

func _build_system() -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.add_child(UI.label("Громкость"))
	var s := HSlider.new()
	s.max_value = 1.0
	s.step = 0.05
	s.value = Game.volume
	s.custom_minimum_size.y = 28
	s.value_changed.connect(func(x):
		Game.volume = x
		Game.apply_volume()
		Game.save_game())
	v.add_child(s)
	v.add_child(UI.button("Полосы на экране: вкл/выкл", func():
		Game.scanlines = not Game.scanlines
		overlay.visible = Game.scanlines
		Game.save_game()))
	var r := Button.new()
	r.text = "Начать игру заново"
	r.pressed.connect(func():
		if r.text.begins_with("Начать"):
			Sfx.play("err")
			r.text = "Стереть весь прогресс? Нажми ещё раз"
		else:
			restart())
	v.add_child(r)
	v.add_child(UI.button("Выйти из игры", func(): get_tree().quit()))
	_window("system", "Система", Vector2(420, 180), Vector2(420, 300), v)

func restart() -> void:
	Game.reset()
	hint_shown.clear()
	cipher_text = ""
	layer = null
	show_login()

# ---------- мини-игры ----------
func _build_route() -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	var info := UI.wrap("Проведи сигнал к шлюзу. Клик поворачивает плитку.")
	v.add_child(info)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 14
	bar.add_theme_stylebox_override("background", UI.box(UI.PUTTY_LIGHT, UI.INK, 1))
	bar.add_theme_stylebox_override("fill", UI.box(UI.RED))
	v.add_child(bar)
	route = RouteGame.new()
	v.add_child(route)
	var again := UI.button("Подключиться ещё раз", func(): pass)
	again.pressed.connect(func():
		again.hide()
		route.start())
	again.hide()
	v.add_child(again)
	var w := _window("route", "Маршрут", Vector2(260, 90), Vector2(720, 460), v)
	var tm := Timer.new()
	tm.wait_time = 0.1
	tm.autostart = true
	v.add_child(tm)
	tm.timeout.connect(func():
		if route.running:
			bar.value = 100.0 * (1.0 - route.time_left / route.limit)
			info.text = "Клик поворачивает плитку. Тебя найдут через %d с" % ceili(route.time_left))
	route.failed.connect(func():
		info.text = "Тебя заметили и отключили. Пароль всё ещё подходит, маршрут будет новый."
		again.show())
	route.solved.connect(func():
		info.text = "Сигнал прошёл."
		_pass_gate("optika", w))
	w.closed.connect(func(): route.running = false)
	w.visibility_changed.connect(func(): again.hide())

func _build_lock() -> void:
	lock = LockGame.new()
	var w := _window("lock", "Замок", Vector2(330, 80), Vector2(620, 480), lock)
	lock.solved.connect(func(): _pass_gate("arhiv", w))

func _pass_gate(h: String, w: OSWindow) -> void:
	await get_tree().create_timer(1.0).timeout
	if not is_instance_valid(w) or not is_instance_valid(term):
		return
	w.hide()
	term.pending = h
	term.enter()
	open_window("term")

# ---------- финал ----------
func ending(id: String) -> void:
	_clear_screen()
	layer = null
	city.beam = id == "send"
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.07, 0.08, 0.72)
	dim.set_anchors_preset(PRESET_FULL_RECT)
	desktop.add_child(dim)
	var v := VBoxContainer.new()
	v.position = Vector2(260, 130)
	v.custom_minimum_size = Vector2(760, 0)
	v.add_theme_constant_override("separation", 26)
	desktop.add_child(v)
	v.add_child(UI.label(Story.ENDINGS[id][0], 52, UI.AMBER, UI.bold))
	var body := UI.wrap(Story.ENDINGS[id][1], 20)
	body.add_theme_color_override("font_color", UI.PAPER)
	v.add_child(body)
	var tw := create_tween()
	body.visible_ratio = 0
	tw.tween_property(body, "visible_ratio", 1.0, 9.0)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	v.add_child(h)
	h.add_child(UI.button("Вернуться к выбору", show_desktop))
	h.add_child(UI.button("Начать заново", restart))
	h.add_child(UI.button("Выйти", func(): get_tree().quit()))
