extends SceneTree
## v0.28 testi (west): savas gunlugu dolar, ozet tamdan kisadir, kayitta korunur.
##   godot --headless --path . --script tests/journal.gd

var fails: int = 0

func _check(ok: bool, what: String) -> void:
	print(("  OK    " if ok else "  HATA  ") + what)
	if not ok:
		fails += 1

func _init() -> void:
	var ws := load("res://src/sim/world.gd")
	var world = ws.new()
	world.load_data("west")
	world.player_side = 1   # Fransa: Almanya YZ saldirir
	for i in range(24 * 60):
		if not world.pending_event.is_empty():
			world.resolve_event(0)
		world.step_hour()
	var tags: Dictionary = {}
	for line in world.journal:
		tags[String(line).substr(0, 1)] = true
	for t in ["M", "K", "E", "G", "O", "Y"]:
		_check(tags.has(t), "gunlukte %s satiri var" % t)
	var full: String = world.journal_text(true)
	var short: String = world.journal_text(false)
	_check(short.length() < full.length(), "ozet daha kisa (%d < %d karakter)" % [short.length(), full.length()])
	_check(world.save_game(), "kaydedildi")
	var w2 = ws.new()
	w2.load_data("west")
	_check(w2.load_game() and w2.journal.size() == world.journal.size(), "gunluk kayittan yuklendi")
	print("GUNLUK TESTI: ", "BASARILI" if fails == 0 else "SORUN VAR (%d)" % fails)
	quit(0 if fails == 0 else 1)
