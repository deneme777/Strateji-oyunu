extends SceneTree
## Alt panel (general / ordular) ARAYUZ testi: yerlesim, dokunma isabeti, sinyaller, kaydirma.
## Cizim komutlari da calisir (hata olursa konsolda gorunur).
##   godot --headless --path . --script tests/army_bar_ui.gd

const ArmyBar := preload("res://src/ui/army_bar/army_bar.gd")
const BarTheme := preload("res://src/ui/army_bar/bar_theme.gd")

var fails: int = 0
var got: Dictionary = {"army": -1, "stop": -1, "attack": -1, "verdict": -1, "new": 0, "line": 0, "off": 0}

func _check(ok: bool, what: String) -> void:
	print(("  OK    " if ok else "  HATA  ") + what)
	if not ok:
		fails += 1

func _mk(id: int, nm: String, n: int, col: Color, atk: bool, ver: int) -> Dictionary:
	return {"id": id, "name": nm, "general": "", "has_general": false, "units": n, "color": col,
		"attack": atk, "verdict": ver}

func _click(ctrl: Control, pos: Vector2) -> void:
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = pos
	ctrl._gui_input(down)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = pos
	ctrl._gui_input(up)

func _on_line() -> void:
	got["line"] = int(got["line"]) + 1

func _on_off() -> void:
	got["off"] = int(got["off"]) + 1

func _initialize() -> void:
	var holder := Control.new()
	holder.size = Vector2(1280.0, 720.0)
	root.add_child(holder)
	var bar = ArmyBar.new()
	holder.add_child(bar)
	bar.army_pressed.connect(func(a: int): got["army"] = a)
	bar.stop_pressed.connect(func(a: int): got["stop"] = a)
	bar.attack_pressed.connect(func(a: int): got["attack"] = a)
	bar.verdict_pressed.connect(func(a: int): got["verdict"] = a)
	bar.new_pressed.connect(func(): got["new"] = int(got["new"]) + 1)
	bar.line_pressed.connect(_on_line)
	bar.offense_pressed.connect(_on_off)

	var list: Array = [
		_mk(1, "1. Ordu", 12, Color(1.0, 0.83, 0.0), false, BarTheme.V_NONE),
		_mk(2, "2. Ordu", 9, Color(0.0, 0.9, 1.0), true, BarTheme.V_GOOD),
		_mk(3, "3. Ordu", 7, Color(1.0, 0.24, 0.94), false, BarTheme.V_RISKY),
		_mk(4, "4. Ordu", 14, Color(0.49, 1.0, 0.0), true, BarTheme.V_BAD)]
	bar.set_data(list, 2, 700.0, true, true, false)
	await process_frame
	await process_frame
	var row = bar.row
	var step: float = BarTheme.CARD_W + BarTheme.CARD_GAP
	_check(bar.strip.visible, "plan seridi (strip_on) gorunur")
	_check(row.cards.size() == 4, "4 kart")
	_check(is_equal_approx(row.content_width(), 4.0 * step + BarTheme.PLUS_W), "icerik genisligi = 4 kart + arti")
	_check(row.size.x >= BarTheme.PLUS_W and row.size.y >= BarTheme.CARD_H, "satir boyutu kart yuksekligini karsilar")
	# dokunma isabeti (kart 1 = ikinci kart; ordu id 2)
	var x1: float = step
	_click(row, Vector2(x1 + 15.0, 18.0))
	_check(int(got["stop"]) == 2, "kare (durdur) -> ordu 2")
	_click(row, Vector2(x1 + 52.0, 18.0))
	_check(int(got["verdict"]) == 2, "YZ gorusu simgesi -> ordu 2")
	_click(row, Vector2(x1 + 95.0, 18.0))
	_check(int(got["attack"]) == 2, "saldiri oku -> ordu 2")
	_click(row, Vector2(x1 + 58.0, 75.0))
	_check(int(got["army"]) == 2, "kart govdesi -> ordu 2")
	_click(row, Vector2(4.0 * step + 20.0, 50.0))
	_check(int(got["new"]) == 1, "+ karti -> yeni ordu")
	_click(row, Vector2(4.0 * step - 3.0, 50.0))
	_check(int(got["army"]) == 2 and int(got["new"]) == 1, "kartlar arasi bosluk dokunusu yutar")
	# plan seridi: 1. hucre = savunma hatti dugmesi
	var strip = bar.strip
	_click(strip, Vector2(BarTheme.STRIP_PAD + 17.0, BarTheme.STRIP_PAD + 15.0))
	_check(int(got["line"]) == 1, "savunma hatti dugmesi -> line_pressed")
	_click(strip, Vector2(BarTheme.STRIP_PAD + BarTheme.SLOT_W + BarTheme.SLOT_GAP + 17.0, BarTheme.STRIP_PAD + 15.0))
	_check(int(got["off"]) == 1 and int(got["line"]) == 1, "2. hucre = ofansif hat dugmesi -> offense_pressed")
	var st_n: Array = [0]
	strip.stance_pressed.connect(func(): st_n[0] += 1)
	_click(strip, Vector2(BarTheme.STRIP_PAD + 2.0 * (BarTheme.SLOT_W + BarTheme.SLOT_GAP) + 17.0, BarTheme.STRIP_PAD + 15.0))
	_check(st_n[0] == 1 and int(got["off"]) == 1 and int(got["line"]) == 1, "3. hucre = tarz dugmesi -> stance_pressed")
	_click(strip, Vector2(BarTheme.STRIP_PAD + 3.0 * (BarTheme.SLOT_W + BarTheme.SLOT_GAP) + 17.0, BarTheme.STRIP_PAD + 15.0))
	_check(st_n[0] == 1 and int(got["off"]) == 1 and int(got["line"]) == 1, "4. hucre = cep temizleme (diger sinyaller uretmez)")
	# kurulu (armed) gorunumu ve serit gizleme
	bar.set_data(list, 2, 700.0, true, true, true, true)
	await process_frame
	_check(strip.armed and strip.armed_off, "hat cizim modlari acikken dugmeler kurulu")
	bar.set_data(list, -1, 700.0, true, false, false)
	await process_frame
	_check(not strip.visible and not strip.armed and not strip.armed_off, "secim yokken plan seridi gizli")
	# dar alan: kaydirma
	for i in range(5, 12):
		list.append(_mk(i, "%d. Ordu" % i, 8, Color(0.5, 0.5, 1.0), false, BarTheme.V_NONE))
	bar.set_data(list, 1, 380.0, true, false, false)
	await process_frame
	await process_frame
	_check(row.max_scroll() > 0.0, "kartlar sigmayinca kaydirma var")
	row.scroll_x = row.max_scroll()
	row.queue_redraw()
	await process_frame
	_check(row.scroll_x == row.max_scroll(), "sona kaydirma")
	print("ARMY BAR ARAYUZ TESTI: ", "BASARILI" if fails == 0 else "SORUN VAR (%d)" % fails)
	quit(0 if fails == 0 else 1)
