extends "res://tests/playthrough.gd"
# Обычная скорость: модем, звонок, запись; защита с «человеческой» реакцией
func _ready() -> void:
	Game.save_path = "user://test_real_%d.json" % OS.get_process_id()
	Game.reset()
	main = load("res://main.tscn").instantiate(); add_child(main)
	await w(0.3)
	Game.flags["login"] = true; Game.flags["night3"] = true
	main.sit(1)
	await until(func(): return main.os != null, "загрузка"); print("загрузка, с: ", Time.get_ticks_msec() / 1000.0)
	var os: Desktop = main.os
	if "defense" in OS.get_cmdline_user_args():
		os.launch("defense"); var d: AppGames.Defense = os.apps.defense; d.start()
		while d.running:
			await w(1.1)
			var b := d.procs.filter(func(p): return p.bad)
			if not b.is_empty(): d.kill(b[0])
		print("реакция 1,1 с на процесс, украдено: ", int(d.leak)); ck("защита выиграна", Game.has("defended"))
	else:
		var b: AppBrowser = os.launch("web")
		var t0 := Time.get_ticks_msec()
		await until(func(): return b.url == "lantern.com", "модем"); print("модем, с: ", (Time.get_ticks_msec() - t0) / 1000.0)
		await web("beacon.com")
		t0 = Time.get_ticks_msec()
		await dial("5550147"); print("звонок, с: ", (Time.get_ticks_msec() - t0) / 1000.0)
		var r: AppRadio = os.launch("radio"); r.tune(97.7); await w(2.0); fl("radio977"); os.wins.radio.close()
		var a: AppAudio = os.launch("audio"); a.record(); await w(3.6); fl("hum"); a.toggle(); await w(0.5); ck("играет", a.player.playing)
		ck("письма пришли: " + str(Game.mails), "m1" in Game.mails and "m1b" in Game.mails)
	print("ИТОГ: проверок ок %d, провалов %d" % [n_ok, fails]); get_tree().quit()
