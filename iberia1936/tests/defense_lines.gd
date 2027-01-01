extends SceneTree
## Savunma hatti testi (west senaryosu): sinir gruplari, hat kurma, esit dagilim, kendi topraktan yurume,
## savas ilaninda uzamama, birakma, kayit/yukleme ve YZ hatlari.
##   godot --headless --path . --script tests/defense_lines.gd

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
	var D := load("res://src/sim/defense.gd")
	world = ws.new()
	world.load_data("west")
	world.player_side = NAC
	# 1) sinir gruplari
	var g: Dictionary = D.border_groups(world, NAC)
	_check(g.has("FRA") and bool(g["FRA"]["hostile"]), "Almanya: Fransa siniri dusman grubu")
	_check(g.has("NED") and g.has("BEL") and g.has("LUX"), "Almanya: tarafsiz Benelux sinir gruplari var (onceden hat cizilebilir)")
	_check(not g.has("OUT"), "kalici bloke (disari) sinir grubu sayilmaz")
	var fra: Array = g["FRA"]["provs"]
	var ok_all: bool = fra.size() > 0
	for p in fra:
		if int(world.ctrl[p]) != NAC or D.facing(world, p, NAC).is_empty():
			ok_all = false
	_check(ok_all, "Fransa siniri illeri kendi topragimiz ve gercekten sinirda (%d il)" % fra.size())
	# 2) 24 birlikle Fransa oto hatti
	var ids: Array = []
	for u in world.divisions.values():
		if u.side == NAC and u.alive and not u.embarked:
			ids.append(u.id)
			if ids.size() == 24:
				break
	var res: Dictionary = world.cmd_line_create(ids, fra, "auto", "FRA")
	_check(bool(res["ok"]), "oto hat kuruldu: " + String(res.get("msg", "")))
	var lid: int = int(res["id"])
	var L: Dictionary = world.def_lines[lid]
	var counts: Dictionary = {}
	for uid in L["slot"].keys():
		var pp: int = int(L["slot"][uid])
		counts[pp] = int(counts.get(pp, 0)) + 1
	var mn: int = 999
	var mx: int = 0
	for p2 in fra:
		var c: int = int(counts.get(int(p2), 0))
		mn = mini(mn, c)
		mx = maxi(mx, c)
	_check(L["slot"].size() == ids.size(), "tum birliklere slot atandi")
	# v0.46.14: plan_slots artik katilim da olsa tahkimatli illere +1 (v0.37 Maginot kurali)
	# ve yuksek baskili illere +1 (v0.39 Maastricht kurali) verir; tum birliklere slot
	# cikmasi ve 1..AI_STACK_CAP araliginda kalmasi denetlenir.
	_check(mn >= 1, "hicbir il bos kalmadi (en az %d)" % mn)
	_check(mx - mn <= 2, "dagilim tasarim kurallarina uygun (en az %d, en cok %d)" % [mn, mx])
	# 3) 15 gun: birlikler yerine ulasir, hic dusman/tarafsiz topraga girmez
	var outside: int = 0
	for h in range(15 * 24):
		_step(1)
		for uid2 in L["units"]:
			var u2 = world.divisions[int(uid2)]
			if int(world.ctrl[u2.prov]) != NAC:
				outside += 1
	_check(outside == 0, "birlikler hic kendi disindaki topraga girmedi (ihlal: %d)" % outside)
	var arrived: int = 0
	for uid3 in L["units"]:
		if world.divisions[int(uid3)].prov == int(L["slot"][int(uid3)]):
			arrived += 1
	_check(arrived >= int(float(L["units"].size()) * 0.9), "birliklerin cogu slotuna ulasti (%d/%d)" % [arrived, L["units"].size()])
	# 4) Belcika'ya savas ilani hatti uzatmaz; Belcika yeni (hatsiz) sinir grubu olur
	var before: Array = L["provs"].duplicate()
	world._declare_war("BEL", NAC)
	_step(24)
	_check(world.def_lines.has(lid) and world.def_lines[lid]["provs"] == before, "Belcika'ya savas Fransa hattini uzatmadi")
	var g2: Dictionary = D.border_groups(world, NAC)
	_check(g2.has("BEL") and bool(g2["BEL"]["hostile"]), "Belcika simdi dusman sinir grubu: yeni hat cizmek gerekir")
	# 5) birakma / elle emir
	var some: Array = world.def_lines[lid]["units"].slice(0, 4)
	var n0: int = world.def_lines[lid]["units"].size()
	var rel: int = world.cmd_line_release(some)
	_check(rel == 4 and world.def_lines.has(lid) and world.def_lines[lid]["units"].size() == n0 - 4, "4 birlik hattan cikarildi")
	var one: int = int(world.def_lines[lid]["units"][0])
	world.cmd_move([one], int(fra[0]))
	# v0.22: elle emir hattan cikarmaz; birlik hatta bagli kalir ve manuel isaretlenir (emri bitince hatta doner)
	_check(world.line_unit_map().has(one) and world.line_manual.has(one), "elle hareket emri birligi hatta bagladi (manuel)")
	# 5b) ordu-bagli hat: orduya sonradan katilan birlik hatta girer; elle cikarilan geri alinmaz
	var um: Dictionary = world.line_unit_map()
	var army_id: int = -1
	for aid in world.armies.keys():
		if int(world.armies[aid]["side"]) != NAC:
			continue
		var us: Array = world.army_units(int(aid))
		var free_army: bool = us.size() >= 2
		for au in us:
			if um.has(int(au.id)):
				free_army = false
		if free_army:
			army_id = int(aid)
			break
	if army_id == -1:
		print("  (ordu-bagli hat testi atlandi: hatsiz ordu yok)")
	else:
		var aids: Array = []
		for au2 in world.army_units(army_id):
			aids.append(au2.id)
		var r2: Dictionary = world.cmd_line_create(aids, g2["BEL"]["provs"], "auto", "BEL")
		_check(bool(r2["ok"]) and int(world.def_lines[int(r2["id"])]["army"]) == army_id, "ordunun tamami secilince hat orduya baglandi")
		var newbie: int = -1
		for u3 in world.divisions.values():
			# v0.22: line_free'deki birlikler elle cikarilmistir; ordu esitlemesi onleri geri almaz
			if u3.side == NAC and u3.army != army_id and not world.line_unit_map().has(int(u3.id)) and not world.line_free.has(int(u3.id)) and not u3.embarked:
				newbie = int(u3.id)
				break
		if newbie != -1:
			world.cmd_join_army(army_id, [newbie])
			D.tick(world)
			_check(world.line_unit_map().has(newbie), "orduya sonradan katilan birlik hatta girdi")
			world.cmd_line_release([newbie])   # v0.22: kalici cikis = Hattan cikar (elle emir degil)
			D.tick(world)
			_check(not world.line_unit_map().has(newbie), "hattandan cikarilan birlik ordu esitlemesiyle geri alinmadi")
	# 6) kayit / yukleme
	_check(world.save_game(), "oyun kaydedildi")
	var w2 = ws.new()
	w2.load_data("west")
	w2.player_side = NAC
	_check(w2.load_game(), "kayit yuklendi")
	_check(w2.def_lines.size() == world.def_lines.size() and w2.def_lines.has(lid), "hat sayisi korundu")
	_check(w2.def_lines[lid]["provs"] == world.def_lines[lid]["provs"], "hat illeri korundu")
	_check(w2.def_lines[lid]["units"].size() == world.def_lines[lid]["units"].size(), "hat birlikleri korundu")
	_check(w2.next_line_id == world.next_line_id, "sonraki hat kimligi korundu")
	# 7) YZ hatlari (Fransa)
	var w3 = ws.new()
	w3.load_data("west")
	w3.player_side = NAC
	var made: int = D.ai_plan(w3, REP)
	var lines: Array = w3.lines_of_side(REP)
	_check(made >= 1 and lines.size() >= 1, "YZ (Fransa) hat cizdi (%d)" % lines.size())
	var ger_cov: bool = false
	var ai_units: int = 0
	for ln in lines:
		if String(ln["country"]) == "GER":
			ger_cov = true
		ai_units += ln["units"].size()
	_check(ger_cov, "YZ Alman sinirina hat cizdi")
	_check(ai_units > 0 and ai_units <= w3.count_units(REP), "YZ hatlarindaki birlik sayisi gecerli (%d)" % ai_units)
	var nb: int = w3.def_lines.size()
	D.ai_plan(w3, REP)
	_check(w3.def_lines.size() == nb, "YZ ikinci cagrida ayni siniri tekrar cizmez")
	# 8) YZ (Almanya): dusman + tarafsiz sinirlar
	var w4 = ws.new()
	w4.load_data("west")
	w4.player_side = REP
	var made4: int = D.ai_plan(w4, NAC)
	var tags: Dictionary = {}
	for ln2 in w4.lines_of_side(NAC):
		tags[String(ln2["country"])] = true
	_check(made4 >= 1 and tags.has("FRA"), "YZ (Almanya) Fransa sinirina hat cizdi")
	# 9) v0.22: elle emir hattan cikarmaz; emri biten birlik hatta döner
	var w5 = ws.new()
	w5.load_data("west")
	w5.player_side = NAC
	var g5: Dictionary = D.border_groups(w5, NAC)
	var fra5: Array = g5["FRA"]["provs"]
	var ids5: Array = []
	for u6 in w5.divisions.values():
		if u6.side == NAC and u6.alive and not u6.embarked:
			ids5.append(u6.id)
			if ids5.size() == 8:
				break
	var r5: Dictionary = w5.cmd_line_create(ids5, fra5, "auto", "FRA")
	_check(bool(r5["ok"]), "v0.22: hat takibi testi icin hat kuruldu: " + String(r5.get("msg", "")))
	var L5: Dictionary = w5.def_lines[int(r5["id"])]
	# dusman (Fransa) sinir ili sec: hat bolgesine komsu HERHANGI bir REP ili (savunucular sonra tahliye edilir)
	var hedef: int = -1
	for p7 in fra5:
		for nb7 in w5.provs[int(p7)]["neighbors"]:
			if int(w5.ctrl[int(nb7)]) == REP and not w5.provs[int(nb7)]["blocked"]:
				hedef = int(nb7)
				break
		if hedef != -1:
			break
	_check(hedef != -1, "v0.22: test icin dusman sinir ili bulundu")
	# hedefteki dusman birliklerini baska bir REP iline tasi (muharebe kurmadan ele gecirme testi)
	var siginak: int = -1
	for p8 in range(1, w5.provs.size()):
		if int(w5.ctrl[p8]) == REP and p8 != hedef and not w5.provs[p8]["blocked"]:
			siginak = p8
			break
	_check(siginak != -1, "v0.22: tahliye siginagi bulundu")
	if hedef != -1 and siginak != -1:
		for did in w5.prov_units[hedef].duplicate():
			var dv8 = w5.divisions[int(did)]
			w5._enter(dv8, siginak)
		var u7 = w5.divisions[int(L5["units"][0])]
		w5.cmd_move([int(u7.id)], hedef)
		_check(bool(w5.line_unit_map().has(int(u7.id))), "v0.22: elle emir alan birlik hattan CIKMADI")
		_check(bool(w5.line_manual.has(int(u7.id))), "v0.22: elle emirli birlik manuel isaretlendi")
		w5._enter(u7, hedef)   # ilerleme: birlik dusman iline girdi
		w5._update_control()   # kontrol degisimi + on_captures (hat takibi)
		_check(int(w5.ctrl[hedef]) == NAC, "v0.22: dusman ili ele gecirildi")
		_check(L5["provs"].has(hedef), "v0.22: ele gecirilen il savunma hattina eklendi")
		w5.cmd_stop([int(u7.id)])
		D.tick(w5)
		_check(not w5.line_manual.has(int(u7.id)), "v0.22: emri biten birlik manuel listesinden cikti")
		_check(bool(w5.line_unit_map().has(int(u7.id))), "v0.22: emri biten birlik hatta kaldi")
		# 10) v0.22: cephe olmayan (iceride kalan) bolge hattan duser
		var ic: int = -1
		for p9 in L5["provs"]:
			if int(p9) != hedef and D.facing(w5, int(p9), NAC).is_empty():
				ic = int(p9)
				break
		if ic == -1:
			# tum eski bolgeler hala cepheyse test edilecek ic bolge yok (senaryo bagimli) - gec
			print("  (not   ) iceride kalan bolge senaryosu yok, budama testi gecildi")
		else:
			D.tick(w5)
			_check(not w5.def_lines[int(r5["id"])]["provs"].has(ic), "v0.22: cephe olmayan bolge hattan dustu")
	print("SAVUNMA HATTI TESTI: ", "BASARILI" if fails == 0 else "SORUN VAR (%d)" % fails)
	quit(0 if fails == 0 else 1)
