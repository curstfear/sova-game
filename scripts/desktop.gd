class_name Desktop extends Control
# Рабочий стол: обои, значки, окна, панель задач, уведомления
const SIZE := Vector2(1488, 814)
const BAR := 42.0
var root: Node # main.gd
var layer: Control
var toasts: VBoxContainer
var tasks: HBoxContainer
var wins := {}
var apps := {}
var badges := {}
var lamp_row: HBoxContainer
var menu: PanelContainer
var beam: Control
var t := 0.0
var quiet_n := false
# id: [название, значок, скрипт, размер, нужный флаг (или "-" если нет значка)]
var DEF := {
	"mail": ["Почта", "mail", AppMail, Vector2(1040, 640), ""], "chat": ["Чат", "chat", AppChat, Vector2(760, 600), ""],
	"web": ["Браузер", "web", AppBrowser, Vector2(1080, 700), ""], "files": ["Файлы", "files", AppFiles, Vector2(760, 520), ""],
	"case": ["Дело", "case", AppCase, Vector2(1060, 660), ""], "notes": ["Блокнот", "notes", AppMisc.Notes, Vector2(420, 460), ""],
	"audio": ["Плёнка", "audio", AppAudio, Vector2(900, 540), ""], "cipher": ["Дешифратор", "cipher", AppCipher, Vector2(780, 560), ""],
	"term": ["Терминал", "term", AppTerminal, Vector2(860, 560), ""], "phone": ["Телефон", "phone", AppPhone, Vector2(820, 500), ""],
	"radio": ["Радио", "radio", AppRadio, Vector2(700, 430), "night3"], "map": ["Карта", "map", AppMap, Vector2(1160, 690), "night5"],
	"hints": ["Подсказки", "hint", AppMisc.Hints, Vector2(520, 560), ""], "music": ["Музыка", "music", AppMisc.Music, Vector2(320, 340), ""],
	"mines": ["Мины", "mines", AppMisc.Mines, Vector2(490, 440), ""], "eel": ["Угорь", "snake", AppMisc.Eel, Vector2(600, 460), ""],
	"system": ["Система", "system", AppMisc.System, Vector2(440, 480), ""],
	"photo": ["Фото", "photo", AppPhoto, Vector2(1080, 680), "-"], "viewer": ["Текст", "txt", AppMisc.Viewer, Vector2(740, 560), "-"],
	"cams": ["Камеры", "cams", AppCams, Vector2(1290, 440), "arhiv"], "route": ["Маршрут", "route", AppGames.Route, Vector2(840, 500), "-"],
	"lock": ["Замок", "lock", AppGames.Lock, Vector2(620, 520), "-"], "restore": ["Реставратор", "restore", AppGames.Restore, Vector2(790, 660), "-"],
	"signal": ["Настройка сигнала", "signal", AppGames.Tuner, Vector2(760, 460), "-"], "defense": ["Защита системы", "shield", AppGames.Defense, Vector2(780, 520), "-"]}
var icons: VFlowContainer

func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	theme = UI.make_theme()
	var wall := TextureRect.new()
	wall.texture = load("res://img/wallpaper.jpg")
	wall.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wall.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	wall.set_anchors_preset(PRESET_FULL_RECT)
	add_child(wall)
	beam = Control.new()
	beam.set_anchors_preset(PRESET_FULL_RECT)
	beam.mouse_filter = MOUSE_FILTER_IGNORE
	beam.draw.connect(_draw_beam)
	add_child(beam)
	icons = VFlowContainer.new()

	icons.position = Vector2(14, 14)
	icons.size = Vector2(320, SIZE.y - BAR - 24)
	icons.custom_minimum_size = icons.size
	icons.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(icons)
	var lp := UI.panel(UI.box(Color(0, 0, 0, 0.35), Color.TRANSPARENT, 0, 8))
	lp.position = Vector2(SIZE.x - 330, 14)
	lamp_row = UI.row(4)
	lp.add_child(lamp_row)
	add_child(lp)
	layer = Control.new()
	layer.set_anchors_preset(PRESET_FULL_RECT)
	layer.offset_bottom = -BAR
	layer.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(layer)
	toasts = UI.col(8)
	toasts.position = Vector2(SIZE.x - 366, 80)
	toasts.custom_minimum_size = Vector2(340, SIZE.y - BAR - 94)
	toasts.alignment = BoxContainer.ALIGNMENT_END
	toasts.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(toasts)
	_taskbar()
	Game.mail_arrived.connect(_on_mail)
	Game.chat_changed.connect(_on_chat)
	Game.flag_set.connect(_on_flag)
	Game.special.connect(_on_special)
	refresh_icons()

func _exit_tree() -> void:
	for k in apps:
		apps[k].hidden()

func icon_button(text: String, ic: String, cb: Callable, col: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.icon = UI.icon(ic)
	b.add_theme_constant_override("icon_max_width", 48)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.custom_minimum_size = Vector2(98, 84)
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.add_theme_font_size_override("font_size", 14)
	b.focus_mode = FOCUS_NONE
	b.tooltip_text = text if text.length() > 12 else ""
	for s in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(s, UI.box(Color(UI.AMBER, {"normal": 0.0, "hover": 0.25, "pressed": 0.5}[s]), Color(UI.AMBER, 0.0 if s == "normal" else 0.8), 1, 4))
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(c, col)
	if col != UI.INK:
		b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		b.add_theme_constant_override("outline_size", 5)
	b.pressed.connect(cb)
	return b

func refresh_icons() -> void:
	UI.clear(icons)
	badges.clear()
	for id in DEF:
		var need: String = DEF[id][4]
		if need == "-" or not Game.has(need):
			continue
		var b := icon_button(DEF[id][0], DEF[id][1], launch.bind(id), Color.WHITE)
		icons.add_child(b)
		badges[id] = b
	UI.clear(lamp_row)
	for l in DMisc.LANTERNS:
		var p := UI.pic(UI.icon("lantern_on" if Game.has(l[0]) else "lantern_off"), Vector2(36, 36))
		p.tooltip_text = l[1] if Game.has(l[0]) else "Ещё не горит"
		p.mouse_filter = MOUSE_FILTER_STOP
		lamp_row.add_child(p)
	refresh_badges()

func refresh_badges() -> void:
	for x in [["mail", Game.unread_mail()], ["chat", Game.unread_chat()]]:
		if badges.has(x[0]):
			UI.clear(badges[x[0]])
			if x[1]:
				var st := UI.box(UI.RED, Color("1d0f0c"), 2, 0)
				st.set_corner_radius_all(12)
				st.content_margin_left = 6
				st.content_margin_right = 6
				var p := UI.panel(st)
				p.position = Vector2(62, 2)
				p.mouse_filter = MOUSE_FILTER_IGNORE
				var l := UI.label(str(x[1]), 15, Color.WHITE, UI.weight(UI.sans, 700))
				p.add_child(l)
				badges[x[0]].add_child(p)

# ---------- окна
func launch(id: String, arg: Variant = null) -> App:
	if id == "photo" and arg == "board" and not Game.has("board"):
		return null
	if not wins.has(id):
		var d: Array = DEF[id]
		var n := wins.size()
		var sz: Vector2 = d[3]
		var pos := Vector2(clampf(240 + (n * 46) % 260, 0, maxf(0, SIZE.x - sz.x - 12)), clampf(20 + (n * 34) % 150, 0, maxf(0, SIZE.y - BAR - sz.y - 14)))
		var w := OSWindow.new().setup(d[0], d[1], pos, sz)
		layer.add_child(w)
		var a: App = d[2].new()
		a.os = self
		a.win = w
		a.size_flags_vertical = SIZE_EXPAND_FILL
		wins[id] = w
		apps[id] = a
		w.body.add_child(a)
		a.setup()
		w.closed.connect(func():
			a.hidden()
			refresh_tasks())
		w.visibility_changed.connect(refresh_tasks)
	var w2: OSWindow = wins[id]
	if not w2.visible or arg == null:
		Sfx.play("open", -4)
	w2.show()
	raise(w2)
	apps[id].shown()
	if arg != null:
		apps[id].open(arg)
	return apps[id]

func open_file(k: String) -> void:
	var f: Dictionary = DFiles.F[k]
	match f.t:
		"txt": launch("viewer", k)
		"photo": launch("photo", f.id)
		"audio": launch("audio", f.id)
		"enc": launch("cipher", k)
		"restore":
			if Game.has(f.flag): launch("photo", f.id)
			else: launch("restore", k)

func raise(w: OSWindow) -> void:
	w.move_to_front()
	for o in wins.values():
		o.set_active(o == w)
	refresh_tasks()

func _input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if menu.visible and not menu.get_global_rect().has_point(e.position) and e.position.y < SIZE.y - BAR:
			menu.hide()
		var kids := layer.get_children()
		kids.reverse()
		for w in kids:
			if w.visible and w.get_global_rect().has_point(e.position):
				if not w.active:
					raise(w)
				return

func enter_host(h: String) -> void:
	var a: AppTerminal = launch("term")
	a.pending = h
	a.enter()

# ---------- панель задач
func _taskbar() -> void:
	var bar := UI.panel(UI.bevel(UI.FACE, true, 5))
	bar.position = Vector2(0, SIZE.y - BAR)
	bar.custom_minimum_size = Vector2(SIZE.x, BAR)
	add_child(bar)
	var h := UI.row(6)
	bar.add_child(h)
	var st := UI.button("Сова", func(): menu.visible = not menu.visible, "owl")
	st.add_theme_font_override("font", UI.pixel)
	st.add_theme_font_size_override("font_size", 14)
	st.focus_mode = FOCUS_NONE
	h.add_child(st)
	tasks = UI.row(4)
	tasks.size_flags_horizontal = SIZE_EXPAND_FILL
	tasks.clip_contents = true
	h.add_child(tasks)
	var tray := UI.panel(UI.bevel(UI.FACE, false, 4))
	var tl := UI.label("  %s, %s  " % [DMisc.NIGHTS[clampi(Game.night, 1, 7)][0], DMisc.NIGHTS[clampi(Game.night, 1, 7)][2]], 15)
	tray.add_child(tl)
	h.add_child(tray)
	menu = UI.panel(UI.bevel(UI.FACE, true, 6))
	var v := UI.col(2)
	menu.add_child(v)
	for m in [["Дело", "case", func(): launch("case")], ["Подсказки", "hint", func(): launch("hints")], ["Музыка", "music", func(): launch("music")], ["Система", "system", func(): launch("system")], ["Свернуть всё", "files", minimize_all], ["Сохранить и выйти", "owl", func(): root.to_menu()]]:
		var b := UI.button(m[0], func():
			menu.hide()
			m[2].call(), m[1])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(230, 40)
		v.add_child(b)
	add_child(menu)
	menu.position = Vector2(4, SIZE.y - BAR - 6 * 42 - 14)
	menu.hide()

func minimize_all() -> void:
	for w in wins.values():
		if w.visible:
			w.close()

func refresh_tasks() -> void:
	if not is_inside_tree():
		return
	UI.clear(tasks)
	for id in wins:
		var w: OSWindow = wins[id]
		if w.visible:
			var b := UI.button(DEF[id][0], raise.bind(w), DEF[id][1])
			b.focus_mode = FOCUS_NONE
			b.add_theme_font_size_override("font_size", 14)
			if w.active:
				b.add_theme_stylebox_override("normal", UI.bevel(UI.FACE.lightened(0.35), false, 6))
			tasks.add_child(b)

# ---------- события
func toast(title: String, text: String, ic: String, cb: Callable) -> void:
	if toasts.get_child_count() > 2:
		var o := toasts.get_child(0)
		toasts.remove_child(o)
		o.queue_free()
	var p := UI.panel(UI.bevel(Color("fff1c4"), true, 10))
	var h := UI.row(10)
	p.add_child(h)
	h.add_child(UI.pic(UI.icon(ic), Vector2(40, 40)))
	var v := UI.col(2)
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.add_child(UI.wrap(title, 15, UI.INK, UI.weight(UI.sans, 700)))
	v.add_child(UI.wrap(text, 14))
	h.add_child(v)
	p.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for c in p.find_children("*", "Control", true, false):
		c.mouse_filter = MOUSE_FILTER_IGNORE
	p.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			p.queue_free()
			cb.call())
	var tm := Timer.new()
	tm.wait_time = 8.0
	tm.autostart = true
	tm.timeout.connect(p.queue_free)
	p.add_child(tm)
	toasts.add_child(p)

func _on_mail(id: String) -> void:
	refresh_badges()
	if apps.has("mail"):
		apps.mail.refresh()
	toast("Новое письмо", DMail.M[id].from + ": " + DMail.M[id].subj, "mail", func():
		launch("mail", id))

func _on_chat(ch: String, incoming: bool) -> void:
	refresh_badges()
	if incoming and not (wins.has("chat") and wins.chat.visible) and Game.chats[ch].unread == 1:
		toast(DChat.WHO[ch][0] + " пишет", Game.chats[ch].log.back()[1], DChat.WHO[ch][1], func():
			launch("chat", ch))

func _on_flag(f: String) -> void:
	refresh_icons()
	if f.begins_with("l_"):
		for l in DMisc.LANTERNS:
			if l[0] == f:
				Sfx.play("lantern")
				toast("Зажёгся фонарь: " + l[1], "Горит %d из 7" % Game.lanterns(), "lantern_on", func(): launch("web", "sevenlanterns.org"))
		return
	for l in Game.leads():
		if l[0] == f:
			toast("Записано в «Дело»", l[1], "case", func(): launch("case"))
			if Game.leads_left().is_empty() and Game.night < 7:
				toast("Все цели ночи выполнены", "Ответь на вопросы в «Деле»", "case", func(): launch("case"))
	if f == "map":
		refresh_icons()

func _on_special(kind: String, id: String) -> void:
	match kind:
		"sfx":
			Sfx.play(id, 2)
			glitch(0.5)
		"defense":
			glitch(1.0)
			launch("defense")

func glitch(s: float) -> void:
	root.glitch(s)

# Глушим музыку и гул, когда играет запись, радио или телефон
func quiet(on: bool) -> void:
	if on == quiet_n:
		return
	quiet_n = on
	Sfx.music.stream_paused = on

func end_night() -> void:
	root.end_night()

func ending(id: String) -> void:
	Game.set_flag("ending")
	root.ending(id)

func _process(d: float) -> void:
	t += d
	beam.queue_redraw()

func _draw_beam() -> void:
	# башня на обоях: координаты фонаря подобраны под рендер
	var o := Vector2(0.692, 0.402) * SIZE
	for s in [0.0, PI]:
		var c := cos(t * 0.32 + s)
		if absf(c) > 0.05:
			var L := 1500.0 * c
			var w := 14 + 70 * absf(c)
			beam.draw_polygon(PackedVector2Array([o, o + Vector2(L, -w - 14), o + Vector2(L, w - 14)]), PackedColorArray([Color(1, 0.8, 0.45, 0.26), Color(1, 0.8, 0.45, 0.0), Color(1, 0.8, 0.45, 0.0)]))
	var fl := pow(maxf(0.0, absf(sin(t * 0.32))), 18.0)
	for i in 9: # мягкая вспышка, когда луч смотрит на нас
		beam.draw_circle(o, (6 + 60 * fl) * (1.0 - i / 9.0) + 4, Color(1, 0.86, 0.58, 0.03 + 0.05 * fl))
