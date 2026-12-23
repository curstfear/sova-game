class_name RouteGame extends Control
# Поворачивай плитки, чтобы провести сигнал от входа к выходу.
signal solved
signal failed
const W := 8
const H := 5
const CELL := 68.0
const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const OFF := Vector2(74, 0)
var tiles := {}
var solution := {}
var lit := {}
var hover := Vector2i(-1, -1)
var time_left := 0.0
var limit := 120.0
var running := false

func _init() -> void:
	custom_minimum_size = Vector2(W * CELL + OFF.x * 2, H * CELL)

func start() -> void:
	while true:
		_generate()
		if not lit.has(Vector2i(W - 1, 2)):
			break
	time_left = limit
	running = true
	queue_redraw()

func _generate() -> void:
	tiles.clear()
	var stack := [Vector2i(0, 2)]
	tiles[stack[0]] = 8 # вход слева
	while not stack.is_empty():
		var c: Vector2i = stack.back()
		var opts := []
		for d in 4:
			var n: Vector2i = c + DIRS[d]
			if _inside(n) and not tiles.has(n):
				opts.append(d)
		if opts.is_empty():
			stack.pop_back()
			continue
		var d2: int = opts.pick_random()
		var nn: Vector2i = c + DIRS[d2]
		tiles[c] |= 1 << d2
		tiles[nn] = 1 << ((d2 + 2) % 4)
		stack.append(nn)
	tiles[Vector2i(W - 1, 2)] |= 2 # выход справа
	solution = tiles.duplicate()
	for k in tiles:
		for i in randi() % 4:
			tiles[k] = _rot(tiles[k])
	_flood()

func _inside(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < W and p.y < H

func _rot(m: int) -> int:
	return ((m << 1) | (m >> 3)) & 15

func _flood() -> void:
	lit.clear()
	if not tiles[Vector2i(0, 2)] & 8:
		return
	var q := [Vector2i(0, 2)]
	lit[q[0]] = true
	while not q.is_empty():
		var c: Vector2i = q.pop_back()
		for d in 4:
			if tiles[c] & (1 << d):
				var n: Vector2i = c + DIRS[d]
				if _inside(n) and not lit.has(n) and tiles[n] & (1 << ((d + 2) % 4)):
					lit[n] = true
					q.append(n)

func is_done() -> bool:
	var e := Vector2i(W - 1, 2)
	return lit.has(e) and bool(tiles[e] & 2)

func rotate_tile(p: Vector2i, times := 1) -> void:
	if not running or not _inside(p):
		return
	for i in times:
		tiles[p] = _rot(tiles[p])
	Sfx.play("click")
	_flood()
	queue_redraw()
	if is_done():
		running = false
		Sfx.play("ok")
		solved.emit()

func _cell(pos: Vector2) -> Vector2i:
	return Vector2i(((pos - OFF) / CELL).floor())

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		hover = _cell(e.position)
		queue_redraw()
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT:
			rotate_tile(_cell(e.position))
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			rotate_tile(_cell(e.position), 3)

func _process(d: float) -> void:
	if not running or not is_visible_in_tree():
		return
	var before := ceili(time_left)
	time_left -= d
	if ceili(time_left) != before and time_left < 15:
		Sfx.play("tick")
	if time_left <= 0:
		running = false
		Sfx.play("err")
		failed.emit()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UI.NIGHT)
	for y in H:
		for x in W:
			var p := Vector2i(x, y)
			var r := Rect2(OFF + Vector2(p) * CELL, Vector2(CELL, CELL)).grow(-2)
			draw_rect(r, Color("213c41") if p == hover else Color("17292d"))
			if not tiles.has(p):
				continue
			var on := lit.has(p)
			var col := UI.AMBER if on else Color("5d7a7c")
			var c := r.get_center()
			for d in 4:
				if tiles[p] & (1 << d):
					draw_line(c, c + Vector2(DIRS[d]) * CELL / 2, col, 9)
			draw_circle(c, 8, col)
	for s in 2:
		var on2: bool = s == 0 or (not tiles.is_empty() and is_done())
		var col2 := UI.AMBER if on2 else UI.RED
		var cx := OFF.x / 2 if s == 0 else size.x - OFF.x / 2
		var cy := 2.5 * CELL
		draw_line(Vector2(cx, cy), Vector2(OFF.x if s == 0 else size.x - OFF.x, cy), col2, 9)
		draw_rect(Rect2(cx - 24, cy - 24, 48, 48), col2)
		draw_string(UI.bold, Vector2(cx - 24, cy + 5), "ТЫ" if s == 0 else "ШЛЮЗ", HORIZONTAL_ALIGNMENT_CENTER, 48, 15, UI.INK)
