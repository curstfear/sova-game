class_name City extends Control
# Обои: ночной город и маяк, который всё ещё крутится.
var wins: Array = []
var houses: Array = []
var stars: Array = []
var t := 0.0
var beam := true

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	var rng := RandomNumberGenerator.new()
	rng.seed = 347
	for i in 70:
		stars.append(Vector2(rng.randf_range(0, 1280), rng.randf_range(0, 330)))
	for layer in 2:
		var x := -20.0
		while x < 1300:
			var w := rng.randf_range(60, 130)
			var h := rng.randf_range(90, 230) if layer == 0 else rng.randf_range(50, 150)
			if absf(x + w / 2 - 985) > 95 or layer == 1:
				houses.append([layer, Rect2(x, 720 - h - (60 if layer == 0 else 20), w, h + 80)])
				if layer == 1:
					for wy in range(int(720 - h - 6), 676, 20):
						for wx in range(int(x + 10), int(x + w - 12), 17):
							if rng.randf() < 0.2:
								wins.append([Rect2(wx, wy, 7, 10), rng.randf_range(0, 60), rng.randf()])
			x += w + rng.randf_range(0, 14)

func _process(d: float) -> void:
	t += d
	queue_redraw()

func _draw() -> void:
	var sky := [Color("0d2228"), Color("10292f"), Color("143137"), Color("193a40"), Color("1f444a"), Color("264f54")]
	for i in sky.size():
		draw_rect(Rect2(0, i * 120, 1280, 121), sky[i])
	for s in stars:
		draw_rect(Rect2(s, Vector2(2, 2)), Color("a9c2bd", 0.45))
	draw_circle(Vector2(1120, 110), 30, Color("e2dccb"))
	draw_circle(Vector2(1109, 103), 27, Color("0d2228"))
	for h in houses:
		if h[0] == 0:
			draw_rect(h[1], Color("173539"))
	# маяк
	var top := Vector2(985, 392)
	if beam:
		var a := t * 0.35
		for side in [0.0, PI]:
			var c := cos(a + side)
			var reach := 1100.0 * c
			var spread := 26.0 + 60.0 * absf(c)
			if absf(c) > 0.04:
				draw_colored_polygon(PackedVector2Array([top, top + Vector2(reach, -spread - 40), top + Vector2(reach, spread - 40)]), Color(0.91, 0.72, 0.3, 0.10))
	draw_colored_polygon(PackedVector2Array([Vector2(971, 408), Vector2(999, 408), Vector2(1013, 700), Vector2(957, 700)]), Color("c9c1ae"))
	for i in 3:
		var y := 440.0 + i * 80
		var k := (y - 408) / 292.0 * 14
		var k2 := (y + 34 - 408) / 292.0 * 14
		draw_colored_polygon(PackedVector2Array([Vector2(971 - k, y), Vector2(999 + k, y), Vector2(999 + k2, y + 34), Vector2(971 - k2, y + 34)]), Color("a8492f"))
	draw_rect(Rect2(965, 404, 40, 5), Color("0c1b1e"))
	draw_rect(Rect2(974, 382, 22, 22), Color("e8ad2d") if beam else Color("3b4a4a"))
	draw_colored_polygon(PackedVector2Array([Vector2(969, 382), Vector2(1001, 382), Vector2(985, 368)]), Color("0c1b1e"))
	for h in houses:
		if h[0] == 1:
			draw_rect(h[1], Color("0c1b1e"))
	for w in wins:
		if fmod(t + w[1], 60.0) < 52.0:
			draw_rect(w[0], Color("e8ad2d", 0.55 + 0.35 * w[2]))
