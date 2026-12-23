extends Node
# Прогресс игрока: флаги, письма, заметки, настройки.
signal flag_set(id: String)
signal mail_arrived(id: String)

const MAIL_AFTER := {
	"login": "m_start", "decoded": "m_decoded", "parkovka": "m_parkovka",
	"optika": "m_threat", "spisok": "m_final",
}
var save_path := "user://save.json"
var mail_delay := 2.5
var flags := {}
var mails: Array = []
var read := {}
var notes := ""
var volume := 0.8
var scanlines := true

func _ready() -> void:
	load_game()
	apply_volume()

func has(id: String) -> bool:
	return flags.has(id)

func set_flag(id: String) -> void:
	if flags.has(id):
		return
	flags[id] = true
	save_game()
	flag_set.emit(id)
	if MAIL_AFTER.has(id):
		get_tree().create_timer(mail_delay).timeout.connect(_deliver.bind(MAIL_AFTER[id]))

func _deliver(id: String) -> void:
	if id in mails or flags.is_empty():
		return
	mails.append(id)
	save_game()
	Sfx.play("mail")
	mail_arrived.emit(id)

func mark_read(id: String) -> void:
	read[id] = true
	save_game()

func unread() -> int:
	var n := 0
	for m in mails:
		if not read.has(m):
			n += 1
	return n

func stage() -> String:
	if not has("decoded"): return "cipher"
	if not has("parkovka"): return "price"
	if not has("optika_pass"): return "log"
	if not has("optika"): return "route"
	if not has("arhiv"): return "lock"
	return "final"

func apply_volume() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))

func reset() -> void:
	flags = {}
	mails = []
	read = {}
	notes = ""
	save_game()

func save_game() -> void:
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"flags": flags, "mails": mails, "read": read,
			"notes": notes, "volume": volume, "scanlines": scanlines}))

func load_game() -> void:
	if not FileAccess.file_exists(save_path):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not d is Dictionary:
		return
	flags = d.get("flags", {})
	mails = d.get("mails", [])
	read = d.get("read", {})
	notes = d.get("notes", "")
	volume = d.get("volume", 0.8)
	scanlines = d.get("scanlines", true)
	# Письмо, которое не успело прийти до выхода из игры.
	for k in MAIL_AFTER:
		if flags.has(k) and not MAIL_AFTER[k] in mails:
			mails.append(MAIL_AFTER[k])
