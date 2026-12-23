class_name AppCams extends App
var order := [1, 3, 0, 2]
var row: HBoxContainer
var msg: Label

func setup() -> void:
	add_child(UI.wrap("Четыре кадра за одну ночь. Часы на камерах врут, каждая по-своему: сколько именно, написано в файле chasy.txt в архиве клиники. Расставь кадры по настоящему времени, слева направо.", 16))
	row = UI.row(10)
	row.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(row)
	var f := UI.row(10)
	add_child(f)
	msg = UI.wrap("", 16)
	f.add_child(msg)
	f.add_child(UI.button("Проверить порядок", check, "cams"))
	refresh()

func refresh() -> void:
	UI.clear(row)
	for i in 4:
		var c: Array = DMisc.CAMS[order[i]]
		var v := UI.col(6)
		var p := UI.panel(UI.bevel(UI.NIGHT, false, 4))
		var tb := TextureButton.new()
		tb.texture_normal = load("res://img/%s.jpg" % c[0])
		tb.ignore_texture_size = true
		tb.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		tb.custom_minimum_size = Vector2(300, 225)
		p.add_child(tb)
		v.add_child(p)
		v.add_child(UI.label(c[1], 16, UI.INK, UI.bold))
		v.add_child(UI.label("на часах " + c[2], 16, UI.INK, UI.mono))
		var b := UI.row(6)
		b.add_child(UI.button("◄", _move.bind(i, -1)))
		b.add_child(UI.button("►", _move.bind(i, 1)))
		v.add_child(b)
		row.add_child(v)

func _move(i: int, d: int) -> void:
	var j := i + d
	if j < 0 or j > 3:
		return
	var t: int = order[i]
	order[i] = order[j]
	order[j] = t
	Sfx.play("tile")
	refresh()

func check() -> void:
	if order == [0, 1, 2, 3]:
		Sfx.play("ok")
		msg.text = "03:46 Нора выходит из студии. 03:47 идёт через парковку. 03:53 въезжает фургон. 04:00 на причале двое, и один из них в плаще смотрителя. Она ушла за шесть минут до них."
		Game.set_flag("cams")
	else:
		Sfx.play("err")
		msg.text = "Не сходится. Спешат: вычти. Отстают: прибавь."
