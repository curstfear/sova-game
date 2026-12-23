extends Node
# Автопрохождение. godot [--headless] res://tests/playthrough.tscn -- [shots=ПАПКА] [ending=owl]
var main: Node
var shots := ""
var fails := 0
var n_ok := 0
func ck(name: String, c: bool) -> void:
	if c: n_ok += 1
	else:
		fails += 1
		print("ПРОВАЛ: ", name)
func fl(f: String) -> void: ck("флаг " + f, Game.has(f))
func w(s: float) -> void: await get_tree().create_timer(s).timeout
func shot(n: String) -> void:
	if shots == "": return
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shots + "/" + n + ".png")
func until(f: Callable, name: String, s := 25.0) -> void:
	var t0 := Time.get_ticks_msec()
	while not f.call():
		if Time.get_ticks_msec() - t0 > s * 1000:
			ck("ждём " + name, false)
			return
		await get_tree().process_frame
	n_ok += 1
func click(p: Vector2) -> void: # точка в координатах экрана ОС, без учёта кривизны
	var q := p
	for i in 6: # обратная кривизна итерациями
		q += p - main.to_screen(main.RECT.position + q)
	for pr in [null, true, false]:
		var e: InputEvent = InputEventMouseMotion.new() if pr == null else InputEventMouseButton.new()
		e.position = main.RECT.position + q
		if pr != null:
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = pr
		main._input(e)
		await get_tree().process_frame
func click_on(c: Control) -> void: await click(c.get_global_rect().get_center())
var pick := {}
func chats_done(tag := "") -> void: # отвечаем во всех чатах
	var idle := 0
	while idle < 12:
		var act := false
		for ch in Game.chats.keys():
			var c := Game.choices(ch)
			if not c.is_empty():
				var ix := 0
				for i in c.size():
					for f in c[i][1]:
						if pick.get(f, false): ix = i
						elif pick.has(f) and ix == i: ix = (i + 1) % c.size()
				Game.choose(ch, ix)
				act = true
			elif not Game.chats[ch].queue.is_empty(): act = true
		idle = 0 if act else idle + 1
		await w(0.05)
	if tag != "": main.os.launch("chat")
func web(u: String) -> AppBrowser:
	var b: AppBrowser = main.os.launch("web", u)
	await until(func(): return b.url == AppBrowser.norm(u), "страница " + u)
	return b
func form(b: AppBrowser, s: String) -> void:
	var e: LineEdit = b.holder.find_children("*", "LineEdit", true, false)[0]
	e.text = s
	e.text_submitted.emit(s)
	await w(0.3)
func solve_route() -> void:
	var r: AppGames.Route = main.os.apps.route
	for i in r.rounds:
		await until(func(): return r.running and r.round_n == i + 1, "раунд")
		for p in r.tiles.keys():
			while r.running and r.tiles[p] != r.solution[p]: r.turn(p)
		await w(0.2)
func solve_tuner() -> void:
	var a: AppGames.Tuner = main.os.apps.signal
	for i in a.rounds:
		await until(func(): return a.round_n == i + 1 and not a.done, "волна")
		for k in 3: a.sl[k].value = a.target[k]
		await w(0.25)
func hear(id: String) -> void:
	var a: AppAudio = main.os.launch("audio", id)
	a.toggle()
	await get_tree().process_frame
	a._seek(a.length * 0.93)
	await w(0.4)
	a.stop()
func dial(s: String) -> void:
	var p: AppPhone = main.os.launch("phone")
	for c in s: p.press(c)
	if not p.asking and p.busy == 0: p.call_number()
	await w(0.1)
	await until(func(): return p.asking or p.busy == 0, "звонок " + s, 30)
func case_done() -> void:
	print("ночь ", Game.night, " t=", Time.get_ticks_msec() / 1000)
	var a: AppCase = main.os.launch("case")
	var list: Array = DMisc.CASE[Game.night]
	for i in list.size():
		ck("ответ есть в вариантах %d.%d" % [Game.night, i], list[i].a in (DMisc.PEOPLE if list[i].o is String else list[i].o))
		Game.answers["%d.%d" % [Game.night, i]] = list[i].a
	a.check()
	fl("case%d" % Game.night)
	for l in Game.leads_left(): ck("цель осталась: " + l[0], false)
	ck("кнопка сна", a.off.visible)
	await shot("n%d_case" % Game.night)
	main.end_night()
	await w(0.5)
	await until(func(): return main.stage.find_children("*", "Button", true, false).size() > 0, "экран сна")
	await w(1.2)
	await shot("n%d_sleep" % Game.night)
	var n := Game.night + 1
	main.stage.find_children("*", "Button", true, false)[0].pressed.emit()
	await until(func(): return main.os != null and Game.has("night%d" % n), "ночь %d" % n, 40)
	await w(1.0)
func close_all() -> void: main.os.minimize_all()

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="): shots = a.substr(6)
	Game.save_path = "user://test_%d.json" % OS.get_process_id()
	Game.reset()
	Game.speed = 30.0
	pick = {"told_drawer": false, "told_june": false, "told_heron": false, "warned_june": true, "bluffed_ray": true}
	main = load("res://main.tscn").instantiate()
	add_child(main)
	await w(0.3)
	await shot("00_menu")
	main.sit(1)
	await until(func(): return main.login_edit != null, "вход")
	await w(0.2)
	await shot("01_login")
	main.try_login("нет")
	ck("неверный пароль", not Game.has("login"))
	main.try_login("ишысгше98" if false else "biscuit98")
	fl("login")
	await until(func(): return Game.mails.size() >= 2, "письма")
	await w(0.5)
	await shot("02_desktop")
	var os: Desktop = main.os
	# настоящий клик по значку почты
	await click_on(os.badges.mail)
	ck("клик по значку открыл почту", os.wins.has("mail") and os.wins.mail.visible)
	for m in Game.mails.duplicate(): os.launch("mail", m)
	await w(0.2)
	await shot("03_mail")
	os.launch("photo", "pier")
	await w(0.2)
	await shot("04_photo")
	var f: AppFiles = os.launch("files")
	ck("ящик", not f.unlock("Ящик", "1234") and f.unlock("Ящик", "4471"))
	f.cd("")
	await shot("05_files")
	await hear("show_0926"); fl("tape_show")
	os.apps.audio.toggle()
	os.apps.audio._seek(8.0)
	await w(0.3)
	await shot("06_audio")
	os.apps.audio.stop()
	for q in ["beacon", "уитлок", "халсион", "маяк"]: ck("поиск " + q, AppBrowser.find(q).size() > 0)
	var b := await web("lantern.com?уитлок")
	await shot("07_search")
	await web("beacon.com"); await shot("08_beacon")
	for u in DWeb.P:
		if DWeb.P[u].get("flag", "") == "obit": await web(u)
	fl("obit")
	await web("whln.com"); await shot("09_whln")
	for u in DWeb.P:
		if DWeb.P[u].has("form") and DWeb.P[u].form.flag == "staff":
			b = await web(u)
			await form(b, "мимо")
			ck("чужой пароль", not Game.has("staff"))
			await form(b, "ferris")
	fl("staff")
	await w(0.4)
	await shot("10_staff")
	await chats_done("x"); await w(0.2); await shot("11_chat")
	await case_done()
	# ночь 2
	os = main.os
	for u in DWeb.P:
		if DWeb.P[u].has("form") and DWeb.P[u].form.flag == "archive": b = await web(u); await form(b, "колдуэлл")
	fl("archive")
	for k in DFiles.F:
		if DFiles.F[k].t == "enc" and DFiles.F[k].flag == "dale":
			var c: AppCipher = os.launch("cipher", k)
			c.slider.value = 5; await shot("20_cipher")
			c.slider.value = 11
	fl("dale")
	os.launch("photo", "mirror"); await w(0.2); await shot("21_mirror")
	for u in DWeb.P:
		if DWeb.P[u].has("form") and DWeb.P[u].form.flag == "tommy_card": b = await web(u); await form(b, "TB-0417")
	fl("tommy_card")
	await w(0.3); await shot("22_card")
	for k in DFiles.F:
		if DFiles.F[k].t == "restore":
			var r: AppGames.Restore = os.launch("restore", k)
			await w(0.2); r.tap(3); await shot("23_restore"); r.tap(3)
			for i in 20:
				if r.order[i] != i:
					r.tap(i); r.tap(r.order.find(i))
	fl("board")
	await w(0.3); await shot("24_board")
	var ph: AppPhoto = os.launch("photo", "evidence")
	ph.sliders.bright[0].value = 3.6; ph.sliders.contrast[0].value = 1.2
	ph._zoom(2.6, Vector2(ph.view.size.x * 0.66, ph.view.size.y * 0.5)); await w(0.2); await shot("25_evidence")
	for u in DWeb.P:
		if DWeb.P[u].has("form") and DWeb.P[u].form.flag == "evidence": b = await web(u); await form(b, "C-19")
	fl("evidence")
	await w(2.5); await chats_done()
	for u in DWeb.P: # все страницы открываются
		if Game.has(DWeb.P[u].get("need", "")): await web(u)
	await case_done()
	# ночь 3
	os = main.os
	var rad: AppRadio = os.launch("radio")
	rad.tune(97.7)
	await w(0.6); fl("radio977"); await shot("30_radio")
	var cph: AppCipher = os.launch("cipher"); cph.set_mode("morse"); await w(0.1); await shot("31_morse")
	os.wins.radio.close(); os.wins.cipher.close()
	await dial("5550162"); await shot("32_phone"); await dial("1991"); await w(0.3); fl("walt")
	var au: AppAudio = os.launch("audio", "memo_1109")
	ck("заметка грязная", au.file() == "memo_1109_raw")
	os.launch("signal", "memo"); await w(0.2); await shot("33_signal")
	await solve_tuner(); fl("memo")
	await until(func(): return "m_line" in Game.mails, "линия")
	au.open("line2"); au.set_spec(true); await w(0.2); await shot("34_dtmf")
	await dial("5550148"); await dial("317"); await dial("1961"); await w(0.3); fl("voicemail")
	await until(func(): return Game.chats.has("heron"), "цапля")
	await dial("5550131"); fl("l_irene")
	for n in DMisc.PHONE:
		if n.is_valid_int() and Game.has(DMisc.PHONE[n].get("need", "")): await dial(n); os.apps.phone.hang()
	await chats_done(); await case_done()
	# ночь 4: выходим в меню, загружаем сохранение с диска и продолжаем
	var before := [Game.flags.size(), Game.mails.size(), Game.chats.size()]
	await main.to_menu()
	Game.flags = {}; Game.mails = []; Game.chats = {}; Game.night = 0
	Game.load_game()
	ck("сохранение цело", Game.night == 4 and Game.flags.size() == before[0] and Game.mails.size() >= before[1] and Game.chats.size() == before[2])
	main.show_menu(); await w(0.2); await shot("39_continue")
	main.sit(Game.night)
	await until(func(): return main.os != null, "продолжение"); await w(0.5)
	os = main.os
	os.launch("photo", "kodiak"); await w(0.2); await shot("40_kodiak")
	fl("kodiak_seen")
	for u in DWeb.P:
		if DWeb.P[u].get("flag", "") == "fleet": await web(u)
	await dial("9075550170"); fl("real_eli")
	await until(func(): return "m_eli2" in Game.mails, "илай2")
	os.launch("mail", "m_eli2"); await w(0.1); await shot("41_mail_choice")
	var tr: AppTerminal = os.launch("term")
	tr.submit("help"); tr.submit("ыскт"); tr.submit("ццц"); tr.submit("whois 10.4.0.50"); fl("whois")
	tr.submit("scan"); tr.submit("connect 10.4.0.50"); tr.submit("0000"); ck("пароль шлюза", not Game.has("optika_pass"))
	tr.submit("connect 10.4.0.50"); await w(0.1); await shot("42_term"); tr.submit("5117"); fl("optika_pass")
	await w(0.2); await shot("43_route")
	await solve_route(); await w(0.5); fl("optika")
	tr.submit("ls")
	for x in DMisc.HOSTS.halcyon.files: tr.submit("cat " + x)
	fl("report"); fl("l_ben")
	await w(1.0); await chats_done(); await case_done()
	# ночь 5
	os = main.os
	for k in DFiles.F:
		if DFiles.F[k].t == "enc" and DFiles.F[k].flag == "salieri":
			var c2: AppCipher = os.launch("cipher", k); c2.set_mode("key"); c2.word.text = "Сальери"; c2.update()
	fl("salieri")
	tr = os.launch("term"); tr.submit("connect 10.4.0.99"); await w(0.1)
	var lk: AppGames.Lock = os.apps.lock
	lk.try_code("1123"); ck("плохой код не тратит", lk.used == 0)
	lk.try_code("1234"); await shot("50_lock"); lk.try_code(lk.code); await w(0.4); fl("arhiv")
	for x in DMisc.HOSTS.archive.files: tr.submit("cat " + x)
	await w(0.2)
	au = os.launch("audio", "tone"); au.set_spec(true); fl("tone_seen"); await w(0.1); await shot("51_tone")
	var mp: AppMap = os.launch("map")
	var sb := mp.find_children("*", "SpinBox", true, false)
	for i in 3: sb[i].value = [119, 216, 69][i]
	mp.mark = Vector2(560, 400); mp.area.queue_redraw(); await w(0.1); await shot("52_map"); mp.check(); fl("map")
	var cm: AppCams = os.launch("cams"); await w(0.1); await shot("53_cams"); cm.check(); ck("камеры неверно", not Game.has("cams"))
	cm.order = [0, 1, 2, 3]; cm.check(); fl("cams")
	await hear("last_show")
	await w(1.2); await chats_done(); await case_done()
	# ночь 6
	os = main.os
	await dial("5550193"); fl("weather")
	au = os.launch("audio"); au.record(); await w(0.4); fl("hum"); au.set_spec(true); await w(0.1); await shot("60_hum")
	tr = os.launch("term"); tr.submit("mount owl"); tr.submit("0619"); fl("owl")
	for i in 12:
		if not os.apps.has("defense"): await chats_done()
	await until(func(): return os.apps.has("defense"), "защита")
	var df: AppGames.Defense = os.apps.defense
	df.start(); Game.speed = 4.0; await w(2.2); await shot("61_defense")
	while df.running:
		for p in df.procs.duplicate():
			if p.bad: df.kill(p)
		await get_tree().process_frame
	Game.speed = 30.0
	fl("defended"); await w(0.5); await chats_done()
	for k in DFiles.F:
		if Game.has(DFiles.F[k].get("need", "")) and DFiles.F[k].t in ["txt", "photo", "audio"]:
			os.open_file(k)
			if DFiles.F[k].t == "audio": await hear(DFiles.F[k].id)
	for k in DFiles.F: 
		if DFiles.F[k].has("lock") and not Game.has("open:" + k):
			ck("папка " + k, os.launch("files").unlock(k, DFiles.F[k].lock if DFiles.F[k].lock is String else DFiles.F[k].lock[0]))
	for k in DFiles.F:
		if DFiles.F[k].get("flag", "") in ["ledger", "l_grace", "l_dale", "l_peter"]: os.open_file(k)
	await w(1.0); await chats_done()
	for u in DWeb.P:
		if Game.has(DWeb.P[u].get("need", "")): await web(u)
	await case_done()
	# ночь 7
	os = main.os
	await w(1.0); await chats_done()
	print("ночь 7, цели: ", Game.leads_left().map(func(l): return l[0]), " фонари: ", Game.lanterns(), " нет: ", DMisc.LANTERNS.filter(func(l): return not Game.has(l[0])).map(func(l): return l[0]))
	tr = os.launch("term"); tr.submit("scan"); tr.submit("connect 10.4.0.66"); tr.submit("0412"); await w(0.1); await shot("70_route2")
	await solve_route(); await w(0.5); fl("cannery")
	tr.submit("broadcast"); await w(0.1); await solve_tuner(); fl("onair")
	await until(func(): return "m_choice" in Game.mails, "выбор")
	close_all(); os.launch("mail", "m_choice"); await w(0.4)
	(os.apps.mail.body.get_parent() as ScrollContainer).scroll_vertical = 2000
	await shot("71_choice")
	for id in ["air", "law", "deal", "owl"]:
		main.ending(id)
		await w(0.6)
		await until(func(): return main.stage.find_children("*", "Button", true, false).size() >= 3, "концовка " + id)
		await w(1.4 if id != "owl" else 2.5)
		await shot("8_end_" + id)
	main.credits(); await w(1.5); await shot("8_credits")
	main.show_menu(); await w(0.2); await shot("90_menu")
	print("ИТОГ: проверок ок %d, провалов %d" % [n_ok, fails])
	get_tree().quit()
