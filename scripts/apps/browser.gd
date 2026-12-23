class_name AppBrowser extends App
var addr: LineEdit
var holder: VBoxContainer
var bg: PanelContainer
var status: Label
var bar: ProgressBar
var hist: Array[String] = []
var pos := -1
var url := ""
var token := 0
static var dialed := 0

func setup() -> void:
	add_theme_constant_override("separation", 6)
	var h := UI.row(4)
	add_child(h)
	for a in [["◄", func(): _step(-1)], ["►", func(): _step(1)], ["Домой", func(): go("lantern.com")]]:
		h.add_child(UI.button(a[0], a[1]))
	addr = LineEdit.new()
	addr.size_flags_horizontal = SIZE_EXPAND_FILL
	addr.text_submitted.connect(func(s): go(s))
	h.add_child(addr)
	h.add_child(UI.button("Перейти", func(): go(addr.text)))
	var fav := UI.row(4)
	add_child(fav)
	for a in [["Lantern", "lantern.com"], ["WHLN 88.3", "whln.com"], ["The Beacon", "beacon.com"], ["Округ", "halloran.gov"], ["Дневник", "nightowl.diary.net"]]:
		var b := UI.button(a[0], go.bind(a[1]))
		b.flat = true
		b.add_theme_font_size_override("font_size", 14)
		fav.add_child(b)
	bg = UI.panel(UI.box(Color.WHITE))
	bg.size_flags_vertical = SIZE_EXPAND_FILL
	bg.clip_contents = true
	add_child(bg)
	holder = UI.col(0)
	bg.add_child(UI.scroll(holder))
	var st := UI.row(8)
	add_child(st)
	status = UI.label("Готово", 14)
	status.size_flags_horizontal = SIZE_EXPAND_FILL
	st.add_child(status)
	bar = ProgressBar.new()
	bar.custom_minimum_size = Vector2(180, 16)
	bar.show_percentage = false
	st.add_child(bar)

func shown() -> void:
	if url == "":
		go("lantern.com")

func open(arg: Variant) -> void:
	if arg is String:
		go(arg)

static func norm(s: String) -> String:
	s = s.strip_edges().to_lower()
	for p in ["http://", "https://", "www."]:
		s = s.trim_prefix(p)
	s = s.trim_suffix("/")
	if not DWeb.P.has(s) and DWeb.P.has(Game.fix_layout(s)):
		s = Game.fix_layout(s)
	return s

func _step(d: int) -> void:
	if pos + d >= 0 and pos + d < hist.size():
		pos += d
		_load(hist[pos])

func go(s: String) -> void:
	s = norm(s)
	if s == "":
		return
	if not "." in s and not s.begins_with("?"): # запрос вместо адреса
		s = "lantern.com?" + s
	hist = hist.slice(0, pos + 1)
	hist.append(s)
	pos = hist.size() - 1
	_load(s)

func _load(s: String) -> void:
	token += 1
	var my := token
	addr.text = s
	bar.value = 0
	if dialed != Game.night and Game.speed <= 1.0:
		dialed = Game.night
		status.text = "Соединение с сетью Halloran Online, 555-0110…"
		Sfx.play("modem", -8)
		var tw := create_tween()
		tw.tween_property(bar, "value", 60.0, 6.0)
		await tw.finished
		if my != token:
			return
	status.text = "Открываю " + s + "…"
	Sfx.hdd()
	var tw2 := create_tween()
	tw2.tween_property(bar, "value", 100.0, randf_range(0.25, 0.7) / Game.speed)
	await tw2.finished
	if my != token:
		return
	render(s)
	bar.value = 0
	status.text = "Готово"

func render(s: String) -> void:
	url = s
	UI.clear(holder)
	(holder.get_parent() as ScrollContainer).scroll_vertical = 0
	var q := ""
	if s.begins_with("lantern.com?"):
		q = s.substr(12)
		s = "lantern.com"
	var ok: bool = DWeb.P.has(s) and Game.has(DWeb.P[s].get("need", ""))
	var p: Dictionary = DWeb.P[s] if ok else {"site": "gov", "title": "Страница не найдена", "body": "[b]404[/b]\n\nПо адресу %s ничего нет. Или уже нет.\n\n[url=lantern.com]Поискать в Lantern[/url]" % s.replace("[", "[lb]")}
	var st: Dictionary = DWeb.S[p.site]
	if not ok:
		st = {"name": "Ошибка", "bg": "ffffff", "fg": "222222", "link": "1a4fa0", "head": "dddddd", "hfg": "333333", "font": "arimo", "tag": "сервер не отвечает"}
	bg.add_theme_stylebox_override("panel", UI.box(Color(st.bg)))
	var serif: bool = st.font == "tinos"
	var f: Font = UI.tinos if serif else UI.arimo
	var fb: Font = UI.tinos_bold if serif else UI.weight(UI.arimo, 700)
	var fg := Color(st.fg)
	var head := UI.panel(UI.box(Color(st.head), Color(fg, 0.35), 0, 18))
	(head.get_theme_stylebox("panel") as StyleBoxFlat).border_width_bottom = 2
	var hv := UI.col(0)
	head.add_child(hv)
	hv.add_child(UI.label(st.name, 34 if serif else 30, Color(st.hfg), fb))
	hv.add_child(UI.label(st.tag, 14, Color(Color(st.hfg), 0.8), f))
	holder.add_child(head)
	var mc := MarginContainer.new()
	for m in ["left", "right", "top", "bottom"]:
		mc.add_theme_constant_override("margin_" + m, 24)
	holder.add_child(mc)
	var v := UI.col(12)
	mc.add_child(v)
	if p.has("search"):
		_search(v, q, f, fb)
	var r := mobj()
	r.add_theme_font_override("normal_font", f)
	r.add_theme_font_override("bold_font", fb)
	r.add_theme_font_override("italics_font", f)
	r.add_theme_font_size_override("normal_font_size", 18)
	r.add_theme_font_size_override("bold_font_size", 18)
	r.add_theme_font_size_override("italics_font_size", 17)
	r.add_theme_color_override("default_color", fg)
	r.add_theme_constant_override("line_separation", 5)
	r.add_theme_constant_override("table_v_separation", 6)
	r.text = _links(p.body.replace("{news}", DWeb.NEWS[clampi(Game.night, 0, 7)]), st.link)
	r.meta_clicked.connect(_meta)
	r.meta_hover_started.connect(func(m): status.text = str(m).trim_prefix("photo:"))
	r.meta_hover_ended.connect(func(_m): status.text = "Готово")
	v.add_child(r)
	if p.has("form"):
		_form(v, p.form, f, fg)
	if ok and p.has("flag"):
		Game.set_flag(p.flag)

func _links(b: String, col: String) -> String:
	var re := RegEx.create_from_string("\\[url=([^\\]]+)\\](.*?)\\[/url\\]")
	return re.sub(b, "[url=$1][color=#%s]$2[/color][/url]" % col, true)

func _meta(m: Variant) -> void:
	Sfx.play("click", -4)
	var s := str(m)
	if s.begins_with("photo:"):
		os.launch("photo", s.substr(6))
	else:
		go(s)

func _form(v: VBoxContainer, fm: Dictionary, f: Font, fg: Color) -> void:
	var h := UI.row(8)
	v.add_child(h)
	h.add_child(UI.label(fm.label + ":", 17, fg, f))
	var e := LineEdit.new()
	e.custom_minimum_size.x = 260
	h.add_child(e)
	var msg := UI.wrap("", 16, UI.RED, f)
	var sub := func(_t = ""):
		if Game.matches(e.text, fm.ok):
			Sfx.play("ok")
			Game.set_flag(fm.flag)
			go(fm.go)
		else:
			Sfx.play("err")
			msg.text = fm.err
	e.text_submitted.connect(sub)
	h.add_child(UI.button(fm.button, sub))
	v.add_child(msg)
	e.grab_focus.call_deferred()

func _search(v: VBoxContainer, q: String, f: Font, fb: Font) -> void:
	var h := UI.row(8)
	v.add_child(h)
	var e := LineEdit.new()
	e.text = q
	e.placeholder_text = "Что ищем?"
	e.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(e)
	var sub := func(_t = ""): go("lantern.com?" + e.text)
	e.text_submitted.connect(sub)
	h.add_child(UI.button("Искать", sub))
	e.grab_focus.call_deferred()
	if q == "":
		v.add_child(UI.wrap("Подсказка: ищи имена, названия, странные слова. Lantern находит всё, что люди забыли удалить.", 16, Color("555555"), f))
		return
	var res := find(q)
	v.add_child(UI.label("Найдено: %d" % res.size(), 15, Color("777777"), f))
	for u in res:
		var r := mobj()
		r.add_theme_font_override("normal_font", f)
		r.add_theme_font_override("bold_font", fb)
		r.add_theme_font_size_override("normal_font_size", 16)
		r.add_theme_font_size_override("bold_font_size", 19)
		r.text = "[url=%s][color=#1a4fa0][b]%s[/b][/color][/url]\n[color=#2f7d3a]%s[/color]\n%s" % [u, DWeb.P[u].title + " | " + DWeb.S[DWeb.P[u].site].name, u, _snip(u)]
		r.meta_clicked.connect(_meta)
		v.add_child(r)

static func plain(s: String) -> String:
	return RegEx.create_from_string("\\[img[^\\]]*\\].*?\\[/img\\]|\\[[^\\]]*\\]").sub(s, "", true).replace("\n", " ").strip_edges()

func _snip(u: String) -> String:
	return plain(DWeb.P[u].body.replace("{news}", DWeb.NEWS[clampi(Game.night, 0, 7)])).left(150) + "…"

static func find(q: String) -> Array:
	var words := []
	for w in q.to_lower().split(" ", false):
		words.append(w.left(maxi(3, w.length() - 2)) if w.length() > 4 else w)
	var res := []
	for u in DWeb.P:
		var p: Dictionary = DWeb.P[u]
		if p.has("search") or not Game.has(p.get("need", "")):
			continue
		var hay: String = (u + " " + p.title + " " + DWeb.S[p.site].name + " " + plain(p.body)).to_lower()
		if words.all(func(w): return w in hay):
			res.append(u)
	return res
