class_name AppCipher extends App
const MORSE := {"А A": ".-", "Б B": "-...", "Ц C": "-.-.", "Д D": "-..", "Е E": ".", "Ф F": "..-.", "Г G": "--.", "Х H": "....", "И I": "..", "Й J": ".---", "К K": "-.-", "Л L": ".-..", "М M": "--", "Н N": "-.", "О O": "---", "П P": ".--.", "Щ Q": "--.-", "Р R": ".-.", "С S": "...", "Т T": "-", "У U": "..-", "Ж V": "...-", "В W": ".--", "Ь X": "-..-", "Ы Y": "-.--", "З Z": "--..", "1": ".----", "2": "..---", "3": "...--", "4": "....-", "5": ".....", "6": "-....", "7": "--...", "8": "---..", "9": "----.", "0": "-----"}
var path := ""
var cipher := ""
var mode := "shift"
var state: Label
var outl: Label
var slider: HSlider
var word: LineEdit
var rows := {}
var tabs := {}

func setup() -> void:
	var h := UI.row(6)
	add_child(h)
	for m in [["shift", "Сдвиг"], ["key", "Ключевое слово"], ["morse", "Таблица Морзе"]]:
		tabs[m[0]] = UI.button(m[1], set_mode.bind(m[0]))
		h.add_child(tabs[m[0]])
	state = UI.wrap("Открой зашифрованный файл (.enc) в «Файлах».", 15)
	add_child(state)
	slider = HSlider.new()
	slider.max_value = 32
	slider.custom_minimum_size.y = 30
	slider.value_changed.connect(func(_v):
		Sfx.play("tick", -8)
		update())
	rows["shift"] = slider
	add_child(slider)
	word = LineEdit.new()
	word.placeholder_text = "Ключевое слово, русскими буквами"
	word.text_changed.connect(func(_t): update())
	rows["key"] = word
	add_child(word)
	var p := UI.panel(UI.bevel(UI.NIGHT, false, 14))
	p.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(p)
	outl = UI.wrap("", 17, UI.TEXT, UI.mono)
	var sc := UI.scroll(outl)
	p.add_child(sc)
	var g := GridContainer.new()
	g.columns = 6
	g.add_theme_constant_override("h_separation", 26)
	g.add_theme_constant_override("v_separation", 6)
	for k in MORSE:
		g.add_child(UI.label("%s  %s" % [k, MORSE[k].replace(".", "•").replace("-", "—")], 18, UI.TEXT, UI.mono))
	var gs := UI.scroll(g)
	p.add_child(gs)
	rows["morse"] = gs
	rows["text"] = sc
	set_mode("shift")

func set_mode(m: String) -> void:
	mode = m
	for k in ["shift", "key", "morse"]:
		rows[k].visible = k == m
		tabs[k].add_theme_stylebox_override("normal", UI.bevel(UI.AMBER if k == m else UI.FACE, k != m, 7))
	rows.text.visible = m != "morse"
	update()

func open(arg: Variant) -> void:
	if arg is String and DFiles.F.has(arg):
		path = arg
		var f: Dictionary = DFiles.F[path]
		var keys: Array = [int(f.key)] if f.mode == "shift" else Game.word_keys(f.key)
		cipher = Game.shift(f.text, keys, 1)
		slider.value = 0
		word.text = ""
		set_mode("shift")
		win.title_label.text = "Дешифратор: " + path.get_file()

func update() -> void:
	if mode == "morse":
		state.text = "Точка короткая, тире длинное. Код не зависит от языка, латинская и русская буква стоят рядом."
		return
	if path == "":
		return
	var f: Dictionary = DFiles.F[path]
	var ks: Array = [int(slider.value)] if mode == "shift" else Game.word_keys(word.text)
	outl.text = Game.shift(cipher, ks, -1)
	var ok: bool = mode == f.mode and outl.text == f.text
	state.text = ("Сдвиг: %d. " % int(slider.value) if mode == "shift" else "") + ("Текст читается." if ok else ("Двигай ползунок, пока текст не станет понятным." if mode == "shift" else "Каждая буква слова задаёт свой сдвиг, и так по кругу."))
	outl.add_theme_color_override("font_color", UI.GREEN if ok else UI.TEXT)
	if ok and not Game.has(f.flag):
		Sfx.play("ok")
		Game.set_flag(f.flag)
