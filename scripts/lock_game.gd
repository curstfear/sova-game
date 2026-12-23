class_name LockGame extends VBoxContainer
# Подбор кода: закрашенный кружок стоит на месте, пустой есть в коде, но не там.
signal solved
const TRIES := 8
var code := ""
var used := 0
var rows: VBoxContainer
var input: LineEdit
var info: Label

func _init() -> void:
	add_theme_constant_override("separation", 10)
	add_child(UI.wrap("Четыре разные цифры. После каждой попытки замок отвечает:\n● цифра на своём месте   ○ цифра есть, но место другое", 15))
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.box(UI.NIGHT, UI.INK, 1, 12))
	p.custom_minimum_size.y = 268
	add_child(p)
	rows = VBoxContainer.new()
	rows.add_theme_constant_override("separation", 4)
	p.add_child(rows)
	var h := HBoxContainer.new()
	add_child(h)
	input = LineEdit.new()
	input.max_length = 4
	input.placeholder_text = "Код"
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input.keep_editing_on_text_submit = true
	input.text_changed.connect(func(_t): Sfx.play("key"))
	input.text_submitted.connect(try_code)
	h.add_child(input)
	h.add_child(UI.button("Проверить", func(): try_code(input.text)))
	info = UI.wrap("", 15)
	add_child(info)

func start() -> void:
	if code == "":
		_new_code()
		info.text = "Попыток: %d" % TRIES
	input.grab_focus()

func _new_code() -> void:
	var d := range(10)
	d.shuffle()
	code = "%d%d%d%d" % [d[0], d[1], d[2], d[3]]
	used = 0
	for c in rows.get_children():
		c.queue_free()

static func score(secret: String, guess: String) -> Vector2i:
	var r := Vector2i.ZERO
	for i in 4:
		if guess[i] == secret[i]:
			r.x += 1
		elif guess[i] in secret:
			r.y += 1
	return r

func try_code(g: String) -> void:
	var uniq := {}
	for ch in g:
		uniq[ch] = true
	if g.length() != 4 or not g.is_valid_int() or uniq.size() != 4 or g[0] in "+-":
		info.text = "Нужны четыре разные цифры, например 1234. Попытка не потрачена."
		Sfx.play("err")
		return
	input.clear()
	used += 1
	var s := score(code, g)
	var marks := "●".repeat(s.x) + "○".repeat(s.y)
	rows.add_child(UI.label("%d.  %s    %s" % [used, g, marks if marks != "" else "ничего"], 18, UI.GREEN if s.x == 4 else UI.PAPER))
	if s.x == 4:
		info.text = "Замок открыт."
		Sfx.play("ok")
		solved.emit()
	elif used >= TRIES:
		var old := code
		_new_code()
		info.text = "Был код %s. Замок сменил его, начинай заново. Попыток: %d" % [old, TRIES]
		Sfx.play("err")
	else:
		info.text = "Осталось попыток: %d" % (TRIES - used)
		Sfx.play("tick")
