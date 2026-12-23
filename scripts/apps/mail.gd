class_name AppMail extends App
var list: VBoxContainer
var body: VBoxContainer
var current := ""

func setup() -> void:
	var h := UI.row(10)
	h.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(h)
	list = UI.col(4)
	var lp := UI.panel(UI.bevel(UI.FACE.darkened(0.12), false, 6))
	lp.custom_minimum_size.x = 330
	lp.add_child(UI.scroll(list))
	h.add_child(lp)
	var bp := UI.panel(UI.bevel(UI.PAPER, false, 18))
	bp.size_flags_horizontal = SIZE_EXPAND_FILL
	body = UI.col(10)
	bp.add_child(UI.scroll(body))
	h.add_child(bp)
	body.add_child(UI.wrap("Выбери письмо слева."))
	refresh()

func shown() -> void:
	refresh()

func open(arg: Variant) -> void:
	if arg is String and arg in Game.mails:
		show_mail(arg)

func refresh() -> void:
	UI.clear(list)
	if Game.mails.is_empty():
		list.add_child(UI.wrap("Писем пока нет."))
	for i in range(Game.mails.size() - 1, -1, -1):
		var id: String = Game.mails[i]
		var m: Dictionary = DMail.M[id]
		var b := UI.button(m.subj + "\n" + m.from, show_mail.bind(id), "mail")
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.custom_minimum_size.y = 52
		b.add_theme_font_size_override("font_size", 14)
		if not Game.read.has(id):
			b.add_theme_font_override("font", UI.weight(UI.sans, 700))
			b.add_theme_stylebox_override("normal", UI.bevel(UI.AMBER.lightened(0.15), true, 8))
		elif id == current:
			b.add_theme_stylebox_override("normal", UI.bevel(UI.PAPER, false, 8))
		list.add_child(b)

func show_mail(id: String) -> void:
	current = id
	if not Game.read.has(id):
		Game.read[id] = true
		Game.save_game()
	refresh()
	os.refresh_badges()
	UI.clear(body)
	var m: Dictionary = DMail.M[id]
	body.add_child(UI.wrap(m.subj, 23, UI.INK, UI.weight(UI.sans, 700)))
	var h := UI.row(8)
	h.add_child(UI.wrap("%s <%s>\n%s" % [m.from, m.addr, m.date], 14, UI.DARK.darkened(0.2)))
	var hd := UI.wrap("", 14, UI.INK, UI.mono)
	h.add_child(UI.button("Заголовки", func():
		hd.visible = not hd.visible
		if m.has("headers"):
			Game.set_flag("headers")))
	body.add_child(h)
	hd.text = m.get("headers", "Received: from localhost\nX-Mailer: NightOwl Mail 4.1\nПисьмо отправлено планировщиком." if "Нора" in m.from else "Received: from %s\nX-Originating-IP: [10.2.%d.%d]" % [m.addr.get_slice("@", 1), m.subj.length() % 9, m.body.length() % 250])
	hd.hide()
	body.add_child(hd)
	body.add_child(HSeparator.new())
	var t := UI.wrap(m.body, 17)
	t.add_theme_constant_override("line_spacing", 5)
	body.add_child(t)
	for a in m.get("att", []):
		var kind: String = a.get_slice(":", 0)
		var ref: String = a.substr(kind.length() + 1)
		var r := UI.row(10)
		if kind == "photo":
			var tb := TextureButton.new()
			tb.texture_normal = load("res://img/%s.jpg" % ref)
			tb.ignore_texture_size = true
			tb.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_COVERED
			tb.custom_minimum_size = Vector2(150, 105)
			tb.mouse_default_cursor_shape = CURSOR_POINTING_HAND
			tb.pressed.connect(os.launch.bind("photo", ref))
			r.add_child(tb)
			r.add_child(UI.button("Открыть " + DFiles.PHOTO[ref].title, os.launch.bind("photo", ref), "photo"))
		elif kind == "audio":
			r.add_child(UI.button("Послушать: " + DFiles.TAPES[ref].title, os.launch.bind("audio", ref), "audio"))
		else:
			r.add_child(UI.button("Открыть " + ref.get_file(), os.open_file.bind(ref), "enc" if ref.ends_with("enc") else "txt"))
		for c in r.get_children():
			c.size_flags_vertical = SIZE_SHRINK_CENTER
		body.add_child(r)
	if m.has("choice"):
		body.add_child(HSeparator.new())
		body.add_child(UI.button("Пустить всё в эфир", os.ending.bind("air"), "radio"))
		body.add_child(UI.button("Заглушить тихо и отдать прокурору", os.ending.bind("law"), "mail"))
		body.add_child(UI.button("Принять предложение Толливера", os.ending.bind("deal"), "phone"))
		if Game.lanterns() >= 7:
			var b := UI.button("Включить мелодию Грейс", os.ending.bind("owl"), "lantern_on")
			b.add_theme_stylebox_override("normal", UI.bevel(UI.AMBER, true, 8))
			body.add_child(b)
		else:
			body.add_child(UI.wrap("Горит фонарей: %d из 7. Когда горят все, есть ещё один путь." % Game.lanterns(), 14, UI.DARK))
	(body.get_parent() as ScrollContainer).scroll_vertical = 0
