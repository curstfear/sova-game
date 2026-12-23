extends Node
# Звук: эффекты, музыка, фон.
var bank := {}
var voices: Array[AudioStreamPlayer] = []
var next := 0
var loops := {}
var music: AudioStreamPlayer
var song := ""

func _ready() -> void:
	for b in ["Sfx", "Music", "Ambient"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
	for i in 14:
		var p := AudioStreamPlayer.new()
		p.bus = "Sfx"
		add_child(p)
		voices.append(p)
	music = AudioStreamPlayer.new()
	music.bus = "Music"
	add_child(music)

func stream(id: String) -> AudioStream:
	if not bank.has(id):
		var path := "res://audio/%s.ogg" % id
		bank[id] = load(path) if ResourceLoader.exists(path) else null
	return bank[id]

func play(id: String, db := 0.0, pitch := 1.0) -> AudioStreamPlayer:
	var s := stream(id)
	if s == null:
		return null
	var p := voices[next]
	next = (next + 1) % voices.size()
	p.stream = s
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()
	return p

func key() -> void:
	play("key%d" % randi_range(1, 5), randf_range(-5, -1), randf_range(0.94, 1.06))

func hdd() -> void:
	play("hdd%d" % randi_range(1, 3), randf_range(-9, -4), randf_range(0.95, 1.05))

# Зацикленный звук с плавной громкостью
func loop(id: String, db: float, bus := "Ambient", fade := 0.6) -> AudioStreamPlayer:
	if not loops.has(id):
		var s := stream(id)
		if s == null:
			return null
		s = s.duplicate()
		s.loop = true
		var p := AudioStreamPlayer.new()
		p.stream = s
		p.volume_db = -60
		p.bus = bus
		add_child(p)
		loops[id] = p
	var q: AudioStreamPlayer = loops[id]
	if not q.playing:
		q.volume_db = -50 if fade > 0 else db
		q.play()
	if fade > 0:
		create_tween().tween_property(q, "volume_db", db, fade)
	else:
		q.volume_db = db
	return q

func unloop(id: String, fade := 0.4) -> void:
	if loops.has(id) and loops[id].playing:
		if fade <= 0:
			loops[id].stop()
			return
		var q: AudioStreamPlayer = loops[id]
		var tw := create_tween()
		tw.tween_property(q, "volume_db", -60.0, fade)
		tw.tween_callback(q.stop)

func play_song(id: String, db := -9.0) -> void:
	song = id
	music.stop()
	if id == "":
		return
	var s := stream("m_" + id)
	if s:
		s.loop = true
		music.stream = s
		music.volume_db = db
		music.play()

func set_bus(bus: String, v: float) -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus), linear_to_db(maxf(v, 0.0001)))
