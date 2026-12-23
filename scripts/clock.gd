class_name StoppedClock extends Control
# Часы, вставшие в 03:47. Секундная стрелка дёргается на месте.
var t := 0.0

func _init() -> void:
	custom_minimum_size = Vector2(230, 230)

func _process(d: float) -> void:
	t += d
	queue_redraw()

func _hand(c: Vector2, ang: float, l: float, w: float, col: Color) -> void:
	draw_line(c, c + Vector2.from_angle(ang - PI / 2) * l, col, w, true)

func _draw() -> void:
	var c := size / 2
	var r := 110.0
	draw_circle(c, r, UI.INK, true, -1, true)
	draw_circle(c, r - 6, UI.PAPER, true, -1, true)
	for i in 60:
		var dir := Vector2.from_angle(TAU * i / 60 - PI / 2)
		var big := i % 5 == 0
		draw_line(c + dir * (r - 12), c + dir * (r - (24 if big else 17)), UI.INK, 3.0 if big else 1.0, true)
	for n in [12, 3, 6, 9]:
		var p := c + Vector2.from_angle(TAU * n / 12 - PI / 2) * (r - 42)
		draw_string(UI.bold, p + Vector2(-20, 8), str(n), HORIZONTAL_ALIGNMENT_CENTER, 40, 22, UI.INK)
	_hand(c, TAU * (3 + 47 / 60.0) / 12, 52, 7, UI.INK)
	_hand(c, TAU * 47 / 60.0, 82, 4, UI.INK)
	var twitch := 0.05 * exp(-fmod(t, 1.0) * 9.0)
	_hand(c, TAU * 12 / 60.0 + twitch, 86, 2, UI.RED)
	draw_circle(c, 6, UI.RED, true, -1, true)
