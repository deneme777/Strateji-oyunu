extends SceneTree
## v0.50 testi: fork'tan port edilen sistemlerin sim-duzeyi dogrulamasi.
##  1) Ordu disiplini: ordusuz (yeni egitilen) YZ tumeni orduya katilir
##  2) Egitim disiplini: _ai_may_train kapilari (insan gucu tabani, esik, bosta birlik)
##  3) "Yerinde kal" emri: hareket kesilir, yeni emir kaldirir
##  4) Orantili takviye: iade kurulus maliyetiyle orantili
##  5) Egitim iptali: kaynaklar geri doner
##  6) Batı 1940 "Orak Darbesi": 10 Mayis'ta faz 1, mizrak kol planlari, kanat hatti,
##     faz ilerlemesi; koridor kayit/yuklemede kalici
##   godot --headless --path . --script tests/fork_port.gd

const REP := 1
const NAC := 2

var fails: int = 0
var world

func _check(ok: bool, what: String) -> void:
	print(("  OK    " if ok else "  HATA  ") + what)
	if not ok:
		fails += 1

func _step(hours: int) -> void:
	for i in range(hours):
		if not world.pending_event.is_empty():
			world.resolve_event(0)
		world.step_hour()

func _idle_count(side: int) -> int:
	var in_line: Dictionary = load("res://src/sim/defense.gd").unit_lines(world)
	var idle: int = 0
	for u in world.divisions.values():
		if u.side != side or u.nation != "" or not u.alive or u.embarked or in_line.has(u.id) or world.off_units.has(u.id) or u.hold:
			continue
		var near_foe: bool = false
		for nb in world.provs[u.prov]["neighbors"]:
			if int(world.ctrl[int(nb)]) == world.other(side):
				near_foe = true
				break
		if not near_foe:
			idle += 1
	return idle

func _init() -> void:
	var ws := load("res://src/sim/world.gd")
	var O := load("res://src/sim/offense.gd")
	world = ws.new()

	# ---------- 1) ordu disiplini ----------
	world.load_data("west")
	world.player_side = REP
	var removable: Array = []
	for u in world.divisions.values():
		if u.side == NAC and u.nation == "" and u.alive and not u.embarked and u.army != -1 and removable.size() < 20:
			removable.append(u.id)
	world.cmd_remove_from_army(removable)
	_check(removable.size() == 20, "20 tumen ordusuz birakildi")
	world._ai_assign_armies(NAC)
	var kalan: int = 0
	for id0 in removable:
		if world.divisions[id0].army == -1:
			kalan += 1
	_check(kalan == 0, "YZ ordusuz tumenleri orduya atadi (kalan=%d)" % kalan)
	var spear_bias_ok: bool = true
	world.ai_strat["phase"] = 1
	world.cmd_remove_from_army(removable)
	world._ai_assign_armies(NAC)
	var pz: Array = []
	for aid in world.armies.keys():
		if world.meta.get("ai_strategy", {}).get("spear", []).has(String(world.armies[aid].get("key", ""))):
			pz.append(int(aid))
	var pz_n: int = 0
	for id1 in removable:
		if world.divisions[id1].army in pz:
			pz_n += 1
	_check(pz_n > 0, "faz 1'de ordusuz tumenler mizrak koluna oncelikli (%d/20)" % pz_n)

	# ---------- 2) egitim disiplini ----------
	world.load_data("west")
	world.player_side = REP
	_step(24 * 6)   # hatlar kurulsun, dengeleme bostakileri hatlara dagitsin
	var idle: int = _idle_count(NAC)
	var mp0: float = float(world.manpower[NAC])
	world.trained_total[NAC] = 0
	var expect_base: bool = idle < 8
	_check(world._ai_may_train(NAC) == expect_base, "egitim izni bosta birlik sayisina bagli (bosta=%d, izin=%s)" % [idle, str(expect_base)])
	world.manpower[NAC] = 1.0
	_check(not world._ai_may_train(NAC), "insan gucu tabana dusmusken egitmez")
	world.manpower[NAC] = mp0
	world.trained_total[NAC] = 8
	_check(not world._ai_may_train(NAC), "senaryo esigi (8) dolunca egitmez")
	world.trained_total[NAC] = 0
	var q0: float = float(world.sides[NAC]["equipment"])
	var man0: float = float(world.manpower[NAC])
	var cheapest: String = ""
	var cc: float = 1.0e9
	for tpl in world.sides[NAC]["trainable"]:
		if world.train_eq_type(tpl) != "inf":
			continue
		var c: float = float(world.templates[tpl]["cost"])
		if c < cc:
			cc = c
			cheapest = tpl
	world.cmd_queue_train(NAC, cheapest)
	_check(world.sides[NAC]["train"].size() == 1, "egitim siraya girdi")
	var eq_after: float = float(world.sides[NAC]["equipment"])
	world.cmd_cancel_train(NAC, 0)
	_check(world.sides[NAC]["train"].is_empty(), "egitim iptali sirayi bosaltti")
	_check(absf(float(world.sides[NAC]["equipment"]) - eq_after - cc) < 0.001, "iptalde teçhizat geri dondu")
	_check(absf(float(world.manpower[NAC]) - man0) < 0.001, "iptalde insan gucu geri dondu")
	_check(absf(eq_after - (q0 - cc)) < 0.001, "egitim teçhizati kilitledi")

	# ---------- 3) yerinde kal ----------
	world.load_data("west")
	world.player_side = NAC
	var mine: Array = []
	for u in world.divisions.values():
		if u.side == NAC and u.nation == "" and u.alive and not u.embarked and mine.size() < 3:
			mine.append(u.id)
	var tgt: int = int(world.sides[NAC]["capital"])
	world.cmd_move(mine, tgt)
	var moving: int = 0
	for id2 in mine:
		if not world.divisions[id2].path.is_empty():
			moving += 1
	_check(moving > 0, "hareket emri verildi (yolda=%d)" % moving)
	var held: int = world.cmd_hold(mine)
	var still: bool = true
	for id3 in mine:
		var u4 = world.divisions[id3]
		if not u4.path.is_empty() or u4.attack_target != -1 or u4.support_target != -1 or not u4.hold:
			still = false
	_check(held == 3 and still, "yerinde kal emri hareketi kesti")
	# hold'lu birlik taarruz order_tick'ine giremez
	var O2 := O
	var plan_res: Dictionary = world.cmd_offense_plan(world.army_of_selection(mine, NAC), [tgt])
	world.cmd_move(mine, tgt)
	var hold_cleared: bool = true
	for id4 in mine:
		if world.divisions[id4].hold:
			hold_cleared = false
	_check(hold_cleared, "yeni hareket emri hold'u kaldirir")

	# ---------- 4) orantili takviye ----------
	world = ws.new()   # taze dunya: onceki bolumlerin YZ emirleri birlikleri mesgul etmesin
	world.load_data("west")
	world.player_side = REP
	var hu = null
	for u in world.divisions.values():
		if u.side == NAC and u.nation == "" and u.alive and not u.embarked:
			hu = u
			break
	hu.hp = hu.hp_max - 2.0
	hu.last_fight = -1000
	hu.supply = 1.0
	hu.path = []
	hu.attack_target = -1
	hu.support_target = -1
	world.manpower[NAC] = 0.0
	var hp0: float = hu.hp
	world._unit_daily()
	_check(absf(hu.hp - hp0) < 0.001, "insan gucu yoksa takviye iyilestirme yapmaz")
	world.manpower[NAC] = 3.0
	var tpl_man: float = float(world.templates.get(hu.tpl, {}).get("man", 50.0))
	var want: float = minf(0.4, hu.hp_max - hu.hp) * tpl_man / maxf(hu.hp_max, 1.0)
	world._unit_daily()
	var spent: float = 3.0 - float(world.manpower[NAC])
	_check(spent <= want + 0.001 and hu.hp > hp0, "takviye kurulus maliyetiyle orantili (harcanan=%.2f, pay=%.2f)" % [spent, want])

	# ---------- 6) Orak Darbesi (batı, gozlemci: iki taraf da YZ) ----------
	world = ws.new()
	world.load_data("west")
	world.player_side = 0
	var day_ms: int = 0
	var phases: Array = []
	var guard_line_id: int = -1
	var spear_plan_days: int = 0
	var corridor_peak: int = 0
	var war_days: int = 0
	var sedan_nac: bool = false
	var sedan_pid: int = int(world.city_index.get("Sedan", 0))
	for d in range(105):
		var t0: int = Time.get_ticks_msec()
		_step(24)
		day_ms += Time.get_ticks_msec() - t0
		if world.war_started:
			war_days += 1
		var ph: int = int(world.ai_strat.get("phase", 0))
		if phases.is_empty() or int(phases[phases.size() - 1]) != ph:
			phases.append(ph)
		if guard_line_id == -1 and world.ai_strat.has("guard_line"):
			guard_line_id = int(world.ai_strat["guard_line"])
			_check(guard_line_id > 0 and bool(world.def_lines.get(guard_line_id, {}).get("strat", false)), "kanat koridor hatti 'strat' bayragiyle kuruldu")
		var spear_active: bool = false
		for aid in world.offenses.keys():
			if bool(world.offenses[aid].get("strat", false)):
				spear_active = true
		if spear_active:
			spear_plan_days += 1
		if sedan_pid > 0 and int(world.ctrl[sedan_pid]) == NAC:
			sedan_nac = true
		corridor_peak = maxi(corridor_peak, world.ai_strat.get("corridor", {}).size())
	_check(war_days >= 50, "savas takvimiyle basladi (savas gunu=%d)" % war_days)
	_check(phases.has(1), "savasla faz 1 basladi: %s" % str(phases))
	_check(spear_plan_days >= 5, "mizrak kolu faz 1 boyunca plan yuruttu (gun=%d)" % spear_plan_days)
	_check(corridor_peak > 0, "yarma koridoru olustu (en genis=%d il)" % corridor_peak)
	_check(sedan_nac, "Sedan (1. asama hedefi) alindi")
	_check(int(world.ai_strat.get("phase", 0)) >= 2, "faz ilerledi (faz=%d)" % int(world.ai_strat.get("phase", 0)))
	var avg_day: float = float(day_ms) / 105.0
	_check(avg_day < 1500.0, "gun basina sure makul (%.0f ms)" % avg_day)
	# koridor ve faz kayitta kalmali (gozlemci kaydi engellenmez diye oyuncu tarafini ayarla)
	world.player_side = REP
	var ok_save: bool = world.save_game()
	_check(ok_save, "kayit basarili")
	var corridor_size: int = world.ai_strat.get("corridor", {}).size()
	var phase_saved: int = int(world.ai_strat.get("phase", 0))
	world.load_data("west")
	world.player_side = REP
	world.load_game()
	_check(int(world.ai_strat.get("phase", -1)) == phase_saved, "faz kayit/yuklemede korunur (faz=%d)" % phase_saved)
	_check(world.ai_strat.get("corridor", {}).size() == corridor_size, "koridor kayit/yuklemede korunur (n=%d)" % corridor_size)

	print("")
	if fails == 0:
		print("FORK PORT TESTI: BASARILI")
	else:
		print("FORK PORT TESTI: %d HATA" % fails)
	quit(0 if fails == 0 else 1)
