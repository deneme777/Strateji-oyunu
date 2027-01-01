extends SceneTree
## Ofansif (taarruz) hatti testi (west): hedef hatti/koridor genisligi, plan, YZ gorusu, yurutme, savunma hatti
## bozulmaz, durdur, tamamlanma ve kayit/yukleme.
##   godot --headless --path . --script tests/offense_line.gd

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
	var O := load("res://src/sim/offense.gd")
	var D := load("res://src/sim/defense.gd")
	world = ws.new()
	world.load_data("west")
	world.player_side = NAC
	# 1) cephe, hedef hatti ve koridor genisligi
	var front: Array = O.front_enemy(world, NAC)
	_check(front.size() > 0, "Almanya'nin Fransiz cephesi var (%d dusman bolgesi)" % front.size())
	var df: Dictionary = O.bfs_enemy(world, NAC, front)
	var deep: Array = []
	for p in df.keys():
		if int(df[p]) == 4:
			deep.append(int(p))
	deep.sort()
	_check(deep.size() >= 2, "cepheden 4 adim uzakta hedef adaylari var (%d)" % deep.size())
	_check(O.valid_target(world, NAC, int(deep[0])), "dusman bolgesi gecerli hedef")
	var own_p: int = -1
	for p3 in range(1, world.provs.size()):
		if O.own_prov(world, p3, NAC):
			own_p = p3
			break
	_check(own_p != -1 and not O.valid_target(world, NAC, own_p), "kendi topragimiz hedef olamaz")
	var narrow: Dictionary = O.corridor(world, NAC, [int(deep[0])])
	var wide_t: Array = O.target_line(world, NAC, [int(deep[0]), int(deep[deep.size() - 1])])
	var wide: Dictionary = O.corridor(world, NAC, wide_t)
	_check(wide_t.size() > 1, "iki dokunus dusman topragindan gecen kesintisiz hatta birlesti (%d bolge)" % wide_t.size())
	_check(narrow["provs"].size() >= 4 and narrow["provs"].size() <= 12, "dar hedef -> dar koridor (%d)" % narrow["provs"].size())
	_check(wide["provs"].size() > narrow["provs"].size(), "genis hedef -> daha genis koridor (%d > %d)" % [wide["provs"].size(), narrow["provs"].size()])
	_check(narrow["edge"].size() >= 1 and wide["edge"].size() >= narrow["edge"].size(), "genis hat daha genis cepheden saldirir")
	# 2) 12 birlikli ordu + savunma hatti
	# v0.46.14: v0.33'ten beri her birlik bir orduya bagli gelir; once 12 birligi
	# ordusundan ayir, sonra yeni ordu kur. Mekanik testi oldugu icin en guclu 12
	# birlik secilir (saf piyadeyle v0.44+ Maginot garnizonlari 60 gunde kirilmaz).
	var pool: Array = []
	for u in world.divisions.values():
		if u.side == NAC and u.alive and not u.embarked:
			pool.append(u)
	pool.sort_custom(func(a, b): return a.atk > b.atk)
	var ids: Array = []
	for u2 in pool:
		ids.append(u2.id)
		if ids.size() == 12:
			break
	world.cmd_remove_from_army(ids)
	var aid: int = world.cmd_create_army(ids, NAC)
	_check(world.armies.has(aid) and world.army_units(aid).size() == ids.size(), "12 birlikli ordu kuruldu")
	if not world.armies.has(aid):
		print("offense_line: kurulum basarisiz, test durduruldu")
		quit(1)
		return
	var fra: Array = D.auto_provs(world, NAC, "FRA")
	var dres: Dictionary = world.cmd_line_create(ids, fra, "auto", "FRA")
	_check(bool(dres["ok"]), "ordu savunma hattina atandi")
	if not bool(dres["ok"]):
		print("offense_line: hat kurulumu basarisiz (" + String(dres.get("msg", "")) + "), test durduruldu")
		quit(1)
		return
	var lid: int = int(dres["id"])
	_step(24 * 6)
	# 3) plan: dar hedef
	var res: Dictionary = world.cmd_offense_plan(aid, [int(deep[0])])
	_check(bool(res["ok"]), "taarruz plani kuruldu: " + String(res.get("msg", "")))
	var P: Dictionary = world.offense_of(aid)
	_check(not P.is_empty() and not bool(P["active"]), "plan kuruldu ama henuz yurutulmuyor")
	_check(world.army_verdict(aid) >= 1 and world.army_verdict(aid) <= 3, "YZ gorusu hesaplandi (%d)" % world.army_verdict(aid))
	var need_narrow: int = int(P["need"])
	var wide_res: Dictionary = O.preview(world, NAC, aid, [int(deep[0]), int(deep[deep.size() - 1])])
	_check(int(wide_res["need"]) >= need_narrow, "genis hat daha cok saldiri birligi ister (%d >= %d)" % [int(wide_res["need"]), need_narrow])
	var none: Dictionary = world.cmd_offense_execute(9999)
	_check(not bool(none["ok"]), "plansiz ordu yurutulemez")
	# 4) dusman birliklerini koridordan kaldir (muharebe suresi beklemeden); yurut
	# v0.46.14: temizlik koridor + 1 halka komşuya genisletildi: 6 gunluk yerlesme
	# adiminda Fransiz hat birlikleri koridora yiginliyor; yalniz koridoru temizlemek
	# yetinmiyor, geri gelen takviyeler uc birlikleri kusatip org-0 kilidine sokuyor.
	var corr0: Array = P["corridor"].duplicate()
	var tgt0: Array = P["targets"].duplicate()
	var sweep: Dictionary = {}
	for pc in corr0:
		sweep[int(pc)] = true
		for nb in world.provs[int(pc)]["neighbors"]:
			sweep[int(nb)] = true
	for pc2 in sweep.keys():
		for uid in world.prov_units[int(pc2)].duplicate():
			if world.divisions.has(uid) and world.divisions[uid].side == REP:
				world._kill(world.divisions[uid], "test")
	var line_provs_before: int = world.def_lines[lid]["provs"].size()
	var ex: Dictionary = world.cmd_offense_execute(aid)
	_check(bool(ex["ok"]), "saldiri basladi: " + String(ex.get("msg", "")))
	_check(world.army_attack_on(aid) and bool(world.offense_of(aid)["active"]), "ordu saldirida (kart oku dolu)")
	var att: Array = world.offense_of(aid)["units"]
	_check(att.size() == int(world.offense_of(aid)["need"]) and att.size() < world.army_units(aid).size(), "saldiran sayisi gerekene esit ve ordunun tamami degil (%d/%d)" % [att.size(), world.army_units(aid).size()])
	for au in att:
		_check(world.off_units.has(int(au)) and world.line_manual.has(int(au)), "saldiran %d hatta bagli ama manuel (geri cagrilmaz)" % int(au))
		break
	_check(world.def_lines.has(lid) and world.def_lines[lid]["provs"].size() >= 1, "savunma hatti saldiri baslarken bozulmadi")
	# savunmada kalan birlikler hatti doldurur: yuvaya (slot) atanmis birlik var
	var holders: int = 0
	for uid2 in world.def_lines[lid]["slot"].keys():
		if not world.off_units.has(int(uid2)):
			holders += 1
	_check(holders >= 1, "savunmada kalan birlikler hatta slot aldi (%d)" % holders)
	# 5) yurut: tamamlanana dek (en cok 90 gun; guclu karisimla Maginot kirilabilir)
	var done: bool = false
	var line_gone: bool = false
	for h in range(90 * 24):
		_step(1)
		if not world.def_lines.has(lid):
			line_gone = true
		if not world.offenses.has(aid):
			done = true
			break
	_check(not line_gone, "taarruz boyunca savunma hatti hic silinmedi")
	var taken: int = 0
	for t in tgt0:
		if int(world.ctrl[int(t)]) == NAC:
			taken += 1
	_check(done and taken == tgt0.size(), "hedef hattinin tamami alindi ve plan tamamlandi (%d/%d)" % [taken, tgt0.size()])
	_check(not world.army_attack_on(aid) and world.off_units.is_empty(), "tamamlaninca ok bosaldi, saldiran kalmadi")
	# 6) ikinci plan: durdur / yeniden baslat / kayit-yukleme / sil
	_step(24 * 3)
	var df2: Dictionary = O.bfs_enemy(world, NAC, O.front_enemy(world, NAC))
	var cand2: Array = []
	for p4 in df2.keys():
		if int(df2[p4]) == 3:
			cand2.append(int(p4))
	cand2.sort()
	if cand2.is_empty():
		print("  (ikinci plan testi atlandi: uygun hedef yok)")
	else:
		var res2: Dictionary = world.cmd_offense_plan(aid, [int(cand2[0])])
		_check(bool(res2["ok"]), "ikinci plan kuruldu: " + String(res2.get("msg", "")))
		var ex2: Dictionary = world.cmd_offense_execute(aid)
		_check(bool(ex2["ok"]), "ikinci plan yurutuldu: " + String(ex2.get("msg", "")))
		world.cmd_army_stop_attack(aid)
		_check(not world.army_attack_on(aid) and world.off_units.is_empty() and world.offenses.has(aid), "durdur: saldiranlar birakildi, plan kaldi")
		var ex3: Dictionary = world.cmd_offense_execute(aid)
		_check(bool(ex3["ok"]), "durdurulan plan yeniden baslatildi")
		_check(world.save_game(), "oyun kaydedildi (aktif plan)")
		var w2 = ws.new()
		w2.load_data("west")
		w2.player_side = NAC
		_check(w2.load_game(), "kayit yuklendi")
		_check(w2.offenses.has(aid) and bool(w2.offenses[aid]["active"]), "aktif plan korundu")
		_check(w2.offenses[aid]["units"].size() == world.offenses[aid]["units"].size() and w2.off_units.size() == world.off_units.size(), "saldiran birlikler korundu")
		world.cmd_offense_delete(aid)
		_check(not world.offenses.has(aid) and not world.army_attack_on(aid) and world.army_verdict(aid) == 0, "plan silindi, verdict sifirlandi")
	print("TAARRUZ HATTI TESTI: ", "BASARILI" if fails == 0 else "SORUN VAR (%d)" % fails)
	quit(0 if fails == 0 else 1)
