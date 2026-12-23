class_name AppRadio extends App
var f := 90.0
var dial: Control
var text: Label
var name_l: Label
var strip: Control
var morse: Dictionary
var cur := {}
var held := 0.0
var on := false
var slider: HSlider

func setup() -> void:
	morse = JSON.parse_string(FileAccess.get_file_as_string("res://audio/morse.json"))
	dial = Control.new()
	dial.custom_minimum_size = Vector2(640, 130)
	dial.draw.connect(_draw_dial)
	dial.gui_input.connect(func(e):
		if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventMouseMotion and e.button_mask & 1):
			tune(87.0 + (e.position.x - 30) / (dial.size.x - 60) * 21.0))
	add_child(dial)
	var h := UI.row(8)
	add_child(h)
	h.add_child(UI.button("−0,1", func(): tune(f - 0.1)))
	slider = HSlider.new()
	slider.min_value = 87.0
	slider.max_value = 108.0
	slider.step = 0.1
	slider.size_flags_horizontal = SIZE_EXPAND_FILL
	slider.custom_minimum_size.y = 28
	slider.value_changed.connect(tune)
	h.add_child(slider)
	h.add_child(UI.button("+0,1", func(): tune(f + 0.1)))
	name_l = UI.label("", 18, UI.INK, UI.weight(UI.sans, 700))
	add_child(name_l)
	strip = Control.new()
	strip.custom_minimum_size = Vector2(640, 54)
	strip.draw.connect(_draw_strip)
	add_child(strip)
	text = UI.wrap("", 17)
	text.custom_minimum_size.y = 80
	add_child(text)
	tune(90.0)

func shown() -> void:
	on = true
	os.quiet(true)
	Sfx.loop("static", -14, "Sfx", 0.2)
	_mix()

func hidden() -> void:
	on = false
	Sfx.unloop("static")
	for s in DMisc.RADIO:
		Sfx.unloop(_snd(s), 0.2)
	os.quiet(false)

func _snd(s: Dictionary) -> String:
	return "morse" if s.has("morse") else ("talk_" + s.voice if s.has("voice") else "m_" + s.music)

func tune(x: float) -> void:
	f = snappedf(clampf(x, 87.0, 108.0), 0.1)
	slider.set_value_no_signal(f)
	held = 0
	_mix()
	dial.queue_redraw()

func _mix() -> void:
	cur = {}
	var best := 1.0
	for s in DMisc.RADIO:
		if not Game.has(s.get("need", "")):
			continue
		var d := absf(f - s.f)
		var g := clampf(1.0 - d / 0.45, 0, 1)
		if on:
			if g > 0.05:
				Sfx.loop(_snd(s), linear_to_db(g) - (8 if not s.has("morse") else 4), "Sfx", 0.0)
			else:
				Sfx.unloop(_snd(s), 0.0)
		if d < best:
			best = d
			if d < 0.15:
				cur = s
	if on:
		Sfx.loop("static", linear_to_db(clampf(best / 0.45, 0.04, 1.0)) - 10, "Sfx", 0.0)
	name_l.text = ("%.1f МГц   " % f).replace(".", ",") + (cur.name if not cur.is_empty() else "помехи")
	text.text = cur.lines[0].replace("{weather}", DMisc.WEATHER[clampi(Game.night, 1, 7)]) if not cur.is_empty() else "Шшшшшш."
	strip.visible = cur.has("morse")

func _process(d: float) -> void:
	if not on:
		return
	if strip.visible:
		strip.queue_redraw()
	if cur.has("flag"):
		held += d * Game.speed
		if held > 1.5:
			Game.set_flag(cur.flag)

func _draw_dial() -> void:
	var r := Rect2(Vector2.ZERO, dial.size)
	dial.draw_rect(r, Color("3a2210"))
	dial.draw_rect(r.grow(-8), Color("1a120a"))
	dial.draw_rect(r.grow(-14), Color("e9b45c"))
	dial.draw_rect(Rect2(14, 14, dial.size.x - 28, 34), Color("f6d48c"))
	var w := dial.size.x - 60
	for i in 211:
		var x := 30 + i / 210.0 * w
		var big := i % 10 == 0
		dial.draw_line(Vector2(x, 40), Vector2(x, 66 if big else (54 if i % 5 == 0 else 48)), Color("2a1706"), 2 if big else 1)
		if i % 20 == 0:
			dial.draw_string(UI.arimo, Vector2(x - 20, 92), str(87 + i / 10), HORIZONTAL_ALIGNMENT_CENTER, 40, 18, Color("2a1706"))
	var nx := 30 + (f - 87) / 21.0 * w
	dial.draw_line(Vector2(nx, 16), Vector2(nx, dial.size.y - 16), Color("d02c12"), 3)

func _draw_strip() -> void:
	strip.draw_rect(Rect2(Vector2.ZERO, strip.size), UI.NIGHT)
	var p: AudioStreamPlayer = Sfx.loops.get("morse")
	var t: float = p.get_playback_position() if p else 0.0
	var L: float = morse.len
	var k := 70.0
	for rep in [-1, 0, 1]:
		for e in morse.on:
			var a: float = strip.size.x * 0.75 + (e[0] + rep * L - t) * k
			var b: float = strip.size.x * 0.75 + (e[1] + rep * L - t) * k
			if b > 0 and a < strip.size.x * 0.75:
				strip.draw_rect(Rect2(a, 20, minf(b, strip.size.x * 0.75) - a, 14), UI.AMBER)
	var lit: bool = morse.on.any(func(e): return t >= e[0] and t <= e[1])
	strip.draw_circle(Vector2(strip.size.x * 0.88, 27), 16, UI.AMBER if lit else Color("3a2c10"))
