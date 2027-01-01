extends SceneTree
## v0.50 gerileme testi: kullanıcının ana senaryosu — Türkiye ile oyna, Irak'a gerekçe
## oluştur, savaş ilan et, işgal et, barış konferansında TÜM eyaletleri ilhak et.
## Ayrıca v0.50 yeni: kapitülasyon ganimeti (teçhizat) devreye girmeli.
##   godot --headless --path . --script tests/turkiye_irak_e2e.gd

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

func _init() -> void:
	var ws := load("res://src/sim/world.gd")
	world = ws.new()
	world.load_data("europe")
	var r0: Dictionary = world.cmd_play_as_country("TUR")
	_check(bool(r0.get("ok", false)), "Türkiye olarak başlandı: %s" % String(r0.get("msg", "")))
	world.player_side = REP

	# --- 1) savaş gerekçesi ---
	var pp_need: float = float(world.pp[REP])
	world.pp[REP] = maxi(30.0, pp_need)
	var j: Dictionary = world.diplo_action("IRQ", "justify")
	_check(bool(j.get("ok", false)), "gerekçe başlatıldı: %s" % String(j.get("msg", "")))
	_check(int(world.diplo["IRQ"]["justify_days"]) == 45, "gerekçe 45 gün sürecek")
	# gerekçe hazırlanırken yaşanan gecikme: kullanıcının bildirdiği 5-10 sn takılma buradaydı
	var t0: int = Time.get_ticks_msec()
	var worst_day: int = 0
	for d in range(45):
		var td: int = Time.get_ticks_msec()
		_step(24)
		var el: int = Time.get_ticks_msec() - td
		if el > worst_day:
			worst_day = el
	var just_ms: int = Time.get_ticks_msec() - t0
	_check(bool(world.diplo["IRQ"]["war_goal"]), "45 gün sonra gerekçe hazır")
	_check(worst_day < 2000, "gerekçe döneminde en kötü gün < 2 sn (%d ms)" % worst_day)
	print("       45 gün toplam %d ms (ort %.0f ms/gün)" % [just_ms, float(just_ms) / 45.0])

	# --- 2) savaş ilanı ---
	var dw: Dictionary = world.diplo_action("IRQ", "declare_war")
	_check(bool(dw.get("ok", false)), "savaş ilanı: %s" % String(dw.get("msg", "")))
	_check(String(world.diplo["IRQ"]["status"]) == "savaş", "Irak savaşta")

	# --- 3) işgal: Türk tümenlerini her gün Irak'a doğru yürüt ---
	var irq_provs: Array = world.country_provs.get("IRQ", [])
	_check(irq_provs.size() > 20, "Irak il listesi hazır (n=%d)" % irq_provs.size())
	var eq_before: float = float(world.sides[REP]["equipment"])
	var t1: int = Time.get_ticks_msec()
	var war_worst: int = 0
	var days: int = 0
	var cap_day: int = -1
	while days < 240 and not world.pending_peace_conf:
		var td2: int = Time.get_ticks_msec()
		# boş Türk birliklerini en yakın Irak iline yolla
		var targets: Array = []
		for p in irq_provs:
			if int(world.ctrl[int(p)]) != REP:
				targets.append(int(p))
		if targets.is_empty():
			_step(24)
			days += 1
			continue
		var movers: Array = []
		for u in world.divisions.values():
			if u.side == REP and u.nation == "" and u.alive and not u.embarked and u.path.is_empty() and u.attack_target == -1 and u.support_target == -1:
				movers.append(u)
		for u2 in movers:
			var best: int = -1
			var bd: float = 1.0e18
			for tp in targets:
				var dist: float = (world.provs[int(u2.prov)]["label"] - world.provs[int(tp)]["label"]).length()
				if dist < bd:
					bd = dist
					best = int(tp)
			if best != -1:
				world.cmd_move([u2.id], best)
		_step(24)
		days += 1
		var el2: int = Time.get_ticks_msec() - td2
		if el2 > war_worst:
			war_worst = el2
		if cap_day == -1 and bool(world.country_capitulated.get("IRQ", false)):
			cap_day = days
	var war_ms: int = Time.get_ticks_msec() - t1
	_check(world.pending_peace_conf, "Irak düşdü ve barış konferansı açıldı (%d günde)" % days)
	_check(cap_day != -1, "Irak kapitüle oldu (gün %d)" % cap_day)
	_check(war_worst < 2500, "savaşta en kötü gün < 2,5 sn (%d ms)" % war_worst)
	print("       savaş %d gün, toplam %d ms (ort %.0f ms/gün)" % [days, war_ms, float(war_ms) / maxf(1.0, float(days))])
	# v0.50: kapitülasyon ganimeti — Irak şehirleri işgal altındayken teçhizat gelmeli
	var eq_after: float = float(world.sides[REP]["equipment"])
	_check(eq_after > eq_before, "kapitülasyon ganimeti teçhizat getirdi (%+.0f)" % (eq_after - eq_before))

	# --- 4) barış konferansı: tüm Irak eyaletlerini ilhak et ---
	var irq_states: Array = []
	for sid in world.states.keys():
		if String(world.states[sid].get("country", "")) == "IRQ":
			irq_states.append(String(sid))
	var listed: int = 0
	for sid2 in irq_states:
		var tog: Dictionary = world.peace_toggle_demand(sid2, "take")
		if bool(tog.get("ok", false)):
			listed += 1
	_check(listed == irq_states.size(), "bütün Irak eyaletleri talep edilebildi (%d/%d)" % [listed, irq_states.size()])
	var conf: Dictionary = world.peace_confirm_all()
	_check(bool(conf.get("ok", false)), "konferans imzalandı: %s" % String(conf.get("msg", "")))
	var annexed: int = 0
	var colored: int = 0
	for p2 in irq_provs:
		if int(world.ctrl[int(p2)]) == REP and int(world.annex_provs[int(p2)]) == REP:
			annexed += 1
		if String(world.start_ctrl[int(p2)]) == "REP":
			colored += 1
	_check(annexed == irq_provs.size(), "TÜM Irak illeri ilhak edildi (%d/%d)" % [annexed, irq_provs.size()])
	_check(colored == irq_provs.size(), "ilhak rengi kalıcı (start_ctrl=REP %d/%d)" % [colored, irq_provs.size()])
	_check(String(world.diplo["IRQ"]["status"]) == "barış", "Irak'la barış imzalandı")
	# ilhak kayitta kalmali
	world.save_game()
	world.load_data("europe")
	world.cmd_play_as_country("TUR")
	world.load_game()
	var annexed2: int = 0
	for p3 in irq_provs:
		if int(world.ctrl[int(p3)]) == REP and int(world.annex_provs[int(p3)]) == REP:
			annexed2 += 1
	_check(annexed2 == irq_provs.size(), "ilhak kayıt/yüklemeyi atladı (%d/%d)" % [annexed2, irq_provs.size()])

	print("")
	if fails == 0:
		print("TÜRKIYE-IRAK E2E TESTI: BASARILI")
	else:
		print("TÜRKIYE-IRAK E2E TESTI: %d HATA" % fails)
	quit(0 if fails == 0 else 1)
