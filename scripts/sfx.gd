extends Node
# Все звуки синтезируются при запуске, аудиофайлов в проекте нет.
const RATE := 22050
var bank := {}
var players: Array[AudioStreamPlayer] = []
var next := 0
var hum: AudioStreamPlayer

func _ready() -> void:
	bank["key"] = _tone([[1900.0, 0.012]], 0.10, 0.7)
	bank["click"] = _tone([[900.0, 0.02]], 0.18, 0.4)
	bank["ok"] = _tone([[520.0, 0.08], [780.0, 0.14]], 0.22, 0.0)
	bank["err"] = _tone([[170.0, 0.12], [130.0, 0.16]], 0.28, 0.1)
	bank["mail"] = _tone([[880.0, 0.09], [660.0, 0.09], [990.0, 0.2]], 0.2, 0.0)
	bank["tick"] = _tone([[1200.0, 0.03]], 0.14, 0.0)
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)
	hum = AudioStreamPlayer.new()
	hum.stream = _hum()
	hum.volume_db = -30.0
	add_child(hum)
	hum.play()

func play(id: String) -> void:
	var p := players[next]
	next = (next + 1) % players.size()
	p.stream = bank[id]
	p.pitch_scale = randf_range(0.94, 1.06) if id == "key" else 1.0
	p.play()

func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	return w

func _tone(notes: Array, vol: float, noise: float) -> AudioStreamWAV:
	var out := PackedFloat32Array()
	for n in notes:
		var count := int(n[1] * RATE)
		for i in count:
			var env := minf(1.0, i / 60.0) * pow(1.0 - float(i) / count, 1.5)
			var s := sin(TAU * n[0] * i / RATE)
			out.append(lerpf(s, randf_range(-1, 1), noise) * env * vol)
	return _wav(out)

func _hum() -> AudioStreamWAV:
	var out := PackedFloat32Array()
	for i in RATE * 2:
		var t := float(i) / RATE
		out.append(sin(TAU * 50 * t) * 0.5 + sin(TAU * 100 * t) * 0.3 + sin(TAU * 150 * t) * 0.12)
	var w := _wav(out)
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = RATE * 2
	return w
