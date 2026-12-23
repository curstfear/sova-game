extends "res://tests/playthrough.gd"
# Живой ввод: мышь и клавиатура через настоящий обработчик
func key(k: int, u := 0) -> void:
	for pr in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.unicode = u
		e.pressed = pr
		main._input(e)
	await get_tree().process_frame
func type(s: String) -> void:
	for ch in s: await key(ch.to_upper().unicode_at(0), ch.unicode_at(0))
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="): shots = a.substr(6)
	Game.save_path = "user://test_ui.json"
	Game.reset(); Game.speed = 30.0
	main = load("res://main.tscn").instantiate(); add_child(main)
	await w(0.3); await shot("u0_menu")
	Game.speed = 1.0
	main.sit(1)
	await w(1.3); await shot("u0_zoom")
	Game.speed = 30.0
	await until(func(): return main.login_edit != null, "вход"); await w(0.3)
	await shot("u1_login")
	await type("biscuit98"); ck("печать в поле: " + main.login_edit.text, main.login_edit.text == "biscuit98")
	await key(KEY_ENTER); fl("login")
	await until(func(): return Game.mails.size() >= 2, "письма"); await w(0.3)
	var os: Desktop = main.os
	Game.set_flag("l_dale"); await w(0.2)
	await shot("u2_desktop")
	await click_on(os.badges.case)
	await w(0.1)
	var cs: AppCase = os.apps.case
	var ob: OptionButton = cs.qs.find_children("*", "OptionButton", true, false)[0]
	await click_on(ob); await w(0.3); await shot("u3_dropdown")
	var pop := ob.get_popup()
	ck("список открылся", pop.visible)
	await click(Vector2(pop.position) + Vector2(60, pop.size.y / float(pop.item_count) * 1.5)); await w(0.2)
	ck("выбран ответ: " + str(Game.answers), Game.answers.get("1.0", "") == "Нора Уитлок")
	# перетаскивание окна
	var win: OSWindow = os.wins.case
	var p0 := win.position
	var from := win.get_global_rect().position + Vector2(300, 18)
	for st in [[from, true], [from + Vector2(80, 30), null], [from + Vector2(160, 60), null], [from + Vector2(160, 60), false]]:
		var q: Vector2 = st[0]
		for i in 6: q += st[0] - main.to_screen(main.RECT.position + q)
		var e: InputEvent = InputEventMouseMotion.new() if st[1] == null else InputEventMouseButton.new()
		e.position = main.RECT.position + q
		if st[1] == null: e.button_mask = 1
		else:
			e.button_index = 1
			e.pressed = st[1]
		main._input(e); await get_tree().process_frame
	ck("окно подвинулось %s -> %s" % [p0, win.position], win.position.distance_to(p0) > 60)
	win.close()
	await click_on(os.badges.web); await until(func(): return os.apps.web.url == "lantern.com", "стартовая"); await w(0.2)
	await type("beacon"); await key(KEY_ENTER); await w(0.4)
	ck("поиск с клавиатуры: " + os.apps.web.url, os.apps.web.url == "lantern.com?beacon")
	await shot("u4_search")
	os.minimize_all()
	await click_on(os.badges.term); await type("help"); await key(KEY_ENTER)
	await type("adm"); await key(KEY_TAB); await w(0.1); await shot("u5_term")
	ck("терминал ответил", "scan" in os.apps.term.out.get_parsed_text())
	os.minimize_all()
	await click_on(os.badges.phone); await type("5550147"); ck("телефон с клавиатуры: " + os.apps.phone.number, os.apps.phone.number == "5550147")
	await key(KEY_ENTER); await w(0.5); await shot("u6_phone"); os.minimize_all()
	for a in ["notes", "hints", "music", "mines", "eel", "system"]:
		await click_on(os.badges[a]); await w(0.15)
		if a == "eel": await key(KEY_SPACE); await key(KEY_DOWN); await w(0.4)
		if a == "mines": await click_on(os.apps.mines.cells[40])
		if a == "notes": await type("abc"); ck("блокнот", Game.notes == "abc")
		if a == "hints":
			var hb: Array = os.apps.hints.find_children("*", "Button", true, false)
			await click_on(hb[0]); ck("подсказка открылась", Game.hints.size() == 1)
		await shot("u7_" + a); os.minimize_all()
	os.launch("defense"); os.apps.defense.start(); await w(0.3); await shot("u8_defense"); os.minimize_all()
	Game.speed = 1.0; main.power(false); await w(0.6); main.screen_on(false); main._card(4); await w(1.6); await shot("u9_card")
	print("ИТОГ: проверок ок %d, провалов %d" % [n_ok, fails])
	get_tree().quit()
