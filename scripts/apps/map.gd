class_name AppMap extends App
var area: Control
var mark := Vector2(-1, -1)
var angles := [0.0, 0.0, 0.0]
var msg: Label

func setup() -> void:
	var h := UI.row(12)
	h.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(h)
	area = Control.new()
	area.custom_minimum_size = Vector2(860, 620)
	area.clip_contents = true
	area.draw.connect(_paint)
	area.mouse_default_cursor_shape = CURSOR_CROSS
	area.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			mark = e.position
			Sfx.play("tile")
			area.queue_redraw())
	h.add_child(area)
	var v := UI.col(10)
	v.custom_minimum_size.x = 250
	h.add_child(v)
	v.add_child(UI.wrap("Пеленг", 20, UI.INK, UI.weight(UI.sans, 700)))
	v.add_child(UI.wrap("Азимут: угол от севера по часовой стрелке. 0 вверх, 90 вправо, 180 вниз.", 15))
	for i in 3:
		v.add_child(UI.label(DMisc.MAP.towers[i][0], 16))
		var sb := SpinBox.new()
		sb.max_value = 359
		sb.suffix = "°"
		sb.value_changed.connect(func(x):
			angles[i] = x
			Sfx.play("tick", -10)
			area.queue_redraw())
		v.add_child(sb)
		sb.name = "a%d" % i
	v.add_child(UI.wrap("Потом кликни на карту туда, где линии сошлись.", 15))
	v.add_child(UI.button("Проверить точку", check, "map"))
	msg = UI.wrap("", 16)
	v.add_child(msg)

func check() -> void:
	var t := Vector2(DMisc.MAP.target[0], DMisc.MAP.target[1])
	var lines_ok := true
	for i in 3:
		lines_ok = lines_ok and absf(angles[i] - DMisc.MAP.towers[i][3]) <= 2
	if mark.x < 0:
		msg.text = "Сначала поставь точку."
	elif mark.distance_to(t) < 28 and (lines_ok or Game.has("map")):
		msg.text = "Консервный завод № 6. Закрыт с 1996 года. Нора уже была там, её снимок добавлен в «Фото»."
		Sfx.play("ok")
		Game.set_flag("map")
		os.launch("photo", "cannery")
	elif not lines_ok:
		msg.text = "Точка без пеленгов ничего не доказывает. Нужны три верных угла."
		Sfx.play("err")
	else:
		msg.text = "Линии сходятся в другом месте."
		Sfx.play("err")

func _paint() -> void:
	var c := area
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color("8fb3b5"))
	for i in 14:
		c.draw_arc(Vector2(900, 200), 80 + i * 34, 0, TAU, 60, Color(1, 1, 1, 0.10), 2)
	var land := PackedVector2Array([Vector2(0, 0), Vector2(520, 0), Vector2(545, 60), Vector2(500, 130), Vector2(560, 200), Vector2(620, 235), Vector2(600, 280), Vector2(660, 330), Vector2(720, 330), Vector2(700, 390), Vector2(630, 430), Vector2(650, 520), Vector2(590, 620), Vector2(0, 620)])
	c.draw_colored_polygon(land, Color("e4dcc0"))
	c.draw_polyline(land, Color("7d7562"), 3)
	c.draw_colored_polygon(PackedVector2Array([Vector2(700, 160), Vector2(720, 130), Vector2(765, 128), Vector2(785, 160), Vector2(760, 182), Vector2(715, 180)]), Color("e4dcc0"))
	c.draw_colored_polygon(PackedVector2Array([Vector2(0, 400), Vector2(130, 440), Vector2(180, 620), Vector2(0, 620)]), Color("c3cda0"))
	c.draw_colored_polygon(PackedVector2Array([Vector2(300, 0), Vector2(480, 0), Vector2(440, 60), Vector2(330, 50)]), Color("c3cda0"))
	for r in [[Vector2(0, 250), Vector2(180, 240), Vector2(360, 300), Vector2(600, 260)], [Vector2(170, 0), Vector2(190, 200), Vector2(170, 370), Vector2(250, 520), Vector2(260, 620)], [Vector2(190, 200), Vector2(420, 120), Vector2(520, 160)], [Vector2(360, 300), Vector2(420, 430), Vector2(560, 420), Vector2(640, 380)], [Vector2(250, 520), Vector2(420, 430)], [Vector2(360, 300), Vector2(420, 120)]]:
		c.draw_polyline(PackedVector2Array(r), Color("ffffff"), 9)
		c.draw_polyline(PackedVector2Array(r), Color("b9ae92"), 1)
	for i in 90:
		var p := Vector2((i * 97) % 480 + 30, (i * 61) % 520 + 50)
		c.draw_rect(Rect2(p, Vector2(9 + i % 5, 8 + i % 4)), Color("c4b48f"))
	for k in DMisc.MAP.places:
		var p := Vector2(DMisc.MAP.places[k][0], DMisc.MAP.places[k][1])
		c.draw_circle(p, 6, UI.INK)
		c.draw_circle(p, 3, UI.PAPER)
		var w := UI.sans.get_string_size(k, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var tp := p + Vector2(11, 5) if p.x + w + 20 < 860 else p + Vector2(-w / 2, 24)
		c.draw_rect(Rect2(tp + Vector2(-3, -14), Vector2(w + 6, 19)), Color(1, 1, 0.94, 0.75))
		c.draw_string(UI.sans, tp, k, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UI.INK)
	for i in 3:
		var t: Array = DMisc.MAP.towers[i]
		if angles[i] > 0:
			var d := Vector2.UP.rotated(deg_to_rad(angles[i]))
			c.draw_line(Vector2(t[1], t[2]), Vector2(t[1], t[2]) + d * 1000, Color(UI.RED, 0.85), 2, true)
		c.draw_arc(Vector2(t[1], t[2]), 13, 0, TAU, 30, UI.RED, 2, true)
	c.draw_line(Vector2(820, 600), Vector2(820, 550), UI.INK, 2)
	c.draw_colored_polygon(PackedVector2Array([Vector2(820, 538), Vector2(813, 556), Vector2(827, 556)]), UI.INK)
	c.draw_string(UI.bold, Vector2(814, 532), "С", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UI.INK)
	if mark.x >= 0:
		for s in [Vector2(-9, -9), Vector2(9, -9)]:
			c.draw_line(mark + s, mark - s, UI.RED, 4, true)
