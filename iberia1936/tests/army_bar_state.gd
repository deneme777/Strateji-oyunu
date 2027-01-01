extends SceneTree
## Alt panel (general / ordular) DURUM testi: saldiri emri, durdur, YZ gorusu, kayit/yukleme.
##   godot --headless --path . --script tests/army_bar_state.gd

const NAC := 2

var fails: int = 0

func _check(ok: bool, what: String) -> void:
	print(("  OK    " if ok else "  HATA  ") + what)
	if not ok:
		fails += 1

func _init() -> void:
	var ws := load("res://src/sim/world.gd")
	var world = ws.new()
	world.load_data("iberia")
	world.player_side = NAC
	var aid: int = -1
	for k in world.armies.keys():
		if int(world.armies[k]["side"]) == NAC and world.army_units(int(k)).size() > 0:
			aid = int(k)
			break
	_check(aid != -1, "NAC ordusu bulundu")
	if aid == -1:
		quit(1)
		return
	_check(not world.army_attack_on(aid), "baslangicta saldiri emri yok (durdur kutusu dolu)")
	_check(world.army_verdict(aid) == world.VERDICT_NONE, "baslangicta YZ gorusu yok")
	# saldiri emri ver / durdur
	world.cmd_army_attack(aid, true)
	_check(world.army_attack_on(aid), "saldiri emri verildi")
	var u = world.army_units(aid)[0]
	u.attack_target = world.provs.size() - 1
	u.path = [u.prov]
	world.cmd_army_stop_attack(aid)
	_check(not world.army_attack_on(aid), "durdur: emir kalkti")
	_check(u.attack_target == -1 and u.path.is_empty(), "durdur: saldiran birligin saldirisi kesildi")
	# YZ gorusu
	world.cmd_army_set_verdict(aid, world.VERDICT_RISKY)
	_check(world.army_verdict(aid) == world.VERDICT_RISKY, "YZ gorusu: riskli")
	world.cmd_army_set_verdict(aid, 9)
	_check(world.army_verdict(aid) == world.VERDICT_RISKY, "gecersiz gorus yok sayildi")
	# kayit / yukleme: durumlar korunmali
	world.cmd_army_attack(aid, true)
	world.cmd_army_set_verdict(aid, world.VERDICT_BAD)
	_check(world.save_game(), "oyun kaydedildi")
	var w2 = ws.new()
	w2.load_data("iberia")
	w2.player_side = NAC
	_check(w2.load_game(), "kayit yuklendi")
	_check(w2.army_attack_on(aid), "yukleme sonrasi saldiri emri korundu")
	_check(w2.army_verdict(aid) == world.VERDICT_BAD, "yukleme sonrasi YZ gorusu korundu")
	# yeni ordu varsayilanlari
	var ids: Array = []
	for us in world.army_units(aid):
		ids.append(us.id)
	var nid: int = world.cmd_create_army(ids.slice(0, 1), NAC)
	_check(nid != -1 and not world.army_attack_on(nid) and world.army_verdict(nid) == world.VERDICT_NONE, "yeni ordu temiz durumla baslar")
	print("ARMY BAR DURUM TESTI: ", "BASARILI" if fails == 0 else "SORUN VAR (%d)" % fails)
	quit(0 if fails == 0 else 1)
