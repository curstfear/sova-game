class_name AppCase extends App
# «Дело»: цели ночи и вопросы, на которые надо ответить
var goals: VBoxContainer
var qs: VBoxContainer
var foot: Label
var btn: Button
var off: Button

func setup() -> void:
	var h := UI.row(12)
	h.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(h)
	var gp := UI.panel(UI.bevel(Color("e6cf86"), false, 14))
	gp.custom_minimum_size.x = 320
	goals = UI.col(8)
	gp.add_child(UI.scroll(goals))
	h.add_child(gp)
	var qp := UI.panel(UI.bevel(UI.PAPER, false, 14))
	qp.size_flags_horizontal = SIZE_EXPAND_FILL
	qs = UI.col(10)
	qp.add_child(UI.scroll(qs))
	h.add_child(qp)
	var f := UI.row(10)
	add_child(f)
	foot = UI.wrap("", 15)
	f.add_child(foot)
	btn = UI.button("Проверить ответы", check, "case")
	f.add_child(btn)
	off = UI.button("Выключить компьютер", func(): os.end_night(), "system")
	off.add_theme_stylebox_override("normal", UI.bevel(UI.AMBER, true, 8))
	f.add_child(off)
	Game.flag_set.connect(func(_f): refresh())
	refresh()

func shown() -> void:
	refresh()

func solved() -> bool:
	return Game.has("case%d" % Game.night)

func refresh() -> void:
	UI.clear(goals)
	goals.add_child(UI.wrap(DMisc.NIGHTS[clampi(Game.night, 1, 7)][0] + "\n" + DMisc.NIGHTS[clampi(Game.night, 1, 7)][1], 20, UI.INK, UI.weight(UI.sans, 700)))
	for l in Game.leads():
		var done := Game.has(l[0])
		goals.add_child(UI.wrap(("✓ " if done else "○ ") + l[1], 16, Color("5d6b3c") if done else UI.INK))
	if Game.lanterns() > 0:
		goals.add_child(HSeparator.new())
		goals.add_child(UI.wrap("Фонари: %d из 7\n" % Game.lanterns() + ", ".join(DMisc.LANTERNS.filter(func(l): return Game.has(l[0])).map(func(l): return l[1])), 15))
	UI.clear(qs)
	var list: Array = DMisc.CASE[clampi(Game.night, 0, 7)]
	if list.is_empty():
		qs.add_child(UI.wrap("Сегодня вопросов нет. Только решение.", 18))
	for i in list.size():
		var q: Dictionary = list[i]
		qs.add_child(UI.wrap("%d. %s" % [i + 1, q.q], 17, UI.INK, UI.weight(UI.sans, 600)))
		var ob := OptionButton.new()
		var items: Array = DMisc.PEOPLE if q.o is String else q.o
		ob.add_item("Выбери ответ")
		for it in items:
			ob.add_item(it)
		var key := "%d.%d" % [Game.night, i]
		ob.select(items.find(Game.answers.get(key, "")) + 1)
		ob.disabled = solved()
		ob.item_selected.connect(func(ix):
			Sfx.play("paper", -6)
			Game.answers[key] = items[ix - 1] if ix > 0 else ""
			Game.save_game())
		qs.add_child(ob)
	btn.visible = not list.is_empty() and not solved()
	off.visible = solved() and Game.leads_left().is_empty()
	if solved():
		var left := Game.leads_left()
		foot.text = "Дело этой ночи закрыто. Можно выключать компьютер." if left.is_empty() else "Ответы верные. Осталось: " + ", ".join(left.map(func(l): return l[1].to_lower()))
	elif foot.text == "" or foot.text.begins_with("Дело"):
		foot.text = "Ответы можно менять сколько угодно."

func check() -> void:
	var list: Array = DMisc.CASE[Game.night]
	var ok := 0
	for i in list.size():
		if Game.answers.get("%d.%d" % [Game.night, i], "") == list[i].a:
			ok += 1
	if ok == list.size():
		Sfx.play("win")
		Game.set_flag("case%d" % Game.night)
		refresh()
	else:
		Sfx.play("err")
		foot.text = "Верно %d из %d. Какие именно, не скажу." % [ok, list.size()]
