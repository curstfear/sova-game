class_name AppPhoto extends App
var id := ""
var view: Control
var tex: TextureRect
var mat: ShaderMaterial
var info: RichTextLabel
var zoom := 1.0
var mirror := false
var drag := false
var sliders := {}

func setup() -> void:
	var h := UI.row(10)
	h.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(h)
	view = Control.new()
	view.clip_contents = true
	view.size_flags_horizontal = SIZE_EXPAND_FILL
	view.mouse_default_cursor_shape = CURSOR_DRAG
	view.gui_input.connect(_view_input)
	view.resized.connect(fit)
	var back := UI.panel(UI.bevel(Color("0b0f10"), false, 3))
	back.size_flags_horizontal = SIZE_EXPAND_FILL
	back.add_child(view)
	h.add_child(back)
	tex = TextureRect.new()
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.mouse_filter = MOUSE_FILTER_IGNORE
	mat = ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = """shader_type canvas_item;
uniform float bright = 0.0; uniform float contrast = 1.0; uniform float inv = 0.0;
void fragment(){
	vec3 c = texture(TEXTURE, UV).rgb;
	c *= pow(2.0, bright);
	c = (c - 0.5) * contrast + 0.5;
	COLOR = vec4(mix(c, 1.0 - c, inv), 1.0);
}"""
	tex.material = mat
	view.add_child(tex)
	var v := UI.col(8)
	v.custom_minimum_size.x = 270
	h.add_child(v)
	v.add_child(UI.label("Свойства снимка", 17, UI.INK, UI.weight(UI.sans, 700)))
	var ip := UI.panel(UI.bevel(UI.PAPER, false, 10))
	ip.size_flags_vertical = SIZE_EXPAND_FILL
	info = mobj()
	info.fit_content = false
	info.add_theme_font_size_override("normal_font_size", 15)
	info.add_theme_font_size_override("bold_font_size", 15)
	ip.add_child(info)
	v.add_child(ip)
	for s in [["bright", "Яркость", -2.0, 5.0, 0.0], ["contrast", "Контраст", 0.4, 3.0, 1.0]]:
		v.add_child(UI.label(s[1], 14))
		var sl := HSlider.new()
		sl.min_value = s[2]
		sl.max_value = s[3]
		sl.step = 0.05
		sl.value = s[4]
		sl.custom_minimum_size.y = 26
		sl.value_changed.connect(func(x): mat.set_shader_parameter(s[0], x))
		v.add_child(sl)
		sliders[s[0]] = [sl, s[4]]
	var g := GridContainer.new()
	g.columns = 2
	v.add_child(g)
	for b in [["Отразить", func():
		mirror = not mirror
		tex.flip_h = mirror], ["Негатив", func(): mat.set_shader_parameter("inv", 1.0 - float(mat.get_shader_parameter("inv") if mat.get_shader_parameter("inv") != null else 0.0))], ["Ближе", func(): _zoom(1.35, view.size / 2)], ["Сбросить", reset]]:
		var bt := UI.button(b[0], b[1])
		bt.size_flags_horizontal = SIZE_EXPAND_FILL
		g.add_child(bt)
	v.add_child(UI.wrap("Колёсико приближает, мышью можно двигать.", 13, UI.DARK.darkened(0.2)))

func open(arg: Variant) -> void:
	if arg is String and DFiles.PHOTO.has(arg):
		id = arg
		var p: Dictionary = DFiles.PHOTO[id]
		tex.texture = load("res://img/%s.jpg" % id)
		win.title_label.text = "Фото: " + p.title
		var s := ""
		for m in p.meta:
			s += "[color=#6d6655]%s[/color]\n%s\n\n" % [m[0], m[1]]
		s += "[color=#6d6655]Размер[/color]\n%d × %d" % [tex.texture.get_width(), tex.texture.get_height()]
		info.text = s
		reset()
		Game.set_flag(p.get("flag", ""))

func reset() -> void:
	mirror = false
	tex.flip_h = false
	mat.set_shader_parameter("inv", 0.0)
	for k in sliders:
		sliders[k][0].value = sliders[k][1]
	fit()

func fit() -> void:
	if tex.texture == null or view.size.x < 10:
		return
	zoom = minf(view.size.x / tex.texture.get_width(), view.size.y / tex.texture.get_height())
	tex.size = tex.texture.get_size() * zoom
	tex.position = (view.size - tex.size) / 2

func _zoom(k: float, at: Vector2) -> void:
	if tex.texture == null:
		return
	var base := minf(view.size.x / tex.texture.get_width(), view.size.y / tex.texture.get_height())
	var z := clampf(zoom * k, base, base * 9)
	k = z / zoom
	zoom = z
	tex.position = at + (tex.position - at) * k
	tex.size = tex.texture.get_size() * zoom
	_clamp()

func _clamp() -> void:
	for a in 2:
		if tex.size[a] <= view.size[a]:
			tex.position[a] = (view.size[a] - tex.size[a]) / 2
		else:
			tex.position[a] = clampf(tex.position[a], view.size[a] - tex.size[a], 0)

func _view_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			_zoom(1.2, e.position)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			_zoom(1 / 1.2, e.position)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			drag = e.pressed
	elif e is InputEventMouseMotion and drag:
		tex.position += e.relative
		_clamp()
