extends Control
# Комната, монитор и экран. Система живёт в SubViewport, а шейдер делает из неё старый кинескоп.
const RECT := Rect2(56, 31, 1488, 814)
const CURVE := Vector2(0.028, 0.034)
var svp: SubViewport
var screen: TextureRect
var mat: ShaderMaterial
var bezel: TextureRect
var stage: Control # меню, переходы, концовки
var os: Desktop
var layer: Control # содержимое экрана, если это не рабочий стол
var cursor: Sprite2D
var glitch_v := 0.0
var t := 0.0
var mouse := Vector2(700, 400)
var on_screen := false
var login_edit: LineEdit
var login_msg: Label
var tries := 0
var overlay_items: Control
var skip := false

const SHADER := """shader_type canvas_item;
uniform float strength = 0.7; uniform float glitch = 0.0; uniform float power = 1.0; uniform float time_s = 0.0;
uniform vec2 curve = vec2(0.028, 0.034); uniform vec2 res = vec2(1488.0, 814.0);
float h(vec2 p){ return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment(){
	vec2 p = UV * 2.0 - 1.0;
	p *= 1.0 + curve * (p.yx * p.yx);
	p.y /= max(0.004, smoothstep(0.0, 0.55, power));
	p.x /= max(0.004, smoothstep(0.35, 1.0, power) * 0.995 + 0.005);
	vec2 uv = p * 0.5 + 0.5;
	vec2 edge = smoothstep(vec2(0.0), vec2(0.0035), uv) * smoothstep(vec2(0.0), vec2(0.0035), 1.0 - uv);
	float inside = edge.x * edge.y;
	float band = step(0.82, h(vec2(floor(uv.y * 34.0), floor(time_s * 14.0))));
	uv.x += glitch * band * (h(vec2(floor(uv.y * 90.0), floor(time_s * 20.0))) - 0.5) * 0.16;
	uv.y = mix(uv.y, fract(uv.y + 0.06 * sin(time_s * 9.0)), step(0.75, glitch) * 0.5);
	vec2 px = 1.0 / res;
	float ca = (0.35 + 1.5 * dot(p, p) * 0.35) * strength + glitch * 7.0;
	vec3 c;
	c.r = texture(TEXTURE, uv + vec2(px.x * ca, 0.0)).r;
	c.g = texture(TEXTURE, uv).g;
	c.b = texture(TEXTURE, uv - vec2(px.x * ca, 0.0)).b;
	vec3 b = vec3(0.0);
	for (int i = 0; i < 8; i++){
		float a = float(i) * 0.7854;
		b += texture(TEXTURE, uv + vec2(cos(a), sin(a)) * px * 5.0).rgb + texture(TEXTURE, uv + vec2(cos(a + 0.4), sin(a + 0.4)) * px * 12.0).rgb * 0.6;
	}
	b /= 12.8;
	c = mix(c, max(c, b * 1.05), 0.22 * strength);
	c += b * b * 0.10 * strength;
	float line = 0.5 + 0.5 * cos(uv.y * res.y * 3.14159);
	c *= 1.0 - 0.15 * strength * line;
	float m = mod(floor(FRAGCOORD.x), 3.0);
	c *= mix(vec3(1.0), vec3(m == 0.0 ? 1.09 : 0.965, m == 1.0 ? 1.09 : 0.965, m == 2.0 ? 1.09 : 0.965), strength * 0.6);
	c *= 1.0 + 0.012 * strength * sin(time_s * 50.0) + 0.02 * strength * sin(uv.y * 5.0 - time_s * 1.4);
	c += (h(uv * res + time_s) - 0.5) * (0.035 * strength + glitch * 0.25);
	c *= 1.0 - 0.42 * strength * pow(clamp(dot(p * vec2(0.82, 0.9), p * vec2(0.82, 0.9)) * 0.62, 0.0, 1.0), 2.0);
	c += vec3(0.75, 0.9, 1.0) * 0.022 * smoothstep(0.5, 0.0, abs(p.x * 0.8 + p.y * 0.7 + 0.95)) * strength;
	c = mix(c, vec3(0.85, 1.0, 0.97), (1.0 - smoothstep(0.2, 0.9, power)) * inside);
	COLOR = vec4(c * inside, 1.0);
}"""

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color("030506")
	bg.set_anchors_preset(PRESET_FULL_RECT)
	add_child(bg)
	svp = SubViewport.new()
	svp.size_2d_override = Vector2i(RECT.size)
	svp.size_2d_override_stretch = true
	svp.gui_embed_subwindows = true
	svp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	svp.handle_input_locally = false
	add_child(svp)
	var base := ColorRect.new()
	base.color = Color("050809")
	base.set_anchors_preset(PRESET_FULL_RECT)
	base.mouse_filter = MOUSE_FILTER_IGNORE
	svp.add_child(base)
	var cl := CanvasLayer.new()
	cl.layer = 2000 # выше всплывающих списков
	svp.add_child(cl)
	cursor = Sprite2D.new()
	cursor.centered = false
	cursor.texture = UI.icon("cur_arrow")
	cursor.scale = Vector2(0.27, 0.27)
	cl.add_child(cursor)
	screen = TextureRect.new()
	screen.texture = svp.get_texture()
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.position = RECT.position
	screen.size = RECT.size
	screen.mouse_filter = MOUSE_FILTER_IGNORE
	mat = ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = SHADER
	mat.set_shader_parameter("curve", CURVE)
	screen.material = mat
	add_child(screen)
	bezel = TextureRect.new()
	bezel.texture = load("res://img/bezel.png")
	bezel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bezel.set_anchors_preset(PRESET_FULL_RECT)
	bezel.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(bezel)
	overlay_items = Control.new()
	overlay_items.set_anchors_preset(PRESET_FULL_RECT)
	overlay_items.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(overlay_items)
	stage = Control.new()
	stage.set_anchors_preset(PRESET_FULL_RECT)
	stage.theme = UI.make_theme()
	stage.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(stage)
	get_window().size_changed.connect(_resize)
	_resize()
	apply_options()
	if Game.opt.full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	show_menu()

func _resize() -> void:
	var w := Vector2(get_window().size)
	var k := clampf(minf(w.x / 1600.0, w.y / 900.0), 0.5, 2.0)
	svp.size = Vector2i(RECT.size * k)

func apply_options() -> void:
	mat.set_shader_parameter("strength", Game.opt.crt)

func toggle_full() -> void:
	Game.opt.full = DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if Game.opt.full else DisplayServer.WINDOW_MODE_WINDOWED)
	Game.save_game()

func glitch(s: float) -> void:
	glitch_v = maxf(glitch_v, s)
	if s > 0.3:
		Sfx.play("glitch", -8)

func _process(d: float) -> void:
	t += d
	glitch_v = move_toward(glitch_v, 0.0, d * 1.1)
	mat.set_shader_parameter("time_s", fmod(t, 100.0))
	mat.set_shader_parameter("glitch", glitch_v)
	if on_screen:
		cursor.position = mouse
		var c := svp.gui_get_hovered_control()
		var hand := false
		if c:
			hand = c.get_cursor_shape(c.get_local_mouse_position()) == CURSOR_POINTING_HAND
		cursor.texture = UI.icon("cur_hand" if hand else "cur_arrow")

# ---------- ввод: мышь проходит через ту же кривизну, что и картинка
func to_screen(p: Vector2) -> Vector2:
	var q := (p - RECT.position) / RECT.size * 2.0 - Vector2.ONE
	q = Vector2(q.x * (1.0 + CURVE.x * q.y * q.y), q.y * (1.0 + CURVE.y * q.x * q.x))
	return ((q * 0.5 + Vector2(0.5, 0.5)) * RECT.size).clamp(Vector2.ZERO, RECT.size - Vector2.ONE)

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_F11:
			toggle_full()
			get_viewport().set_input_as_handled()
			return
		if on_screen:
			Sfx.key()
	if e is InputEventMouseButton and e.pressed and e.button_index < 3:
		Sfx.play("click", -3)
		skip = true
	if not on_screen:
		return
	var n: InputEvent = e
	if e is InputEventMouse:
		n = e.duplicate()
		var p := to_screen(e.position)
		n.position = p
		n.global_position = p
		if n is InputEventMouseMotion:
			n.relative = p - mouse
		mouse = p
	svp.push_input(n, true)
	get_viewport().set_input_as_handled()

func screen_on(on: bool) -> void:
	on_screen = on
	cursor.visible = on
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if on else Input.MOUSE_MODE_VISIBLE

func _wipe() -> void:
	if os:
		os.queue_free()
		os = null
	if layer:
		layer.queue_free()
		layer = null
	UI.clear(overlay_items)

func wait(s: float) -> void:
	await get_tree().create_timer(s / Game.speed).timeout

# ---------- меню
func show_menu() -> void:
	Game.active = false
	_wipe()
	screen_on(false)
	Sfx.unloop("fan")
	Sfx.loop("rain", -7)
	Sfx.play_song("lowtide", -8)
	UI.clear(stage)
	stage.mouse_filter = MOUSE_FILTER_STOP
	var room := TextureRect.new()
	room.name = "Room"
	room.texture = load("res://img/desk.jpg")
	room.set_anchors_preset(PRESET_FULL_RECT)
	room.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stage.add_child(room)
	var v := UI.col(10)
	v.position = Vector2(90, 90)
	v.name = "Menu"
	stage.add_child(v)
	v.add_child(UI.label("СОВА", 88, UI.AMBER, UI.pixel))
	v.add_child(UI.label("Порт-Халлоран, штат Мэн. Ноябрь 2004.", 20, UI.TEXT))
	var gap := Control.new()
	gap.custom_minimum_size.y = 22
	v.add_child(gap)
	var bs := []
	if Game.night > 0:
		bs.append(["Продолжить: " + DMisc.NIGHTS[Game.night][0].to_lower(), func(): sit(Game.night)])
	bs.append(["Новая игра", func(): _new_game(v)])
	bs.append(["Во весь экран (F11)", toggle_full])
	bs.append(["Выйти", func(): get_tree().quit()])
	for b in bs:
		var bt := UI.button(b[0], b[1])
		bt.custom_minimum_size = Vector2(330, 48)
		bt.size_flags_horizontal = SIZE_SHRINK_BEGIN
		bt.alignment = HORIZONTAL_ALIGNMENT_LEFT
		bt.add_theme_font_size_override("font_size", 19)
		v.add_child(bt)

func _new_game(v: VBoxContainer) -> void:
	if Game.night > 0 and not v.has_meta("sure"):
		v.set_meta("sure", true)
		v.add_child(UI.label("Старое сохранение сотрётся. Нажми «Новая игра» ещё раз.", 17, UI.AMBER))
		return
	Game.reset()
	sit(1)

# Камера «садится» за монитор
func sit(n: int) -> void:
	var room: Control = stage.get_node("Room")
	stage.get_node("Menu").queue_free()
	Sfx.play_song("")
	room.pivot_offset = Vector2(726, 462)
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(room, "scale", Vector2(5.2, 5.2), 2.2 / Game.speed)
	tw.tween_property(room, "position", Vector2(74, -20), 2.2 / Game.speed)
	tw.tween_property(room, "modulate:a", 0.0, 0.5 / Game.speed).set_delay(1.7 / Game.speed)
	await tw.finished
	UI.clear(stage)
	stage.mouse_filter = MOUSE_FILTER_IGNORE
	boot(n)

func to_menu() -> void:
	Game.save_game()
	await power(false)
	show_menu()

# ---------- включение и выключение
func power(on: bool) -> void:
	Sfx.play("power_on" if on else "power_off")
	if on:
		Sfx.loop("fan", -13, "Ambient", 2.0)
	else:
		Sfx.unloop("fan", 0.8)
		Sfx.play_song("")
	mat.set_shader_parameter("power", 0.0 if on else 1.0)
	var tw := create_tween()
	tw.tween_method(func(x): mat.set_shader_parameter("power", x), 0.0 if on else 1.0, 1.0 if on else 0.0, (0.7 if on else 0.45) / Game.speed)
	await tw.finished

func boot(n: int) -> void:
	_wipe()
	screen_on(true)
	cursor.hide()
	Sfx.loop("rain", -20 if n < 6 else -8)
	layer = Control.new()
	layer.set_anchors_preset(PRESET_FULL_RECT)
	svp.add_child(layer)
	var l := UI.label("", 20, Color("b9c9c2"), UI.mono)
	l.position = Vector2(50, 40)
	layer.add_child(l)
	await power(true)
	Sfx.play("beep")
	skip = false
	for s in ["NIGHTOWL BIOS 4.1   (c) 1997 Port Halloran Computing", "", "Память: 262144 КБ  OK", "Клавиатура ............ есть", "Мышь .................. есть", "Кот ................... не обнаружен", "", "Диск C: 20 ГБ", "Диск OWL: нет ответа", "", "Дата: " + DMisc.NIGHTS[n][2], "Время последнего выключения: 14.11.2003 03:47" if n == 1 else "Время последнего выключения: вчера, под утро", "", "Загрузка…"]:
		l.text += s + "\n"
		if s != "" and not skip:
			if randf() < 0.45:
				Sfx.hdd()
			await wait(randf_range(0.12, 0.34))
	await wait(0.5 if skip else 1.0)
	cursor.show()
	if n == 1 and not Game.has("login"):
		show_login()
	else:
		start_night(n)

# ---------- вход
func show_login() -> void:
	UI.clear(layer)
	layer.theme = UI.make_theme()
	var wall := TextureRect.new()
	wall.texture = load("res://img/wallpaper.jpg")
	wall.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wall.modulate = Color(0.55, 0.6, 0.6)
	wall.set_anchors_preset(PRESET_FULL_RECT)
	layer.add_child(wall)
	var w := OSWindow.new().setup("Вход в систему", "owl", Vector2(484, 250), Vector2(520, 0))
	layer.add_child(w)
	w.set_margin(24)
	var h := UI.row(22)
	w.body.add_child(h)
	var av := UI.pic(UI.icon("av_nora"), Vector2(104, 104))
	av.size_flags_vertical = SIZE_SHRINK_BEGIN
	h.add_child(av)
	var v := UI.col(10)
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(v)
	v.add_child(UI.label("nora", 22, UI.INK, UI.pixel))
	login_edit = LineEdit.new()
	login_edit.placeholder_text = "Пароль"
	login_edit.keep_editing_on_text_submit = true
	login_edit.text_submitted.connect(try_login)
	v.add_child(login_edit)
	v.add_child(UI.button("Войти", func(): try_login(login_edit.text)))
	login_msg = UI.wrap("Подсказка: кот и год", 15)
	login_msg.custom_minimum_size = Vector2(300, 66)
	v.add_child(login_msg)
	login_edit.grab_focus.call_deferred()
	# записка и фотография, приклеенные к рамке монитора
	var note := UI.panel(UI.box(Color("f0d264"), Color.TRANSPARENT, 0, 16))
	(note.get_theme_stylebox("panel") as StyleBoxFlat).shadow_color = Color(0, 0, 0, 0.45)
	(note.get_theme_stylebox("panel") as StyleBoxFlat).shadow_size = 10
	note.position = Vector2(1236, 610)
	note.rotation_degrees = -4
	note.add_child(UI.label("Чтобы не забыть:\nимя кота (англ.)\n+ год, две цифры.\nБез пробела!", 32, Color("2b2a55"), UI.hand))
	overlay_items.add_child(note)
	var ph := UI.panel(UI.box(Color("f3efe4"), Color.TRANSPARENT, 0, 12))
	(ph.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_bottom = 40
	(ph.get_theme_stylebox("panel") as StyleBoxFlat).shadow_color = Color(0, 0, 0, 0.45)
	(ph.get_theme_stylebox("panel") as StyleBoxFlat).shadow_size = 10
	ph.position = Vector2(26, 40)
	ph.rotation_degrees = 4
	ph.add_child(UI.pic(load("res://img/bowl.jpg"), Vector2(400, 300)))
	overlay_items.add_child(ph)
	for x in [ph, note]:
		x.mouse_filter = MOUSE_FILTER_IGNORE

func try_login(s: String) -> void:
	if Game.matches(s, ["biscuit98", "biscuit1998", "бисквит98", "бисквит1998", "biscuit 98"]):
		Sfx.play("ok")
		Game.set_flag("login")
		start_night(1)
		return
	tries += 1
	Sfx.play("err")
	login_edit.clear()
	login_msg.text = "Не подошёл. Имя написано на миске, год в углу фотографии." if tries < 3 else "Не подошёл. На миске BISCUIT, на снимке '98. Вместе: biscuit98"

func start_night(n: int) -> void:
	_wipe()
	os = Desktop.new()
	os.root = self
	Game.night = n
	svp.add_child(os)
	os.set_deferred("size", RECT.size)
	Game.start_night(n)
	Sfx.play_song(["", "harbor", "lowtide", "static88", "harbor", "room6", "lowtide", "room6"][n], -12)

# ---------- между ночами
func end_night() -> void:
	var n := Game.night
	Game.active = false
	await power(false)
	_wipe()
	screen_on(false)
	Sfx.loop("rain", -9)
	Sfx.play_song("lowtide", -10)
	_story("desk_off", "", [DMisc.NIGHT_END[n]], [["Лечь спать", func():
		Game.night = n + 1
		Game.save_game()
		_card(n + 1)]])

func _card(n: int) -> void:
	UI.clear(stage)
	Sfx.play_song("")
	var c := ColorRect.new()
	c.color = Color("030506")
	c.set_anchors_preset(PRESET_FULL_RECT)
	stage.add_child(c)
	var v := UI.col(26)
	v.set_anchors_preset(PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	stage.add_child(v)
	for x in [[DMisc.NIGHTS[n][0], 18, UI.DIM], [DMisc.NIGHTS[n][1], 46, UI.AMBER], [DMisc.NIGHTS[n][2], 16, UI.DIM]]:
		var l := UI.label(x[0], x[1], x[2], UI.pixel)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	v.modulate.a = 0
	if n >= 6:
		Sfx.play("thunder", -4)
	var tw := create_tween()
	tw.tween_property(v, "modulate:a", 1.0, 1.0 / Game.speed)
	tw.tween_interval(1.8 / Game.speed)
	tw.tween_property(v, "modulate:a", 0.0, 0.7 / Game.speed)
	await tw.finished
	UI.clear(stage)
	stage.mouse_filter = MOUSE_FILTER_IGNORE
	boot(n)

func _story(img: String, title: String, paras: Array, buttons: Array) -> void:
	UI.clear(stage)
	stage.mouse_filter = MOUSE_FILTER_STOP
	var r := TextureRect.new()
	r.texture = load("res://img/%s.jpg" % img)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	r.set_anchors_preset(PRESET_FULL_RECT)
	stage.add_child(r)
	var g := TextureRect.new()
	g.texture = OSWindow.grad(Color(0.01, 0.02, 0.025, 1.0), Color(0.01, 0.02, 0.025, 0.3))
	g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	g.set_anchors_preset(PRESET_FULL_RECT)
	stage.add_child(g)
	var v := UI.col(16)
	v.position = Vector2(110, 70)
	v.size = Vector2(860, 760)
	v.custom_minimum_size.x = 860
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	stage.add_child(v)
	if title != "":
		v.add_child(UI.wrap(title, 38, UI.AMBER, UI.pixel))
	var tw := create_tween()
	r.modulate.a = 0
	tw.tween_property(r, "modulate:a", 1.0, 1.2 / Game.speed)
	for p in paras:
		var l := UI.wrap(p, 21, UI.TEXT)
		l.add_theme_constant_override("line_spacing", 6)
		l.modulate.a = 0
		v.add_child(l)
		tw.tween_property(l, "modulate:a", 1.0, 0.8 / Game.speed)
		tw.tween_interval(p.length() * 0.028 / Game.speed)
	var h := UI.row(12)
	v.add_child(h)
	for b in buttons:
		var bt := UI.button(b[0], b[1])
		bt.custom_minimum_size.y = 46
		h.add_child(bt)

func ending(id: String) -> void:
	Game.active = false
	Game.save_game()
	glitch(1.0)
	await wait(0.6)
	await power(false)
	_wipe()
	screen_on(false)
	var e: Array = DMisc.ENDINGS[id]
	Sfx.unloop("rain", 3.0)
	if id == "deal":
		Sfx.loop("rain", -9)
	Sfx.play_song({"air": "harbor", "law": "dawn", "deal": "room6", "owl": "dawn"}[id], -7)
	var ray: String = "Толливер всю ночь перекапывал лодочный сарай с синей дверью. Там его и взяли." if Game.has("bluffed_ray") else "Толливер стоял у двери твоего дома, когда у соседей во всех окнах зажёгся свет. Он постоял и ушёл. Его взяли на мосту."
	var june: String = "Джун Кастеллано и Карла Манн принесли папку прокурору вместе. «Бикон» вышел с пустой первой полосой, на ней было только семь имён." if Game.has("warned_june") else "Джун отпустили через три недели, без извинений. Первое, что она сделала, это перепечатала всё заново."
	var ps: Array = e[2].map(func(p): return p.replace("{ray}", ray).replace("{june}", june))
	_story(e[1], e[0], ps, [["Вернуться к выбору", func():
		Game.flags.erase("ending")
		stage_clear_boot()], ["В главное меню", show_menu], ["Титры", credits]])

func stage_clear_boot() -> void:
	UI.clear(stage)
	stage.mouse_filter = MOUSE_FILTER_IGNORE
	Sfx.play_song("")
	boot(7)

func credits() -> void:
	_story("memorial", "СОВА", ["Дейл. Розмари. Томми. Айрин. Питер. Грейс. Бен.", "Все люди, места и события выдуманы. Порт-Халлорана на карте нет, мы проверяли.", "Сделано в Godot. Снимки отрендерены в Blender, звук и музыка синтезированы кодом.\nМодель приёмника: Microsoft, CC0. Шрифты IBM Plex, Arimo, Tinos, Caveat, Press Start 2P, Anton: лицензия OFL.", "Если тебе сегодня не спится, позвони кому-нибудь. И не спеши класть трубку."], [["В главное меню", show_menu]])
