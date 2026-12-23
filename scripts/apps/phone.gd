class_name AppPhone extends App
var disp: Label
var who: Label
var text: Label
var number := ""
var node := {}
var busy := 0 # номер текущего звонка
var asking := false
var talk := ""

func setup() -> void:
	var h := UI.row(14)
	h.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(h)
	var l := UI.col(8)
	h.add_child(l)
	var dp := UI.panel(UI.bevel(Color("93a87a"), false, 10))
	disp = UI.label("", 28, Color("1c2614"), UI.mono)
	disp.custom_minimum_size = Vector2(230, 38)
	dp.add_child(disp)
	l.add_child(dp)
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	l.add_child(g)
	for c in "123456789*0#":
		var b := UI.button(c, press.bind(c))
		b.custom_minimum_size = Vector2(80, 52)
		b.add_theme_font_size_override("font_size", 24)
		b.focus_mode = Control.FOCUS_NONE
		g.add_child(b)
	var r := UI.row(6)
	l.add_child(r)
	var cb := UI.button("Позвонить", call_number)
	cb.add_theme_stylebox_override("normal", UI.bevel(UI.GREEN, true, 8))
	cb.size_flags_horizontal = SIZE_EXPAND_FILL
	r.add_child(cb)
	var hb := UI.button("Сброс", hang)
	hb.add_theme_stylebox_override("normal", UI.bevel(UI.RED.lightened(0.15), true, 8))
	r.add_child(hb)
	var p := UI.panel(UI.bevel(UI.PAPER, false, 16))
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(p)
	var v := UI.col(10)
	p.add_child(v)
	who = UI.wrap("Набери номер", 19, UI.INK, UI.weight(UI.sans, 700))
	v.add_child(who)
	text = UI.wrap("Код города набирать не нужно. Цифры можно вводить с клавиатуры.\n\nПогода: 555-0147", 19)
	text.add_theme_constant_override("line_spacing", 5)
	v.add_child(text)

func _unhandled_key_input(e: InputEvent) -> void:
	if not (win.visible and win.active and e.is_pressed()):
		return
	var c := char(e.unicode) if e.unicode > 0 else ""
	if c != "" and c in "0123456789*#":
		press(c)
	elif e.keycode == KEY_BACKSPACE:
		number = number.left(-1)
		_show()
	elif e.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		call_number()

func _show() -> void:
	var n := number
	if not asking and n.length() > 3:
		n = n.left(3) + "-" + n.substr(3) if n.length() <= 7 else n.left(3) + "-" + n.substr(3, 3) + "-" + n.substr(6)
	disp.text = n

func press(c: String) -> void:
	Sfx.play("dt_" + {"*": "star", "#": "hash"}.get(c, c), -4)
	if busy and not asking:
		return
	if number.length() < 10:
		number += c
	_show()
	if asking and number.length() >= int(node.ask[1]):
		_answer()

func hang() -> void:
	if busy:
		Sfx.play("pickup")
	busy = 0
	asking = false
	number = ""
	_voice("")
	who.text = "Набери номер"
	text.text = ""
	os.quiet(false)
	_show()

func hidden() -> void:
	hang()

func _voice(v: String) -> void:
	if talk != "":
		Sfx.unloop("talk_" + talk, 0.08)
	talk = v
	if v != "":
		Sfx.loop("talk_" + v, -5, "Sfx", 0.0)

func call_number() -> void:
	if busy or number == "":
		return
	var id := randi() + 1
	busy = id
	var n := number
	os.quiet(true)
	who.text = "Вызов…"
	text.text = ""
	Sfx.play("ring")
	await get_tree().create_timer(2.4 / Game.speed).timeout
	if busy != id:
		return
	if not DMisc.PHONE.has(n) or not n.is_valid_int() or not Game.has(DMisc.PHONE[n].get("need", "")):
		who.text = "Нет ответа"
		text.text = "Набранный номер не обслуживается."
		Sfx.play("err")
		busy = 0
		number = ""
		return
	Sfx.play("pickup")
	run_node(n, id)

func run_node(n: String, id: int) -> void:
	node = DMisc.PHONE[n]
	asking = false
	who.text = node.name
	for l in node.lines:
		var s: String = l[1].replace("{weather}", DMisc.WEATHER[clampi(Game.night, 1, 7)])
		text.text = s
		text.visible_ratio = 0
		_voice(l[0])
		var d := maxf(0.8, s.length() / 17.0) / Game.speed
		create_tween().tween_property(text, "visible_ratio", 1.0, d * 0.85)
		await get_tree().create_timer(d).timeout
		if busy != id:
			return
		_voice("")
		await get_tree().create_timer((0.7 + s.length() * 0.012) / Game.speed).timeout
		if busy != id:
			return
	Game.set_flag(node.get("flag", ""))
	if node.has("ask"):
		asking = true
		number = ""
		_show()
		text.text = node.ask[0] + ":"
		text.visible_ratio = 1
	else:
		Sfx.play("pickup")
		text.text = "Связь закончена.\n\n" + "\n".join(node.lines.map(func(x): return "— " + x[1].replace("{weather}", DMisc.WEATHER[clampi(Game.night, 1, 7)])))
		text.add_theme_font_size_override("font_size", 19 if text.text.length() < 500 else 15)
		text.visible_ratio = 1
		busy = 0
		number = ""
		_show()
		os.quiet(false)

func _answer() -> void:
	var a := number
	number = ""
	var id := busy
	if node.ask[2].has(a):
		asking = false
		Sfx.play("ok")
		run_node(node.ask[2][a], id)
	else:
		Sfx.play("err")
		text.text = node.ask[3] + "\n\n" + node.ask[0] + ":"
	_show()
