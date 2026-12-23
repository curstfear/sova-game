class_name UI
# Внешний вид системы: цвета, объёмные рамки, шрифты.
const FACE := Color("cfc7b4")
const LIGHT := Color("f4eee0")
const DARK := Color("7d7562")
const INK := Color("1b2123")
const PAPER := Color("efe9db")
const AMBER := Color("e8ad2d")
const NIGHT := Color("0c1518")
const TEXT := Color("ddd6c4")
const RED := Color("d9593f")
const GREEN := Color("8cc295")
const TEAL := Color("2b5c62")
const DIM := Color("8fa3a1")

static var sans: FontFile = load("res://fonts/plexsans.ttf")
static var mono: FontFile = load("res://fonts/mono.ttf")
static var bold: FontFile = load("res://fonts/mono_bold.ttf")
static var pixel: FontFile = load("res://fonts/title.ttf")
static var hand: FontFile = load("res://fonts/hand.ttf")
static var arimo: FontFile = load("res://fonts/arimo.ttf")
static var tinos: FontFile = load("res://fonts/tinos.ttf")
static var tinos_bold: FontFile = load("res://fonts/tinos_bold.ttf")
static var _bv := {}

static func weight(f: Font, w: int) -> FontVariation:
	var v := FontVariation.new()
	v.base_font = f
	v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): w}
	return v

static func box(bg: Color, border := Color.TRANSPARENT, width := 0, pad := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_content_margin_all(pad)
	return s

# Рамка в духе старых систем: светлый край сверху, тёмный снизу
static func bevel(face: Color, up := true, pad := 6, thick := 2) -> StyleBoxTexture:
	var k := "%s%s%d" % [face.to_html(), up, thick]
	if not _bv.has(k):
		var n := 16
		var im := Image.create(n, n, false, Image.FORMAT_RGBA8)
		im.fill(face)
		var a := face.lightened(0.55) if up else face.darkened(0.6)
		var b := face.darkened(0.45) if up else face.lightened(0.45)
		for i in n:
			for t in thick:
				if i >= t and i < n - t:
					im.set_pixel(i, n - 1 - t, b)
					im.set_pixel(n - 1 - t, i, b)
			for t in thick:
				if i >= t and i < n - 1 - t:
					im.set_pixel(i, t, a)
					im.set_pixel(t, i, a)
		if up:
			for i in n:
				im.set_pixel(i, n - 1, face.darkened(0.75))
				im.set_pixel(n - 1, i, face.darkened(0.75))
		_bv[k] = ImageTexture.create_from_image(im)
	var s := StyleBoxTexture.new()
	s.texture = _bv[k]
	s.set_texture_margin_all(4)
	s.set_content_margin_all(pad)
	return s

static func icon(id: String) -> Texture2D:
	return load("res://icons/%s.svg" % id)

static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = sans
	t.default_font_size = 16
	t.set_color("font_color", "Label", INK)
	for cls in ["Button", "OptionButton"]:
		for st in ["normal", "hover", "pressed", "disabled"]:
			var b := bevel(LIGHT.lerp(FACE, 0.6) if st == "hover" else FACE, st != "pressed", 6)
			b.content_margin_left = 14
			b.content_margin_right = 14
			t.set_stylebox(st, cls, b)
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			t.set_color(c, cls, INK)
		t.set_color("font_disabled_color", cls, DARK)
		var f := box(Color.TRANSPARENT, Color(0.1, 0.1, 0.1, 0.5), 1)
		f.draw_center = false
		f.set_expand_margin_all(-4)
		t.set_stylebox("focus", cls, f)
	for cls in ["LineEdit", "TextEdit"]:
		t.set_stylebox("normal", cls, bevel(PAPER, false, 7))
		t.set_stylebox("focus", cls, bevel(Color("fffbf0"), false, 7))
		t.set_color("font_color", cls, INK)
		t.set_color("caret_color", cls, INK)
		t.set_color("selection_color", cls, Color(AMBER, 0.5))
		t.set_color("font_placeholder_color", cls, Color("6d6655"))
	t.set_color("default_color", "RichTextLabel", INK)
	t.set_font("normal_font", "RichTextLabel", sans)
	t.set_font("bold_font", "RichTextLabel", weight(sans, 700))
	t.set_font("italics_font", "RichTextLabel", sans)
	t.set_color("selection_color", "RichTextLabel", Color(AMBER, 0.45))
	t.set_stylebox("panel", "PopupMenu", bevel(FACE, true, 6))
	t.set_stylebox("hover", "PopupMenu", box(AMBER, Color.TRANSPARENT, 0, 4))
	for c in ["font_color", "font_hover_color"]:
		t.set_color(c, "PopupMenu", INK)
	t.set_stylebox("panel", "TooltipPanel", box(Color("fff6cf"), INK, 1, 6))
	t.set_color("font_color", "TooltipLabel", INK)
	for cls in ["VScrollBar", "HScrollBar"]:
		var tr := box(FACE.darkened(0.12), Color.TRANSPARENT, 0, 0)
		tr.set_content_margin_all(7)
		t.set_stylebox("scroll", cls, tr)
		for g in ["grabber", "grabber_highlight", "grabber_pressed"]:
			t.set_stylebox(g, cls, bevel(FACE if g == "grabber" else FACE.lightened(0.3), true, 7))
	var sl := bevel(FACE.darkened(0.25), false, 3)
	t.set_stylebox("slider", "HSlider", sl)
	t.set_stylebox("grabber_area", "HSlider", box(AMBER.darkened(0.1), Color.TRANSPARENT, 0, 2))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(AMBER, Color.TRANSPARENT, 0, 2))
	var gi := Image.create(16, 26, false, Image.FORMAT_RGBA8)
	gi.fill(FACE)
	for y in 26:
		for x in 16:
			if x < 2 or y < 2: gi.set_pixel(x, y, LIGHT)
			elif x > 13 or y > 23: gi.set_pixel(x, y, DARK.darkened(0.3))
			elif x in [6, 9] and y > 6 and y < 19: gi.set_pixel(x, y, DARK)
	for g in ["grabber", "grabber_highlight", "grabber_disabled"]:
		t.set_icon(g, "HSlider", ImageTexture.create_from_image(gi))
	t.set_stylebox("background", "ProgressBar", bevel(PAPER, false, 2))
	t.set_stylebox("fill", "ProgressBar", box(AMBER))
	return t

static func label(text: String, size := 16, color := INK, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if font:
		l.add_theme_font_override("font", font)
	return l

static func wrap(text: String, size := 16, color := INK, font: Font = null) -> Label:
	var l := label(text, size, color, font)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

static func button(text: String, cb: Callable, ic := "") -> Button:
	var b := Button.new()
	b.text = text
	if ic != "":
		b.icon = icon(ic)
		b.add_theme_constant_override("icon_max_width", 20)
	b.pressed.connect(cb)
	return b

static func panel(sb: StyleBox) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", sb)
	return p

static func row(sep := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h

static func col(sep := 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v

static func pic(tex: Texture2D, sz: Vector2) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.custom_minimum_size = sz
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return r

static func scroll(c: Control) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(c)
	return s

static func clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()
