class_name Terminal extends VBoxContainer
signal open_cipher(text: String)
signal gate_requested(kind: String)
var out: RichTextLabel
var line: LineEdit
var prompt: Label
var host := "sova"
var pending := "" # узел, который ждёт пароль или вскрытия
var asking := false
var history: Array[String] = []
var hist_i := 0
const COMMANDS := ["help", "scan", "connect", "disconnect", "ls", "cat", "open", "clear", "date", "whoami"]

func _init() -> void:
	add_theme_constant_override("separation", 0)
	out = RichTextLabel.new()
	out.bbcode_enabled = true
	out.scroll_following = true
	out.selection_enabled = true
	out.focus_mode = Control.FOCUS_NONE
	out.size_flags_vertical = Control.SIZE_EXPAND_FILL
	out.add_theme_stylebox_override("normal", UI.box(UI.NIGHT, Color.TRANSPARENT, 0, 12))
	out.add_theme_color_override("default_color", UI.PAPER)
	out.meta_clicked.connect(func(m): submit(str(m)))
	add_child(out)
	var p := PanelContainer.new()
	var ps := UI.box(Color("18282c"), Color.TRANSPARENT, 0, 6)
	ps.content_margin_left = 12
	p.add_theme_stylebox_override("panel", ps)
	add_child(p)
	var h := HBoxContainer.new()
	p.add_child(h)
	prompt = UI.label("", 16, UI.AMBER, UI.bold)
	h.add_child(prompt)
	line = LineEdit.new()
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.keep_editing_on_text_submit = true
	for s in ["normal", "focus"]:
		line.add_theme_stylebox_override(s, UI.box(Color.TRANSPARENT, Color.TRANSPARENT, 0, 2))
	line.add_theme_color_override("font_color", UI.PAPER)
	line.add_theme_color_override("caret_color", UI.AMBER)
	line.text_submitted.connect(submit)
	line.text_changed.connect(func(_t): Sfx.play("key"))
	line.gui_input.connect(_keys)
	h.add_child(line)

func _ready() -> void:
	_prompt()
	say("СОВА 2.1. Набери [url=help][color=#e8ad2d]help[/color][/url], чтобы увидеть команды.")
	say("Подчёркнутое можно нажимать мышью.\n", "8fa3a1")

func say(bb: String, color := "") -> void:
	out.append_text(("[color=#%s]%s[/color]" % [color, bb] if color != "" else bb) + "\n")

func err(t: String) -> void:
	Sfx.play("err")
	say(t, "e2654b")

func _link(cmd: String, text: String) -> String:
	return "[url=%s][color=#e8ad2d]%s[/color][/url]" % [cmd, text]

func _prompt() -> void:
	prompt.text = "пароль:" if asking else host + " >"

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
	if asking:
		return
	var parts := Story.fix_layout(line.text).split(" ")
	var pool: Array = COMMANDS
	if parts.size() > 1:
		pool = known_hosts() if parts[0] == "connect" else Story.HOSTS[host].files.keys()
	var last := parts[parts.size() - 1]
	for c in pool:
		if c.begins_with(last):
			parts[parts.size() - 1] = c
			line.text = " ".join(parts)
			line.caret_column = line.text.length()
			return

func known_hosts() -> Array:
	var r := []
	for h in Story.DISCOVER:
		if Game.has(Story.DISCOVER[h]) or Game.has(h):
			r.append(h)
	return r

func submit(raw: String) -> void:
	line.clear()
	var s := Story.fix_layout(raw).strip_edges()
	if asking:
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
		"disconnect", "exit": _disconnect_host()
		"ls", "dir": _ls()
		"cat", "open": _cat(arg)
		"clear": out.clear()
		"date": say("03:47")
		"whoami": say("Пользователь: vera\nКто на самом деле сидит за столом: неизвестно")
		_: err("Нет такой команды: %s. Список команд: help" % a[0].replace("[", "[lb]"))

func _help() -> void:
	say("""  scan               найти соседние узлы
  connect <узел>     подключиться по имени или адресу
  disconnect         вернуться на свой компьютер
  ls                 список файлов
  cat <файл>         прочитать файл
  open <файл>        открыть файл, шифры откроются в «Дешифраторе»
  clear              очистить экран

  Tab дополняет имя, стрелка вверх повторяет команду.
  Раскладку переключать не нужно.""")

func _scan() -> void:
	say("Узлы, которые отвечают:")
	for h in known_hosts():
		var d: Dictionary = Story.HOSTS[h]
		var locked: bool = d.has("flag") and not Game.has(d.flag)
		say("  %s  %s  %s%s" % [_link("connect " + h, h) + " ".repeat(10 - h.length()), d.ip.rpad(10), d.title, "  [color=#e2654b]закрыт[/color]" if locked else ""])

func _find(arg: String) -> String:
	for h in Story.HOSTS:
		if h == arg or Story.HOSTS[h].ip == arg:
			return h
	return ""

func _connect_to(arg: String) -> void:
	if arg == "":
		err("Куда подключаться? Например: connect bulka")
		return
	var h := _find(arg)
	if h == "" or (h == arg and h != "sova" and not h in known_hosts()):
		err("Узел %s не отвечает. Проверь имя через scan." % arg.replace("[", "[lb]"))
		return
	if h == "sova":
		_disconnect_host()
		return
	var d: Dictionary = Story.HOSTS[h]
	pending = h
	if d.has("flag") and Game.has(d.flag):
		enter()
	elif d.has("pass") and not (d.has("pass_flag") and Game.has(d.pass_flag)):
		say("%s просит пароль. Пустая строка отменит вход." % d.title)
		asking = true
		_prompt()
	elif d.has("gate"):
		_gate(d)
	else:
		enter()

func _password(s: String) -> void:
	asking = false
	if s == "":
		say("Вход отменён.")
	elif s == Story.HOSTS[pending].pass:
		var d: Dictionary = Story.HOSTS[pending]
		say("Пароль принят.", "8cc295")
		if d.has("pass_flag"):
			Game.set_flag(d.pass_flag)
		if d.has("gate"):
			_gate(d)
		else:
			enter()
	else:
		err("Пароль не подошёл. Чтобы попробовать ещё раз, повтори connect.")
	_prompt()

func _gate(d: Dictionary) -> void:
	say("За паролем стоит фильтр. Открываю «Маршрут»." if d.gate == "route" else "На двери кодовый замок. Открываю «Замок».")
	gate_requested.emit(d.gate)

func enter() -> void:
	host = pending
	var d: Dictionary = Story.HOSTS[host]
	Sfx.play("ok")
	say("\n[b]%s[/b]  %s" % [d.title, d.ip], "8cc295")
	say(d.get("banner", "") + " Набери " + _link("ls", "ls") + ", чтобы увидеть файлы.")
	_prompt()
	if d.has("flag"):
		Game.set_flag(d.flag)

func _disconnect_host() -> void:
	host = "sova"
	say("Ты на своём компьютере.")
	_prompt()

func _ls() -> void:
	for f in Story.HOSTS[host].files:
		say("  " + _link("cat " + f, f))

func _cat(f: String) -> void:
	if f == "":
		err("Какой файл? Список покажет ls")
		return
	if not Story.HOSTS[host].files.has(f):
		err("Здесь нет файла %s. Список покажет ls" % f.replace("[", "[lb]"))
		return
	var text := Story.file_text(host, f)
	say("\n" + text.replace("[", "[lb]") + "\n")
	if f.ends_with(".enc"):
		say("Текст зашифрован, открываю «Дешифратор».", "e8ad2d")
		open_cipher.emit(text)
	var k := host + "/" + f
	if Story.READ_FLAGS.has(k):
		Game.set_flag(Story.READ_FLAGS[k])
