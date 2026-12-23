class_name AppFiles extends App
var path := ""
var grid: HFlowContainer
var where: Label
var foot: VBoxContainer

func setup() -> void:
	var h := UI.row(6)
	add_child(h)
	h.add_child(UI.button("Вверх", func(): cd(path.get_base_dir() if "/" in path else "")))
	where = UI.label("", 16, UI.INK, UI.mono)
	h.add_child(where)
	var p := UI.panel(UI.bevel(UI.PAPER, false, 14))
	p.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(p)
	grid = HFlowContainer.new()
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	p.add_child(UI.scroll(grid))
	foot = UI.col(6)
	add_child(foot)
	Game.flag_set.connect(func(_f): cd(path, false))
	cd("")

func open(arg: Variant) -> void:
	if arg is String:
		cd(arg)

func cd(p: String, wipe := true) -> void:
	path = p
	where.text = "Диск Норы:/" + p
	UI.clear(grid)
	if wipe:
		UI.clear(foot)
	for k in DFiles.F:
		var f: Dictionary = DFiles.F[k]
		if (k.get_base_dir() if "/" in k else "") != p or not Game.has(f.get("need", "")):
			continue
		var locked: bool = f.has("lock") and not Game.has("open:" + k)
		var ic: String = "lock" if locked else ("trash" if k == "Корзина" else {"folder": "folder", "txt": "txt", "photo": "photo", "audio": "audio", "enc": "enc", "restore": "restore"}[f.t])
		grid.add_child(os.icon_button(k.get_file(), ic, _open.bind(k), UI.INK))
	if grid.get_child_count() == 0:
		grid.add_child(UI.label("Пусто."))

func _open(k: String) -> void:
	var f: Dictionary = DFiles.F[k]
	Sfx.hdd()
	if f.t != "folder":
		os.open_file(k)
	elif f.has("lock") and not Game.has("open:" + k):
		_ask(k, f)
	else:
		cd(k)

func _ask(k: String, f: Dictionary) -> void:
	UI.clear(foot)
	var h := UI.row(8)
	foot.add_child(h)
	h.add_child(UI.label("«%s» заперта. Пароль:" % k))
	var e := LineEdit.new()
	e.custom_minimum_size.x = 220
	h.add_child(e)
	var msg := UI.wrap(f.hint, 14, UI.DARK.darkened(0.2))
	var sub := func(_t = ""):
		if unlock(k, e.text):
			cd(k)
		else:
			msg.text = "Не подошло. " + f.hint
			msg.add_theme_color_override("font_color", UI.RED.darkened(0.2))
	e.text_submitted.connect(sub)
	h.add_child(UI.button("Открыть", sub))
	foot.add_child(msg)
	e.grab_focus.call_deferred()

func unlock(k: String, s: String) -> bool:
	var f: Dictionary = DFiles.F[k]
	if not Game.matches(s, f.lock):
		Sfx.play("err")
		return false
	Sfx.play("ok")
	Game.set_flag("open:" + k)
	Game.set_flag(f.get("flag", ""))
	return true
