class_name AppChat extends App
var channel := ""
var contacts: VBoxContainer
var log_box: VBoxContainer
var opts: VBoxContainer
var typing: Label
var sc: ScrollContainer
var t := 0.0

func setup() -> void:
	var h := UI.row(10)
	h.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(h)
	contacts = UI.col(6)
	var cp := UI.panel(UI.bevel(UI.FACE.darkened(0.12), false, 6))
	cp.custom_minimum_size.x = 170
	cp.add_child(contacts)
	h.add_child(cp)
	var v := UI.col(8)
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(v)
	var lp := UI.panel(UI.bevel(UI.PAPER, false, 12))
	lp.size_flags_vertical = SIZE_EXPAND_FILL
	log_box = UI.col(8)
	sc = UI.scroll(log_box)
	lp.add_child(sc)
	v.add_child(lp)
	typing = UI.label(" ", 14, UI.DARK)
	v.add_child(typing)
	opts = UI.col(6)
	v.add_child(opts)
	Game.chat_changed.connect(func(ch, _i):
		if channel == "":
			channel = ch
		refresh())
	refresh()

func shown() -> void:
	refresh()

func open(arg: Variant) -> void:
	if arg is String and Game.chats.has(arg):
		channel = arg
		refresh()

func refresh() -> void:
	UI.clear(contacts)
	if channel == "" and not Game.chats.is_empty():
		channel = Game.chats.keys()[0]
	if win and win.visible and Game.chats.has(channel):
		Game.chats[channel].unread = 0
	for ch in Game.chats:
		var n := int(Game.chats[ch].unread)
		var b := UI.button(DChat.WHO[ch][0] + (" (%d)" % n if n else ""), func():
			channel = ch
			refresh())
		b.icon = UI.icon(DChat.WHO[ch][1])
		b.add_theme_constant_override("icon_max_width", 32)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if ch == channel:
			b.add_theme_stylebox_override("normal", UI.bevel(UI.PAPER, false, 6))
		elif n:
			b.add_theme_stylebox_override("normal", UI.bevel(UI.AMBER.lightened(0.15), true, 6))
		contacts.add_child(b)
	UI.clear(log_box)
	UI.clear(opts)
	if not Game.chats.has(channel):
		log_box.add_child(UI.wrap("Никого в сети."))
		return
	for m in Game.chats[channel].log:
		var me: bool = m[0] == "me"
		var r := UI.row(8)
		var pc := UI.panel(UI.box(Color("cfe0dc") if me else Color("ffffff"), Color(0, 0, 0, 0.25), 1, 9))
		var l := UI.label(m[1], 16)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = clampf(UI.sans.get_string_size(m[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 6, 20, 420)
		pc.add_child(l)
		if me:
			r.alignment = BoxContainer.ALIGNMENT_END
		else:
			var av := UI.pic(UI.icon(DChat.WHO[m[0]][1]), Vector2(36, 36))
			av.size_flags_vertical = SIZE_SHRINK_BEGIN
			r.add_child(av)
		r.add_child(pc)
		log_box.add_child(r)
	var c := Game.choices(channel)
	for i in c.size():
		var b := UI.button(c[i][0], func():
			Game.choose(channel, i)
			refresh())
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		opts.add_child(b)
	os.refresh_badges()
	_bottom.call_deferred()

func _bottom() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	sc.scroll_vertical = 1000000

func _process(d: float) -> void:
	t += d
	typing.text = "%s печатает%s" % [DChat.WHO[channel][0], ".".repeat(int(t * 3) % 4)] if channel != "" and Game.typing(channel) else " "
