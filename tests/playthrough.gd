extends Node
# Автопрохождение: играет от входа до обеих концовок и снимает экран.
var m: Control
var fails := 0
var shots := OS.get_environment("SHOTS")

func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: fails += 1

func shot(n: String) -> void:
	await wait(0.25)
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots + "/" + n + ".png")

func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func click(p: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = p
		e.global_position = p
		get_viewport().push_input(e, true)
	await get_tree().process_frame

func key(uni: int, code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.unicode = uni
		e.keycode = code
		e.pressed = down
		get_viewport().push_input(e, true)
	await get_tree().process_frame

func press(b: Button) -> void:
	await click(b.get_global_rect().get_center())

func _ready() -> void:
	Game.save_path = "user://test_save.json"
	Game.mail_delay = 0.1
	Game.reset()
	m = load("res://main.tscn").instantiate()
	add_child(m)
	await shot("01_login")
	m.try_login("1234")
	check(not Game.has("login"), "неверный пароль не пускает")
	m.try_login("0347")
	check(Game.has("login"), "вход 0347")
	await wait(0.3)
	check("m_start" in Game.mails, "первое письмо пришло")
	await shot("02_toast")
	await press(m.mail_btn)
	check(m.wins["mail"].visible, "почта открывается мышью")
	m.show_mail("m_start")
	await shot("03_mail")
	m.open_window("term")
	var t: Terminal = m.term
	t.submit("connect parkovka")
	check(not t.asking, "скрытый узел недоступен по имени")
	t.submit("ысфт") # scan в русской раскладке
	await wait(0.1)
	for ch in "connect bulkaa":
		await key(ch.unicode_at(0), KEY_NONE)
	await key(0, KEY_BACKSPACE)
	await key(0, KEY_ENTER)
	check(t.host == "bulka", "подключение к пекарне")
	t.submit("ls")
	t.submit("cat menu.txt")
	await shot("04_terminal")
	t.submit("open vera.enc")
	m.slider.value = 7
	await shot("05_cipher_wrong")
	m.slider.value = 19
	check(m.cipher_out.text == Story.CIPHER_PLAIN and Game.has("decoded"), "шифр снят")
	await shot("06_cipher_ok")
	m.open_window("term")
	t.submit("connect 10.4.0.31")
	t.submit("1111")
	check(t.host == "bulka", "неверный пароль парковки")
	t.submit("connect 10.4.0.31")
	t.submit("6438")
	check(t.host == "parkovka", "парковка открыта")
	t.submit("cat zapiska.txt")
	t.submit("cat propusk.log")
	await shot("07_log")
	t.submit("connect optika")
	t.submit("5117")
	check(m.wins["route"].visible and m.route.running, "маршрут запущен")
	await shot("08_route")
	m.route.time_left = 0.01
	await wait(0.3)
	check(not m.route.running, "таймер отключает")
	await shot("09_route_fail")
	for b in m.wins["route"].find_children("*", "Button", true, false):
		if b.text.begins_with("Подключиться"): await press(b)
	check(m.route.running, "повтор маршрута кнопкой")
	var r: RouteGame = m.route
	for p in r.solution:
		var g := 0
		while r.running and r.tiles[p] != r.solution[p] and g < 4:
			await click(r.get_global_position() + RouteGame.OFF + (Vector2(p) + Vector2(0.5, 0.5)) * RouteGame.CELL)
			g += 1
	check(r.is_done(), "маршрут решён кликами")
	await shot("10_route_ok")
	await wait(1.3)
	check(t.host == "optika", "шлюз открыт")
	t.submit("cat dorn.txt")
	t.submit("connect arhiv")
	check(m.wins["lock"].visible, "замок открылся")
	m.lock.try_code("1123")
	check(m.lock.used == 0, "повтор цифр не тратит попытку")
	check(LockGame.score("1234", "1325") == Vector2i(1, 2), "подсчёт кружков")
	m.lock.code = "9075"
	for g in ["1234", "5678", "9570"]: m.lock.try_code(g)
	await shot("11_lock")
	m.lock.try_code("9075")
	await wait(1.3)
	check(t.host == "arhiv", "архив открыт")
	t.submit("cat spisok.txt")
	await wait(0.3)
	check("m_final" in Game.mails, "финальное письмо")
	await shot("12_archive")
	m.open_window("mail")
	m.show_mail("m_final")
	await shot("13_final_mail")
	m.open_window("hints")
	await shot("14_hints")
	m.ending("send")
	await wait(9.2)
	await shot("15_end_send")
	m.show_desktop()
	m.ending("wipe")
	await wait(0.2)
	Game.load_game()
	check(Game.has("spisok") and Game.mails.size() == 5, "сохранение читается")
	m.restart()
	check(not Game.has("login") and Game.mails.is_empty(), "сброс прогресса")
	await wait(0.2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_save.json"))
	print("ПРОВАЛОВ: ", fails)
	get_tree().quit(1 if fails else 0)
