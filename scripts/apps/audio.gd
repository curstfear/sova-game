class_name AppAudio extends App
# «Плёнка»: волна, спектр, скорость, субтитры, запись шума
const NAMES := {"nora": "Нора", "ben": "Бен", "ray": "Мужской голос"}
const FMAX := {"line2": 2000.0, "tone": 7000.0, "hum": 7000.0, "grace": 5000.0}
var id := ""
var player: AudioStreamPlayer
var track: TextureRect
var track_box: Control
var sub: Label
var who: Label
var time: Label
var title: Label
var spec := false
var freq: Label
var table: PanelContainer
var clean_btn: Button
var rec_btn: Button
var subs: Dictionary
var play_btn: Button
var length := 1.0

func setup() -> void:
	subs = JSON.parse_string(FileAccess.get_file_as_string("res://audio/subs.json"))
	player = AudioStreamPlayer.new()
	player.bus = "Sfx"
	add_child(player)
	title = UI.label("Плёнка не вставлена. Открой запись в «Файлах» или в письме.", 17, UI.INK, UI.weight(UI.sans, 700))
	add_child(title)
	var p := UI.panel(UI.bevel(UI.NIGHT, false, 6))
	add_child(p)
	track_box = Control.new()
	track_box.custom_minimum_size = Vector2(840, 200)
	track_box.clip_contents = true
	p.add_child(track_box)
	track = TextureRect.new()
	track.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	track.set_anchors_preset(PRESET_FULL_RECT)
	track.mouse_filter = MOUSE_FILTER_IGNORE
	track_box.add_child(track)
	var over := Control.new()
	over.set_anchors_preset(PRESET_FULL_RECT)
	over.mouse_filter = MOUSE_FILTER_IGNORE
	over.draw.connect(func():
		var x: float = player.get_playback_position() / length * over.size.x if id != "" else 0.0
		over.draw_line(Vector2(x, 0), Vector2(x, over.size.y), UI.RED, 2)
		if spec and id != "":
			var m := over.get_local_mouse_position()
			if Rect2(Vector2.ZERO, over.size).has_point(m):
				over.draw_line(Vector2(0, m.y), Vector2(over.size.x, m.y), Color(1, 1, 1, 0.45), 1))
	track_box.add_child(over)
	track_box.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and id != "":
			_seek(e.position.x / track_box.size.x * length))
	var h := UI.row(8)
	add_child(h)
	play_btn = UI.button("► Играть", toggle)
	play_btn.custom_minimum_size.x = 120
	h.add_child(play_btn)
	h.add_child(UI.button("■", stop))
	h.add_child(UI.button("Волна / спектр", func(): set_spec(not spec), "signal"))
	h.add_child(UI.label("Скорость", 14))
	var sp := HSlider.new()
	sp.min_value = 0.5
	sp.max_value = 1.6
	sp.step = 0.1
	sp.value = 1.0
	sp.custom_minimum_size = Vector2(120, 26)
	sp.value_changed.connect(func(x): player.pitch_scale = x)
	h.add_child(sp)
	time = UI.label("0:00", 15, UI.INK, UI.mono)
	h.add_child(time)
	freq = UI.label("", 15, UI.TEAL, UI.bold)
	h.add_child(freq)
	var sp2 := Control.new()
	sp2.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(sp2)
	clean_btn = UI.button("Очистить", func(): os.launch("signal", "memo"), "signal")
	clean_btn.hide()
	h.add_child(clean_btn)
	rec_btn = UI.button("● Записать", record)
	rec_btn.tooltip_text = "Записать то, что слышно вокруг микрофона"
	h.add_child(rec_btn)
	var sbp := UI.panel(UI.bevel(UI.PAPER, false, 14))
	sbp.size_flags_vertical = SIZE_EXPAND_FILL
	var sv := UI.col(4)
	sbp.add_child(sv)
	who = UI.label("", 15, UI.TEAL, UI.weight(UI.sans, 700))
	sv.add_child(who)
	sub = UI.wrap("", 20)
	sv.add_child(sub)
	add_child(sbp)
	table = UI.panel(UI.bevel(UI.PAPER, false, 8))
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 26)
	for c in ["Гц", "1209", "1336", "1477", "697", "1", "2", "3", "770", "4", "5", "6", "852", "7", "8", "9", "941", "*", "0", "#"]:
		g.add_child(UI.label(c, 16, UI.INK if c.length() < 3 else UI.TEAL, UI.bold))
	table.add_child(g)
	table.hide()
	add_child(table)

func open(arg: Variant) -> void:
	if not (arg is String and DFiles.TAPES.has(arg)):
		return
	id = arg
	Sfx.play("tape")
	var f := id
	if id == "memo_1109" and not Game.has("memo"):
		f = "memo_1109_raw"
	player.stream = load("res://audio/%s.ogg" % f)
	length = player.stream.get_length()
	title.text = DFiles.TAPES[id].title
	clean_btn.visible = f.ends_with("raw")
	table.visible = DFiles.TAPES[id].has("dtmf")
	who.text = ""
	sub.text = "Сплошные помехи. Слов не разобрать." if f.ends_with("raw") else ""
	set_spec(spec)
	_seek(0)
	stop()

func file() -> String:
	return "memo_1109_raw" if id == "memo_1109" and not Game.has("memo") else id

func set_spec(on: bool) -> void:
	spec = on
	if id == "":
		return
	track.texture = load("res://img/%s_%s.png" % ["spec" if on else "wave", file()])
	if on:
		Game.set_flag(DFiles.TAPES[id].get("spec_flag", ""))

func toggle() -> void:
	if id == "":
		return
	if player.playing and not player.stream_paused:
		player.stream_paused = true
	elif player.stream_paused:
		player.stream_paused = false
	else:
		Sfx.play("tape")
		os.quiet(true)
		player.play()

func _seek(t: float) -> void:
	if not player.playing:
		player.play()
	player.seek(clampf(t, 0, length - 0.05))

func stop() -> void:
	player.stop()
	os.quiet(false)

func hidden() -> void:
	stop()

func record() -> void:
	rec_btn.disabled = true
	rec_btn.text = "● Пишу…"
	stop()
	await get_tree().create_timer(3.0 / Game.speed).timeout
	rec_btn.disabled = false
	rec_btn.text = "● Записать"
	Game.set_flag("hum")
	open("hum")
	sub.text = "Записан только шум вентилятора. Ровный, но не совсем."

func _process(_d: float) -> void:
	if id == "" or not is_visible_in_tree():
		return
	track_box.get_child(1).queue_redraw()
	var t := player.get_playback_position()
	play_btn.text = "❚❚ Пауза" if player.playing and not player.stream_paused else "► Играть"
	time.text = "%d:%02d / %d:%02d" % [int(t) / 60, int(t) % 60, int(length) / 60, int(length) % 60]
	freq.text = ""
	if spec:
		var m := track_box.get_local_mouse_position()
		if Rect2(Vector2.ZERO, track_box.size).has_point(m):
			freq.text = "%d Гц" % int((1.0 - m.y / track_box.size.y) * FMAX.get(id, 6000.0))
	if player.playing and subs.has(file()):
		who.text = ""
		sub.text = ""
		for s in subs[file()]:
			if t >= s[0] and t <= s[1] + 0.4:
				who.text = NAMES.get(s[2], s[2])
				sub.text = s[3]
	if player.playing and t > length * 0.9 and file() == id:
		Game.set_flag(DFiles.TAPES[id].get("flag", ""))
