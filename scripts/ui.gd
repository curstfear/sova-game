class_name UI
# Цвета и стили интерфейса «Совы».
const PUTTY := Color("d6cfbf")
const PUTTY_LIGHT := Color("efe9db")
const PUTTY_DARK := Color("8e8673")
const INK := Color("1d2426")
const AMBER := Color("e8ad2d")
const NIGHT := Color("0f1a1d")
const PAPER := Color("e2dccb")
const RED := Color("e2654b")
const GREEN := Color("8cc295")
const TEAL := Color("2b5c62")

static var mono: FontFile = load("res://fonts/mono.ttf")
static var bold: FontFile = load("res://fonts/mono_bold.ttf")
static var hand: FontFile = load("res://fonts/hand.ttf")

static func box(bg: Color, border := Color.TRANSPARENT, width := 0, pad := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_content_margin_all(pad)
	return s

static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = mono
	t.default_font_size = 16
	t.set_color("font_color", "Label", INK)
	for st in ["normal", "hover", "pressed", "disabled"]:
		var bg: Color = {"normal": PUTTY_LIGHT, "hover": Color("fffaf0"), "pressed": AMBER, "disabled": PUTTY}[st]
		var b := box(bg, PUTTY_DARK if st == "disabled" else INK, 1, 8)
		b.content_margin_left = 14
		b.content_margin_right = 14
		t.set_stylebox(st, "Button", b)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, "Button", INK)
	t.set_color("font_disabled_color", "Button", PUTTY_DARK)
	var focus := box(Color.TRANSPARENT, TEAL, 2)
	focus.draw_center = false
	t.set_stylebox("focus", "Button", focus)
	for cls in ["LineEdit", "TextEdit"]:
		t.set_stylebox("normal", cls, box(PUTTY_LIGHT, INK, 1, 8))
		t.set_stylebox("focus", cls, box(Color("fffaf0"), TEAL, 2, 8))
		t.set_color("font_color", cls, INK)
		t.set_color("caret_color", cls, INK)
		t.set_color("font_placeholder_color", cls, Color("6d6655"))
	t.set_color("default_color", "RichTextLabel", INK)
	t.set_font("normal_font", "RichTextLabel", mono)
	t.set_font("bold_font", "RichTextLabel", bold)
	return t

static func label(text: String, size := 16, color := INK, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if font:
		l.add_theme_font_override("font", font)
	return l

static func button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(func(): Sfx.play("click"))
	b.pressed.connect(cb)
	return b

static func wrap(text: String, size := 16) -> Label:
	var l := label(text, size)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l
