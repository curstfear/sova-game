class_name OSWindow extends PanelContainer
signal closed
var title_label: Label
var bar: PanelContainer
var body: MarginContainer
var dragging := false
var active := true
static var _on: GradientTexture2D
static var _off: GradientTexture2D

static func grad(a: Color, b: Color) -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, a)
	g.set_color(1, b)
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 256
	t.height = 4
	return t

func setup(title: String, ic: String, pos: Vector2, sz: Vector2) -> OSWindow:
	add_theme_stylebox_override("panel", UI.bevel(UI.FACE, true, 4))
	position = pos
	custom_minimum_size = sz
	size = sz
	var v := UI.col(0)
	add_child(v)
	bar = PanelContainer.new()
	bar.mouse_default_cursor_shape = Control.CURSOR_MOVE
	bar.gui_input.connect(_on_bar)
	v.add_child(bar)
	var h := UI.row(8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(h)
	var im := UI.pic(UI.icon(ic), Vector2(22, 22))
	im.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(im)
	title_label = UI.label(title, 17, UI.INK, UI.weight(UI.sans, 700))
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(title_label)
	var x := UI.button("×", close)
	x.focus_mode = Control.FOCUS_NONE
	for s in ["normal", "hover", "pressed"]:
		var b := UI.bevel(UI.FACE if s == "normal" else UI.RED, s != "pressed", 0)
		b.content_margin_left = 8
		b.content_margin_right = 8
		x.add_theme_stylebox_override(s, b)
	h.add_child(x)
	body = MarginContainer.new()
	set_margin(10)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(body)
	if _on == null:
		_on = grad(UI.AMBER, Color("b9701f"))
		_off = grad(Color("a59d89"), Color("8b8472"))
	set_active(true)
	return self

func set_margin(n: int) -> void:
	for m in ["left", "right", "top", "bottom"]:
		body.add_theme_constant_override("margin_" + m, n)

func set_active(on: bool) -> void:
	active = on
	var s := StyleBoxTexture.new()
	s.texture = _on if on else _off
	s.content_margin_left = 8
	s.content_margin_right = 4
	s.content_margin_top = 3
	s.content_margin_bottom = 3
	bar.add_theme_stylebox_override("panel", s)

func close() -> void:
	hide()
	Sfx.play("close", -4)
	closed.emit()

func _on_bar(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		dragging = e.pressed
	elif e is InputEventMouseMotion and dragging:
		position += e.relative
		var ps := get_parent_area_size()
		position.x = clampf(position.x, 120 - size.x, ps.x - 120)
		position.y = clampf(position.y, 0, ps.y - 90)
