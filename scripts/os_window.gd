class_name OSWindow extends PanelContainer
# Перетаскиваемое окно с заголовком.
signal closed
var title_label: Label
var bar: PanelContainer
var body: MarginContainer
var dragging := false

func setup(title: String, pos: Vector2, sz: Vector2) -> OSWindow:
	var st := UI.box(UI.PUTTY, UI.INK, 2, 2)
	st.shadow_color = Color(0, 0, 0, 0.35)
	st.shadow_size = 1
	st.shadow_offset = Vector2(6, 6)
	add_theme_stylebox_override("panel", st)
	position = pos
	custom_minimum_size = sz
	size = sz
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	add_child(v)
	bar = PanelContainer.new()
	bar.mouse_default_cursor_shape = Control.CURSOR_MOVE
	bar.gui_input.connect(_on_bar)
	v.add_child(bar)
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	bar.add_child(h)
	title_label = UI.label(title, 15, UI.INK, UI.bold)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(title_label)
	var x := UI.button("×", close)
	x.focus_mode = Control.FOCUS_NONE
	x.tooltip_text = "Закрыть"
	for s in ["normal", "hover", "pressed"]:
		var b := UI.box(UI.PUTTY_LIGHT if s == "normal" else UI.RED, UI.INK, 1)
		b.content_margin_left = 9
		b.content_margin_right = 9
		x.add_theme_stylebox_override(s, b)
	h.add_child(x)
	body = MarginContainer.new()
	for m in ["left", "right", "top", "bottom"]:
		body.add_theme_constant_override("margin_" + m, 12)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(body)
	set_active(true)
	return self

func set_active(on: bool) -> void:
	var s := UI.box(UI.AMBER if on else Color("aba490"))
	s.content_margin_left = 10
	s.content_margin_right = 4
	s.content_margin_top = 3
	s.content_margin_bottom = 3
	bar.add_theme_stylebox_override("panel", s)

func close() -> void:
	hide()
	closed.emit()

func _on_bar(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		dragging = e.pressed
	elif e is InputEventMouseMotion and dragging:
		position += e.relative
		position.x = clampf(position.x, 80 - size.x, 1200)
		position.y = clampf(position.y, 0, 640)
