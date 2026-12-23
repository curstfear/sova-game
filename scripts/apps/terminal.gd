class_name AppTerminal extends App
const COMMANDS := ["help", "scan", "connect", "disconnect", "ls", "cat", "whois", "mount", "broadcast", "clear", "date", "whoami"]
var out: RichTextLabel
var line: LineEdit
var prompt: Label
var host := "nightowl"
var pending := ""
var asking := ""
var history: Array[String] = []
var hist_i := 0

func setup() -> void:
	add_theme_constant_override("separation", 0)
	win.set_margin(2)
	out = RichTextLabel.new()
	out.bbcode_enabled = true
	out.scroll_following = true
	out.selection_enabled = true
	out.focus_mode = Control.FOCUS_NONE
	out.size_flags_vertical = SIZE_EXPAND_FILL
	out.add_theme_stylebox_override("normal", UI.box(UI.NIGHT, Color.TRANSPARENT, 0, 14))
	out.add_theme_font_override("normal_font", UI.mono)
	out.add_theme_font_override("bold_font", UI.bold)
	out.add_theme_font_size_override("normal_font_size", 17)
	out.add_theme_font_size_override("bold_font_size", 17)
	out.add_theme_color_override("default_color", UI.TEXT)
	out.meta_clicked.connect(func(m):
		submit(str(m))
		line.grab_focus())
	add_child(out)
	var p := UI.panel(UI.box(Color("142226"), Color.TRANSPARENT, 0, 8))
	add_child(p)
	var h := UI.row(8)
	p.add_child(h)
	prompt = UI.label("", 17, UI.AMBER, UI.bold)
	h.add_child(prompt)
	line = LineEdit.new()
	line.size_flags_horizontal = SIZE_EXPAND_FILL
	line.keep_editing_on_text_submit = true
	for s in ["normal", "focus"]:
		line.add_theme_stylebox_override(s, UI.box(Color.TRANSPARENT))
	line.add_theme_font_override("font", UI.mono)
	line.add_theme_font_size_override("font_size", 17)
	line.add_theme_color_override("font_color", UI.TEXT)
	line.add_theme_color_override("caret_color", UI.AMBER)
	line.caret_blink = true
	line.text_submitted.connect(submit)
	line.gui_input.connect(_keys)
	h.add_child(line)
	_prompt()
	say("NIGHTOWL 4.1. Набери %s, чтобы увидеть команды." % _link("help", "help"))
	say("Подчёркнутое можно нажимать мышью.\n", "8fa3a1")

func shown() -> void:
	line.grab_focus.call_deferred()

func say(bb: String, color := "") -> void:
	out.append_text(("[color=#%s]%s[/color]" % [color, bb] if color != "" else bb) + "\n")

func err(t: String) -> void:
	Sfx.play("err")
	say(t.replace("[", "[lb]"), "e2654b")

func _link(cmd: String, text: String) -> String:
	return "[url=%s][color=#e8ad2d]%s[/color][/url]" % [cmd, text]

func _prompt() -> void:
	prompt.text = "пароль:" if asking != "" else host + " >"

func _keys(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed):
		return
	if e.keycode == KEY_UP or e.keycode == KEY_DOWN:
		if not history.is_empty():
			hist_i = clampi(hist_i + (-1 if e.keycode == KEY_UP else 1), 0, history.size())
			line.text = history[hist_i] if hist_i < history.size() else ""
			line.caret_column = line.text.length()
		line.accept_event()
	elif e.keycode == KEY_TAB:
		complete()
		line.accept_event()

func complete() -> void:
	if asking != "":
		return
	var parts := Game.fix_layout(line.text).split(" ")
	var pool: Array = COMMANDS
	if parts.size() > 1:
		pool = known().map(func(h): return DMisc.HOSTS[h].ip) + known() if parts[0] in ["connect", "whois"] else DMisc.HOSTS[host].files.keys()
	var last := parts[parts.size() - 1]
	for c in pool:
		if c.begins_with(last):
			parts[parts.size() - 1] = c
			line.text = " ".join(parts)
			line.caret_column = line.text.length()
			return

func known() -> Array:
	return DMisc.DISCOVER.keys().filter(func(h): return Game.has(DMisc.DISCOVER[h]))

func submit(raw: String) -> void:
	line.clear()
	var s := Game.fix_layout(raw).strip_edges()
	if asking != "":
		_password(s)
		return
	if s == "":
		return
	say("[b]%s >[/b] %s" % [host, s.replace("[", "[lb]")], "8fa3a1")
	history.append(s)
	hist_i = history.size()
	var a := s.split(" ", false)
	var arg := a[1] if a.size() > 1 else ""
	match a[0]:
		"help": _help()
		"scan": _scan()
		"connect": _connect_to(arg)
		"disconnect", "exit":
			host = "nightowl"
			say("Ты на своём компьютере.")
			_prompt()
		"ls", "dir":
			for f in DMisc.HOSTS[host].files:
				say("  " + _link("cat " + f, f))
		"cat", "open": _cat(arg)
		"whois": _whois(arg)
		"mount": _mount(arg)
		"broadcast": _broadcast()
		"clear": out.clear()
		"date": say(DMisc.NIGHTS[clampi(Game.night, 1, 7)][2] + ", далеко за полночь")
		"whoami": say("nora\n(но мы оба знаем, что это не так)")
		"admiral": say("Черепаха не найдена. Поиск продолжается с 1983 года.")
		_: err("Нет такой команды: %s. Список: help" % a[0])

func _help() -> void:
	say("""  scan               найти узлы, которые уже известны
  connect <адрес>    подключиться, например connect 10.4.0.50
  disconnect         вернуться на свой компьютер
  ls                 список файлов
  cat <файл>         прочитать файл
  whois <адрес>      узнать, кому принадлежит адрес
  mount <диск>       подключить скрытый диск
  clear              очистить экран

  Tab дополняет имя, стрелка вверх повторяет команду.
  Раскладку переключать не нужно.""")

func _scan() -> void:
	Sfx.hdd()
	for h in known():
		var d: Dictionary = DMisc.HOSTS[h]
		var locked: bool = d.has("flag") and not Game.has(d.flag)
		say("  %s  %s%s" % [_link("connect " + d.ip, d.ip) + " ".repeat(maxi(1, 11 - d.ip.length())), d.title, "  [color=#e2654b]закрыт[/color]" if locked else ""])

func _connect_to(arg: String) -> void:
	if arg == "":
		err("Куда подключаться? Например: connect 10.4.0.50")
		return
	var h := ""
	for k in DMisc.HOSTS:
		if (k == arg or DMisc.HOSTS[k].ip == arg) and k in known():
			h = k
	if h == "":
		err("Узел %s не отвечает." % arg)
		return
	if h == "nightowl":
		host = h
		_prompt()
		return
	var d: Dictionary = DMisc.HOSTS[h]
	Sfx.hdd()
	pending = h
	if Game.has(d.flag):
		enter()
	elif d.has("pass") and not Game.has(d.pass_flag):
		say("%s просит пароль. Пустая строка отменит вход." % d.title)
		asking = "host"
		_prompt()
	else:
		_gate(d)

func _password(s: String) -> void:
	var kind := asking
	asking = ""
	if s == "":
		say("Отменено.")
	elif kind == "mount":
		if s == "0619":
			say("Диск OWL подключён. Он появился в «Файлах».", "8cc295")
			Sfx.play("ok")
			os.glitch(0.6)
			Game.set_flag("owl")
		else:
			err("Пароль не подошёл.")
	elif s.replace(":", "") == DMisc.HOSTS[pending].pass:
		say("Пароль принят.", "8cc295")
		Game.set_flag(DMisc.HOSTS[pending].pass_flag)
		_gate(DMisc.HOSTS[pending])
	else:
		err("Пароль не подошёл. Повтори connect, чтобы попробовать ещё раз.")
	_prompt()

func _gate(d: Dictionary) -> void:
	say({"route": "За паролем стоит фильтр. Открываю «Маршрут».", "route2": "Три фильтра подряд. Открываю «Маршрут».", "lock": "На двери кодовый замок. Открываю «Замок»."}[d.gate])
	os.launch(d.gate.trim_suffix("2"), pending)

func enter() -> void:
	host = pending
	var d: Dictionary = DMisc.HOSTS[host]
	Sfx.play("ok")
	say("\n[b]%s[/b]  %s" % [d.title, d.ip], "8cc295")
	say(d.get("banner", "") + " Набери " + _link("ls", "ls") + ".")
	_prompt()
	Game.set_flag(d.flag)

func _cat(f: String) -> void:
	if f == "":
		err("Какой файл? Список покажет ls")
		return
	if not DMisc.HOSTS[host].files.has(f):
		err("Здесь нет файла %s. Список покажет ls" % f)
		return
	var t: String = DMisc.HOSTS[host].files[f]
	var r := ""
	if "{report}" in t:
		if Game.has("told_drawer"): r += "Про папку «Ящик» уже рассказано, она открыта.\n"
		if Game.has("told_june"): r += "Общается с Кастеллано. Колёс у неё больше нет.\n"
		if Game.has("told_heron"): r += "ВАЖНО: на связь вышел кто-то под ником heron. Проверяю старика на маяке.\n"
		if r == "": r = "Лишнего не говорит. Осторожнее, чем сестра.\n"
	say("\n" + t.replace("{report}", r).replace("[", "[lb]") + "\n")
	match host + "/" + f:
		"halcyon/ben.txt": Game.set_flag("l_ben")
		"halcyon/otchet.txt":
			Game.set_flag("report")
			os.glitch(0.4)
		"archive/tone.wav": os.launch("audio", "tone")
		"archive/last_show.wav": os.launch("audio", "last_show")
		"archive/kamery.lst": os.launch("cams", null)

func _whois(a: String) -> void:
	if not DMisc.WHOIS.has(a):
		err("Об адресе %s ничего не известно." % (a if a != "" else "без адреса"))
		return
	say(DMisc.WHOIS[a])
	if a == "10.4.0.50":
		if Game.night >= 4:
			Game.set_flag("whois")

func _mount(a: String) -> void:
	if a != "owl":
		err("Диск не найден. Подсказка: имя простое. Птица, которая не спит.")
	elif Game.has("owl"):
		say("Диск уже подключён.")
	elif not Game.has("weather"):
		err("Диск owl есть, но пока не отвечает.")
	else:
		say("Диск owl защищён паролем, четыре цифры.")
		asking = "mount"
		_prompt()

func _broadcast() -> void:
	if host != "cannery":
		err("Здесь нечего пускать в эфир.")
	elif Game.has("onair"):
		say("Эфир уже наш.")
	else:
		say("Перехват эфира. Подстройся под три волны подряд.", "e8ad2d")
		os.launch("signal", "air")
