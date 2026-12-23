extends Node
# Состояние игры: флаги, письма, чаты, ночь, настройки. Здесь же доставка событий.
signal flag_set(id: String)
signal mail_arrived(id: String)
signal chat_changed(channel: String, incoming: bool)
signal special(kind: String, id: String)

var save_path := "user://save2.json"
var speed := 1.0 # тест ускоряет задержки
var night := 0
var flags := {}
var mails: Array = []
var read := {}
var chats := {} # канал: {"log": [[кто, текст]], "queue": [], "unread": 0}
var started := {} # запущенные чаты
var answers := {}
var notes := ""
var records := {"snake": 0}
var hints := {}
var opt := {"sfx": 0.8, "music": 0.6, "amb": 0.7, "crt": 0.7, "full": false}
var active := false # идёт ли ночь
var _chat_wait := {}

func _ready() -> void:
	load_game()
	apply_audio()

func has(id: String) -> bool:
	return id == "" or flags.has(id)

func set_flag(id: String) -> void:
	if id == "" or flags.has(id):
		return
	flags[id] = true
	save_game()
	flag_set.emit(id)
	_fire(id, 1.0)

func _fire(id: String, k: float) -> void:
	for a in DMisc.ON.get(id, []):
		get_tree().create_timer(maxf(0.05, a[2] * k / speed)).timeout.connect(_do.bind(a[0], a[1]))

func _do(kind: String, id: String) -> void:
	if not active:
		return
	match kind:
		"mail": deliver(id)
		"chat": start_chat(id)
		"defense":
			if not has("defended"):
				special.emit(kind, id)
		_: special.emit(kind, id)

func deliver(id: String) -> void:
	if id in mails:
		return
	mails.append(id)
	save_game()
	Sfx.play("mail")
	mail_arrived.emit(id)

func start_night(n: int) -> void:
	night = n
	active = true
	for f in flags.keys(): # догоняем то, что не успело прийти
		for a in DMisc.ON.get(f, []):
			if a[0] == "mail" and not a[1] in mails:
				get_tree().create_timer(2.0 / speed).timeout.connect(_do.bind("mail", a[1]))
			elif a[0] == "chat" and not started.has(a[1]):
				get_tree().create_timer(6.0 / speed).timeout.connect(_do.bind("chat", a[1]))
			elif a[0] == "defense" and not has("defended"):
				get_tree().create_timer(5.0 / speed).timeout.connect(_do.bind("defense", ""))
	set_flag("night%d" % n)

func unread_mail() -> int:
	return mails.filter(func(m): return not read.has(m)).size()

func unread_chat() -> int:
	var n := 0
	for c in chats.values():
		n += int(c.unread)
	return n

# ---------- чаты
func start_chat(id: String) -> void:
	var t: Dictionary = DChat.T[id]
	if started.has(id) or not has(t.get("need", "")):
		return
	started[id] = true
	var ch: String = t.who
	if not chats.has(ch):
		chats[ch] = {"log": [], "queue": [], "unread": 0}
	chats[ch].queue.append_array(t.s.duplicate(true))
	save_game()

func _process(d: float) -> void:
	if not active:
		return
	for ch in chats:
		var c: Dictionary = chats[ch]
		if c.queue.is_empty():
			continue
		var s: Variant = c.queue[0]
		if s is Dictionary and s.has("c"):
			continue
		if not _chat_wait.has(ch):
			_chat_wait[ch] = 0.2 if s is Dictionary else clampf(str(s[1]).length() * 0.035, 0.9, 3.6)
		_chat_wait[ch] -= d * speed
		if _chat_wait[ch] > 0:
			continue
		_chat_wait.erase(ch)
		c.queue.pop_front()
		if s is Dictionary:
			save_game()
			set_flag(s.f)
			continue
		c.log.append(s)
		if s[0] != "me":
			c.unread += 1
			Sfx.play("chat_in", -4)
		save_game()
		chat_changed.emit(ch, s[0] != "me")

func typing(ch: String) -> bool:
	return chats.has(ch) and not chats[ch].queue.is_empty() and chats[ch].queue[0] is Array and chats[ch].queue[0][0] != "me"

func choices(ch: String) -> Array:
	if chats.has(ch) and not chats[ch].queue.is_empty() and chats[ch].queue[0] is Dictionary and chats[ch].queue[0].has("c"):
		return chats[ch].queue[0].c
	return []

func choose(ch: String, i: int) -> void:
	var o: Array = choices(ch)[i]
	var c: Dictionary = chats[ch]
	c.queue.pop_front()
	c.queue = o[2].duplicate(true) + c.queue
	if not o[0].begins_with("("):
		c.log.append(["me", o[0]])
	Sfx.play("chat_out")
	for f in o[1]:
		set_flag(f)
	save_game()
	chat_changed.emit(ch, false)

# ---------- дело
func leads() -> Array:
	return DMisc.LEADS[clampi(night, 0, 7)]

func leads_left() -> Array:
	return leads().filter(func(l): return not has(l[0]))

func lanterns() -> int:
	return DMisc.LANTERNS.filter(func(l): return has(l[0])).size()

# ---------- сохранение
func reset() -> void:
	active = false
	night = 0
	flags = {}
	mails = []
	read = {}
	chats = {}
	started = {}
	answers = {}
	hints = {}
	notes = ""
	_chat_wait = {}
	save_game()

func apply_audio() -> void:
	Sfx.set_bus("Sfx", opt.sfx)
	Sfx.set_bus("Music", opt.music)
	Sfx.set_bus("Ambient", opt.amb)

const KEYS := ["night", "flags", "mails", "read", "chats", "started", "answers", "notes", "records", "hints", "opt"]
func save_game() -> void:
	var d := {}
	for k in KEYS:
		d[k] = get(k)
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))

func load_game() -> void:
	if not FileAccess.file_exists(save_path):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not d is Dictionary:
		return
	for k in KEYS:
		if d.has(k):
			if get(k) is Dictionary and k in ["opt", "records"]:
				get(k).merge(d[k], true)
			else:
				set(k, int(d[k]) if k == "night" else d[k])

# ---------- текст
static func fix_layout(s: String) -> String:
	const RU := "йцукенгшщзхъфывапролджэячсмитьбюё"
	const EN := "qwertyuiop[]asdfghjkl;'zxcvbnm,.`"
	var out := ""
	for ch in s.to_lower():
		var i := RU.find(ch)
		out += EN[i] if i >= 0 else ch
	return out

static func matches(s: String, ok: Array) -> bool:
	var a := s.strip_edges().to_lower().replace("—", "-")
	return a in ok or fix_layout(a) in ok

const ABC := "абвгдеёжзийклмнопрстуфхцчшщъыьэюя"
# sign: +1 шифрует, -1 расшифровывает; key: сдвиги
static func shift(t: String, keys: Array, sgn: int) -> String:
	var out := PackedStringArray()
	var n := 0
	for ch in t:
		var low := ch.to_lower()
		var i := ABC.find(low)
		if i < 0 or keys.is_empty():
			out.append(ch)
			continue
		var r := ABC[posmod(i + sgn * int(keys[n % keys.size()]), 33)]
		n += 1
		out.append(r if ch == low else r.to_upper())
	return "".join(out)

static func word_keys(w: String) -> Array:
	var r := []
	for ch in w.to_lower():
		if ABC.find(ch) >= 0:
			r.append(ABC.find(ch))
	return r
