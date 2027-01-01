extends RefCounted
## Ofansif (taarruz) hatti (v0.23) -- HOI4'teki "offensive line" emrine benzer sade sistem.
##
## HOI4'te savunma hatti BASLANGIC, ofansif hat HEDEFTIR: hat dusman bolgelerinden gecerek cizilir, birlikler hedefe
## ilerleyip orayi ele gecirir. Burada:
##   * Plan ORDUYA aittir (kart: saldiri oku = yurut, kare = durdur, YZ gorusu = plan degerlendirmesi).
##   * HEDEF HATTI = oyuncunun dokundugu dusman bolgeleri; ardisik dokunuslar dusman topragindan gecen en kisa
##     zincirle birlestirilir (kesintisiz hat). Hat GENISLIGI = hedef bolge sayisi.
##   * KORIDOR = hedef hatti + cephe ile hedef arasindaki EN KISA yollarin birlesimi (cephe enterpolasyonu).
##     Hedef dar ise koridor dar, hedef genis ise koridor genistir: saldiri yalniz bu bantta ilerler.
##   * Saldiri birligi sayisi hat genisligiyle olceklenir (tarzin yigini, v0.29); ordunun savunma hattini tasiyan kismi
##     ayrilir (savunma hatti bozulmaz). Saldiranlar hatta bagli kalir ama 'manuel' sayilir; kalanlar hatti doldurur.
##   * Her 3 saatte saldiranlar koridorun CEPHE iline dagitilir. v0.47: her kenar ilinin ADIL PAYI
##     (saldiran / kenar sayisi) kadar birlik saldirir; komususu olmayanlar KAPSANMAYAN kenara en
##     uygun cikis iline yurur -> genis hat tum genisliginden AGIR AGIR birlikte ilerler (HOI4 gibi).
##   * Hedeflerin hepsi alinirsa plan tamamlanir. Durdur: saldiranlar hattina doner, plan durur.
## Veri world.gd'de: offenses (ordu -> plan), off_units (birlik -> ordu). Bu dosya yalnizca mantiktir (w = world).
##
## Plan sozlugu:
##   army:int side:int taps:Array (dokunulan bolgeler) targets:Array (hedef hatti) active:bool units:Array (saldiranlar)
##   gained:Array (bu planla alinan iller) created:int started:int
##   bonus:float (v0.24 planlama bonusu; kayda yazilir)
##   -- tureyenler (kayda yazilmaz, refresh_plan hesaplar): rem pend waiting corridor edge launch arrow need
## v0.24: tarafsiz ulkeye de hat cizilir (savas ilanina kadar "waiting"), ordu tarzi, planlama bonusu, YZ taarruzu.

const DefenseScript := preload("res://src/sim/defense.gd")

const RESERVE_FRAC := 0.5        # savunma hatti tasiyan ordunun en cok bu orani savunmada kalir
const V_NONE := 0
const V_GOOD := 1
const V_RISKY := 2
const V_BAD := 3

# v0.24 taarruz tarzi (ordu basina: 0 Dikkatli, 1 Dengeli, 2 Agresif). Dengeli = v0.23 davranisi.
const STANCE_NAMES := ["Dikkatli", "Dengeli", "Agresif"]
const STANCE_MIN_ORG := [0.60, 0.40, 0.25]   # saldiriya katilma esigi
const STANCE_BREAK := [0.35, 0.0, 0.0]       # muharebede org bunun altina inerse saldiriyi keser
const STANCE_REST := [12, 0, 0]              # son muharebeden sonra dinlenme (saat)
const STANCE_STACK := [8, 10, 14]            # bir dusman iline ayni anda en cok saldiran (yedekler donusumlu girer)
# v0.25 cep temizleme
const POCKET_STACK := 10
const MAX_STAGES := 3            # v0.27: bir planda en cok bu kadar hedef hatti
const POCKET_REACH := 3           # cepten en cok bu kadar il uzaktaki bos birlikler cagrilir
# v0.24 yapay zeka
const AI_MIN_ARMY := 4
const AI_ORG_READY := 0.60

# ------------------------------------------------------------------ yardimcilar
static func enemy_prov(w, p: int, side: int) -> bool:
	return p > 0 and p < w.provs.size() and int(w.ctrl[p]) == w.other(side) and w.blocked_arr[p] == 0

static func own_prov(w, p: int, side: int) -> bool:
	return p > 0 and p < w.provs.size() and int(w.ctrl[p]) == side and w.blocked_arr[p] == 0

static func stance_of(w, aid: int) -> int:
	if w.armies.has(aid):
		return clampi(int(w.armies[aid].get("stance", 1)), 0, 2)
	return 1

# v0.24: henuz savasta olmadigimiz ama savasa girince DUSMAN olacak tarafsiz ulke topragi
static func future_enemy(w, p: int, side: int) -> bool:
	if p <= 0 or p >= w.provs.size():
		return false
	var c: int = int(w.ctrl[p])
	if c == side:
		return false
	var tag: String = w.country_of_prov(p)
	if tag == "":
		return false
	if w.neutrals.has(tag) and String(w.neutrals[tag]["state"]) == "neutral" and int(w.neutrals[tag]["ally"]) == w.other(side):
		return true
	# v0.46.14: Tum komsu/bagimsiz (OUT / diplo) ulkelerin topraklarina savas oncesi taarruz plani cizilebilir
	if c == w.OUT or c == w.POR:
		if tag == w.player_country and side == w.player_side:
			return false
		if w.diplo.has(tag):
			var st_d: String = String(w.diplo[tag].get("status", ""))
			var my_tag: String = w.player_country if w.player_country != "" else w.SIDE_KEYS[side]
			if st_d == "kukla" and String(w.diplo[tag].get("puppet_of", "")) == my_tag:
				return false
			return true
		return true
	return false

# pre = true: plan cizimi (tarafsiz topraktan da gecebilir); false: gercek dusman topragi
# v0.48: pre yolu taraf basina bir kez kurulan future_arr dizisinden okunur
# (world.future_arr; colors_changed'de gecerliligini yitirir).
static func plan_prov(w, p: int, side: int, pre: bool) -> bool:
	if enemy_prov(w, p, side):
		return true
	if not pre:
		return false
	return w.future_arr(side)[p] == 1

static func _cmp_pair(a: Array, b: Array) -> bool:
	if float(a[0]) != float(b[0]):
		return float(a[0]) < float(b[0])
	return int(a[1]) < int(b[1])

# Bize bitisik dusman bolgeleri (mevcut cephe)
# v0.48: (taraf, pre) basina onbellek — sonuc yalniz ctrl'e baglidir; ctrl degisince
# colors_changed -> _invalidate_fr taslagi dusurur. YZ plan kurulumu (ai_plan) ve gunluk
# yonetim (ai_manage) ayni cepheyi gunde onlarca kez yeniden taramamis olur.
static func _front_key(side: int, pre: bool) -> String:
	return "%d|%d" % [side, 1 if pre else 0]

static func front_enemy(w, side: int, pre: bool = false) -> Array:
	w._ensure_fresh()
	var key: String = _front_key(side, pre)
	if w._snap_front.has(key):
		return w._snap_front[key]["front"]
	# v0.48: sicak dongude plan_prov SATIR ICI (fonksiyon cagri yuku ~21k cagri x 2.4 us = 50 ms'ydi).
	var out: Array = []
	var n: int = w.provs.size()
	var foe: int = w.other(side)
	var cctrl: PackedInt32Array = w.ctrl
	var blk: PackedByteArray = w.blocked_arr
	var fa: PackedByteArray = w.future_arr(side) if pre else PackedByteArray()
	var pr: Array = w.provs
	if pre:
		for p in range(1, n):
			if not ((cctrl[p] == foe and blk[p] == 0) or fa[p] == 1):
				continue
			var nbs: Array = pr[p]["neighbors"]
			for nb in nbs:
				var ni: int = int(nb)
				if cctrl[ni] == side and blk[ni] == 0:
					out.append(p)
					break
	else:
		for p in range(1, n):
			if cctrl[p] != foe or blk[p] == 1:
				continue
			var nbs2: Array = pr[p]["neighbors"]
			for nb2 in nbs2:
				var ni2: int = int(nb2)
				if cctrl[ni2] == side and blk[ni2] == 0:
					out.append(p)
					break
	w._snap_front[key] = {"front": out, "bfs": {}}
	return out

# Dusman bolgeleri uzerinden kaynaklardan uzaklik (adim): il -> adim
# v0.48: bfs yalniz "kaynaklar == onbellekteki cephe" ise onbellekten okur (kaynaklar
# elle derlenmis olabilir; o durumda onbellek yok sayilir).
static func bfs_enemy(w, side: int, sources: Array, pre: bool = false) -> Dictionary:
	var key: String = _front_key(side, pre)
	if w._snap_front.has(key):
		var snap: Dictionary = w._snap_front[key]
		if snap["front"] == sources and not snap["bfs"].is_empty():
			return snap["bfs"]
	# v0.48: sicak dongude plan_prov SATIR ICI (bkz. front_enemy).
	var dist: Dictionary = {}
	var q: Array = []
	var foe: int = w.other(side)
	var cctrl: PackedInt32Array = w.ctrl
	var blk: PackedByteArray = w.blocked_arr
	var fa: PackedByteArray = w.future_arr(side) if pre else PackedByteArray()
	var pr: Array = w.provs
	for s in sources:
		var si: int = int(s)
		var ok_s: bool = si > 0 and si < pr.size() and cctrl[si] == foe and blk[si] == 0
		if not ok_s and pre and si > 0 and si < pr.size() and fa[si] == 1:
			ok_s = true
		if ok_s and not dist.has(si):
			dist[si] = 0
			q.append(si)
	var h: int = 0
	while h < q.size():
		var c: int = int(q[h])
		h += 1
		var dc: int = int(dist[c])
		var nbs: Array = pr[c]["neighbors"]
		for nb in nbs:
			var n: int = int(nb)
			var okp: bool = cctrl[n] == foe and blk[n] == 0
			if not okp and pre and fa[n] == 1:
				okp = true
			if okp and not dist.has(n):
				dist[n] = dc + 1
				q.append(n)
	if w._snap_front.has(key) and w._snap_front[key]["front"] == sources:
		w._snap_front[key]["bfs"] = dist
	return dist

# a'dan b'ye dusman topragindan gecen en kisa zincir (uc noktalar dahil); bulunamazsa yalniz [b]
static func chain_between(w, side: int, a: int, b: int, pre: bool = false) -> Array:
	if a == b:
		return [a]
	var prev: Dictionary = {a: -1}
	var q: Array = [a]
	var h: int = 0
	while h < q.size():
		var c: int = int(q[h])
		h += 1
		if c == b:
			break
		for nb in w.provs[c]["neighbors"]:
			var n: int = int(nb)
			if plan_prov(w, n, side, pre) and not prev.has(n):
				prev[n] = c
				q.append(n)
	if not prev.has(b):
		return [b]
	var path: Array = []
	var cur: int = b
	while cur != -1:
		path.append(cur)
		cur = int(prev[cur])
	path.reverse()
	return path

# Dokunulan bolgelerden kesintisiz hedef hatti
static func target_line(w, side: int, taps: Array) -> Array:
	var line: Array = []
	for i in range(taps.size()):
		var seg: Array = [int(taps[i])]
		if i > 0:
			var a: int = int(taps[i - 1])
			var b: int = int(taps[i])
			seg = chain_between(w, side, a, b)
			if seg.size() == 1 and a != b:   # gercek dusman topragindan yol yok: tarafsizdan birlestir
				seg = chain_between(w, side, a, b, true)
		for p in seg:
			if not line.has(int(p)):
				line.append(int(p))
	return line

# Hedef olabilir mi: dusman bolgesi ve cepheden dusman topragi uzerinden ulasilabilir
static func valid_target(w, side: int, p: int) -> bool:
	if not plan_prov(w, p, side, true):
		return false
	var df: Dictionary = bfs_enemy(w, side, front_enemy(w, side, true), true)
	return df.has(p)

static func remaining_targets(w, side: int, targets: Array, pre: bool = false) -> Array:
	var out: Array = []
	for t in targets:
		if plan_prov(w, int(t), side, pre):
			out.append(int(t))
	return out

# Koridor: her hedef icin cepheden hedefe giden EN KISA yollarin birlesimi (hedef genisligi kadar bant).
# Doner: {"provs": koridor illeri, "edge": koridorda bize bitisik dusman illeri (simdiki saldiri cephesi),
#         "launch": koridora bitisik kendi illerimiz}
static func corridor(w, side: int, targets: Array, pre: bool = false) -> Dictionary:
	var df: Dictionary = bfs_enemy(w, side, front_enemy(w, side, pre), pre)
	var set_: Dictionary = {}
	# v0.26: hedeflerden geriye, her adimda cepheye 1 yaklasan komsulara yurunur. Eski "hedef basina BFS"
	# ile ayni il kumesi, ama genis hatlarda cok daha hizli (3 saatte bir, her plan icin calisiyor).
	var stack: Array = []
	for t in targets:
		var ti: int = int(t)
		if df.has(ti) and not set_.has(ti):
			set_[ti] = true
			stack.append(ti)
	while not stack.is_empty():
		var cur: int = int(stack.pop_back())
		var dc: int = int(df[cur])
		for nb0 in w.provs[cur]["neighbors"]:
			var ni: int = int(nb0)
			if not set_.has(ni) and df.has(ni) and int(df[ni]) == dc - 1:
				set_[ni] = true
				stack.append(ni)
	var provs: Array = set_.keys()
	provs.sort()
	var edge: Array = []
	var launch: Dictionary = {}
	for p2 in provs:
		for nb in w.provs[int(p2)]["neighbors"]:
			if own_prov(w, int(nb), side):
				if not edge.has(int(p2)):
					edge.append(int(p2))
				launch[int(nb)] = true
	return {"provs": provs, "edge": edge, "launch": launch.keys()}

# Ok geometrisi (haritada cizilir): kuyruk = koridora bitisik kendi illerimizin ortasi, uc = kalan hedeflerin ortasi,
# yarim genislik = hedef hattinin okun eksenine dik kesitteki yayilimi (hedef genis -> ok genis)
static func arrow_spec(w, rem: Array, c: Dictionary, aid: int = -1) -> Dictionary:
	if rem.is_empty():
		return {}
	var tpos := Vector2.ZERO
	for t in rem:
		tpos += w.provs[int(t)]["label"]
	tpos /= float(rem.size())
	var src: Array = c["launch"]
	if src.is_empty():
		src = c["edge"]
	# v0.33 fix: secili ordunun kendi cephe illerini tercih et (baska ordunun cephesinden ok cikmasin)
	if aid >= 0 and w.armies.has(aid):
		var own_set: Dictionary = {}
		for u in _army_live(w, aid):
			own_set[int(u.prov)] = true
		var um: Dictionary = DefenseScript.unit_lines(w)
		var lids: Dictionary = {}
		for u2 in _army_live(w, aid):
			if um.has(int(u2.id)):
				lids[int(um[int(u2.id)])] = true
		for lid in lids.keys():
			for dp in w.def_lines[lid].get("provs", []):
				own_set[int(dp)] = true
		var filtered: Array = []
		for s0 in src:
			if own_set.has(int(s0)):
				filtered.append(int(s0))
		var pool: Array = filtered if not filtered.is_empty() else own_set.keys()
		if not pool.is_empty():
			var ranked: Array = []
			for p0 in pool:
				var d0: float = (w.provs[int(p0)]["label"] - tpos).length()
				ranked.append([d0, int(p0)])
			ranked.sort_custom(func(a, b): return a[0] < b[0])
			var min_d: float = float(ranked[0][0])
			var near: Array = []
			for pair in ranked:
				if near.size() >= 3 or (near.size() >= 1 and float(pair[0]) > min_d * 1.45):
					break
				near.append(int(pair[1]))
			src = near
	if src.is_empty():
		return {}
	var spos := Vector2.ZERO
	for s in src:
		spos += w.provs[int(s)]["label"]
	spos /= float(src.size())
	var d: Vector2 = tpos - spos
	if d.length() < 40.0:
		d = Vector2(-1.0, 0.0) * 60.0
		spos = tpos - d
	var dir: Vector2 = d.normalized()
	var perp := Vector2(-dir.y, dir.x)
	var lo: float = 0.0
	var hi: float = 0.0
	for t2 in rem:
		var q: float = (w.provs[int(t2)]["label"] - tpos).dot(perp)
		lo = minf(lo, q)
		hi = maxf(hi, q)
	var mid: float = (hi + lo) * 0.5
	return {"s": spos + perp * mid, "t": tpos + perp * mid, "half": clampf((hi - lo) * 0.5 + 16.0, 18.0, clampf(d.length() * 0.3, 30.0, 80.0))}

# ------------------------------------------------------------------ ordu / saldiri gucu
static func _army_live(w, aid: int) -> Array:
	var out: Array = []
	for u in w.army_units(aid):
		if u.alive and not u.embarked:
			out.append(u)
	return out

# Ordunun savunma hatti tasiyan kismi (hat bolge sayisi, ordunun yarisini gecmez): saldirida geride kalir
static func _reserve(w, aid: int, live_n: int) -> int:
	var um: Dictionary = DefenseScript.unit_lines(w)
	var lids: Dictionary = {}
	for u in _army_live(w, aid):
		if um.has(int(u.id)):
			lids[int(um[int(u.id)])] = true
	var provs_n: int = 0
	for lid in lids.keys():
		provs_n += w.def_lines[lid]["provs"].size()
	return mini(provs_n, int(floor(float(live_n) * RESERVE_FRAC)))

static func need_units(w, P: Dictionary) -> int:
	var live: Array = _army_live(w, int(P["army"]))
	var max_att: int = maxi(1, live.size() - _reserve(w, int(P["army"]), live.size()))
	var edge_def: int = 0   # v0.25: cephedeki savunan sayisi
	for e in P.get("edge", []):
		for id in w.prov_units[int(e)]:
			if int(w.divisions[id].side) != int(P["side"]):
				edge_def += 1
	# v0.29: hedef basina tarzin yigini kadar birlik (eskiden 3; 70 birlikli ordu 3 birlikle saldiriyordu)
	var per: int = int(STANCE_STACK[stance_of(w, int(P["army"]))])
	var want: int = maxi(P["rem"].size() * per, int(ceil(float(edge_def) * 1.5)))
	return clampi(want, mini(2, max_att), max_att)

# k saldiri birligi: koridora en yakin, org'u yeterli, baska plana atanmamis ordu birlikleri
static func pick_attackers(w, P: Dictionary, k: int, taken: Array) -> Array:
	var aid: int = int(P["army"])
	var src: Array = P["launch"]
	if src.is_empty():
		src = P["edge"]
	var st: int = stance_of(w, aid)
	# Her cikis (launch) iline en yakin birlikleri donusumlu sec -> tum cepheye esit yayilim
	var by_slot: Dictionary = {}
	for s in src:
		by_slot[int(s)] = []
	for u in _army_live(w, aid):
		var ui: int = int(u.id)
		if taken.has(ui) or u.support_target != -1 or u.hold or w.garrison_hold(u) or (w.off_units.has(ui) and int(w.off_units[ui]) != aid):
			continue   # v0.50: hold'lu birlik plan havuzuna giremez
		if u.org < float(STANCE_MIN_ORG[st]) * u.org_max or u.routed:
			continue
		if w.hour - u.last_fight < int(STANCE_REST[st]):
			continue
		var best_s: int = -1
		var bd: float = 1.0e18
		var upos: Vector2 = w.provs[int(u.prov)]["label"]
		for s in src:
			var si: int = int(s)
			var d: float = (upos - w.provs[si]["label"]).length()
			if d < bd:
				bd = d
				best_s = si
		if best_s != -1:
			by_slot[best_s].append([bd, ui])
	for sk in by_slot.keys():
		by_slot[sk].sort_custom(_cmp_pair)
	var out: Array = []
	var idx: int = 0
	while out.size() < k:
		var added: bool = false
		for s2 in src:
			var arr: Array = by_slot[int(s2)]
			if idx < arr.size():
				out.append(int(arr[idx][1]))
				added = true
				if out.size() >= k:
					break
		if not added:
			break
		idx += 1
	return out

# YZ gorusu: saldiri gucu / koridordaki savunma gucu. Doner V_*.
static func assess(w, P: Dictionary) -> int:
	return int(assess_detail(w, P)["verdict"])

# v0.24: gorusun sayisal ayrintisi (kartta goruse dokununca gosterilir)
static func assess_detail(w, P: Dictionary) -> Dictionary:
	var waiting: bool = bool(P.get("waiting", false))
	var out: Dictionary = {"verdict": V_BAD, "att": 0.0, "def": 0.0, "ratio": 0.0, "att_n": 0, "def_n": 0,
		"edge_n": 0, "tdef": 1.0, "fort": 1.0, "org": 0.0, "sup": 0.0, "bonus": float(P.get("bonus", 0.0)),
		"waiting": waiting}
	if P["rem"].is_empty() or P["edge"].is_empty():
		return out
	var side: int = int(P["side"])
	var powers: Array = []
	var org: float = 0.0
	var sup: float = 0.0
	var ids: Array = P["units"] if bool(P["active"]) else pick_attackers(w, P, int(P["need"]), [])
	for id in ids:
		if w.divisions.has(int(id)):
			var u = w.divisions[int(id)]
			powers.append(float(u.atk) * w.unit_mod(u))
			org += u.org / maxf(u.org_max, 1.0)
			sup += u.supply
	if powers.is_empty():
		return out
	out["att_n"] = powers.size()
	out["org"] = org / float(powers.size())
	out["sup"] = sup / float(powers.size())
	out["edge_n"] = P["edge"].size()
	powers.sort()
	powers.reverse()
	var cap: int = maxi(1, int(w.bal["width"]) * P["edge"].size())
	var A: float = 0.0
	for i in range(mini(cap, powers.size())):
		A += float(powers[i])
	A *= 1.0 + float(out["bonus"])
	var df: Dictionary = bfs_enemy(w, side, front_enemy(w, side, waiting), waiting)
	var D: float = 0.0
	var def_n: int = 0
	var tags: Dictionary = {}
	for p in P["corridor"]:
		var pi: int = int(p)
		if waiting and future_enemy(w, pi, side):
			tags[String(w.provs[pi]["country"])] = true
		if not df.has(pi):
			continue
		var wt: float = 1.0 / (1.0 + float(df[pi]))
		var terr: String = String(w.provs[pi]["terrain"])
		var tdef: float = float(w.bal.get("terrain_def", {}).get(terr, 1.0))
		for id2 in w.prov_units[pi]:
			var d = w.divisions[int(id2)]
			if d.side != side:
				D += float(d.df) * w.unit_mod(d) * w.fort_mult(pi) * tdef * wt
				def_n += 1
	# tarafsiz ulkelerin ordusu savas ilaninda dogar: tahmini savunma
	# v0.46.14: haritada OUT tarafsiz (CZE/AUT/SUI...) meta.neutrals listesinde olmayabilir;
	# boyle ulke icin dusman ordu tahmini yapma (Avrupa senaryosunda her gun hata dokuyordu).
	for tg in tags.keys():
		if not w.neutrals.has(tg):
			continue
		for ud in w.neutrals[tg]["units"]:
			D += float(w.templates[String(ud["tpl"])]["df"]) * float(ud["n"]) * 0.35
			def_n += int(ud["n"])
	var tsum: float = 0.0
	var fmax: float = 1.0
	for e in P["edge"]:
		tsum += float(w.bal.get("terrain_def", {}).get(String(w.provs[int(e)]["terrain"]), 1.0))
		fmax = maxf(fmax, w.fort_mult(int(e)))
	out["tdef"] = tsum / float(P["edge"].size())
	out["fort"] = fmax
	out["att"] = A
	out["def"] = D
	out["def_n"] = def_n
	var r: float = A / D if D >= 1.0 else 9.0
	out["ratio"] = r
	if r >= 1.25:
		out["verdict"] = V_GOOD
	elif r >= 0.70:
		out["verdict"] = V_RISKY
	return out

# ------------------------------------------------------------------ planlama bonusu (v0.24)
static func bonus_cap(w, aid: int) -> float:
	var cap: float = float(w.bal.get("plan_max", 0.3))
	if w.armies.has(aid):
		var g: int = int(w.armies[aid]["general"])
		if g != -1 and w.generals.has(g):
			cap += float(w.bal.get("plan_gen_bonus", 0.02)) * float(w.generals[g]["atk"])
	return cap

# Plan beklerken (ya da savas ilanini beklerken) birikir; taarruz surerken erir
static func _update_bonus(w, aid: int, P: Dictionary, hours: int) -> void:
	var b: float = float(P.get("bonus", 0.0))
	if bool(P["active"]) and not bool(P.get("waiting", false)):
		var n: int = 0
		var fight: int = 0
		var walk: int = 0
		for id in P["units"]:
			if w.divisions.has(int(id)):
				var u = w.divisions[int(id)]
				n += 1
				if u.attack_target != -1:
					fight += 1
				elif not u.path.is_empty():
					walk += 1
		var dec: float = float(w.bal.get("plan_exec_decay", 0.001))
		if n > 0:
			dec += float(w.bal.get("plan_fight_decay", 0.004)) * float(fight) / float(n)
			dec += float(w.bal.get("plan_walk_decay", 0.003)) * float(walk) / float(n)
		b = maxf(0.0, b - dec * float(hours))
	else:
		var live: Array = _army_live(w, aid)
		var idle: int = 0
		for u2 in live:
			if u2.attack_target == -1 and u2.path.is_empty():
				idle += 1
		if not live.is_empty():
			b = minf(bonus_cap(w, aid), b + float(w.bal.get("plan_rate", 0.005)) * float(hours) * float(idle) / float(live.size()))
	P["bonus"] = b

# Planin turetilmis alanlarini (koridor, ok, gereken birlik) tazeler.
# waiting: hedefe giden yol henuz tarafsiz topraktan geciyor (savas ilani bekleniyor)
static func refresh_plan(w, P: Dictionary) -> void:
	var side: int = int(P["side"])
	var rem: Array = remaining_targets(w, side, P["targets"])
	var c: Dictionary = corridor(w, side, rem)
	var pend: Array = []
	for t in P["targets"]:
		if future_enemy(w, int(t), side):
			pend.append(int(t))
	var waiting: bool = false
	if c["edge"].is_empty():
		var all_t: Array = remaining_targets(w, side, P["targets"], true)
		var c2: Dictionary = corridor(w, side, all_t, true)
		if not c2["edge"].is_empty():
			for p in c2["provs"]:
				if future_enemy(w, int(p), side):
					waiting = true
					rem = all_t
					c = c2
					break
	P["rem"] = rem
	P["pend"] = pend
	P["waiting"] = waiting
	P["corridor"] = c["provs"]
	P["edge"] = c["edge"]
	P["launch"] = c["launch"]
	P["arrow"] = arrow_spec(w, P["rem"], c, int(P.get("army", -1)))
	P["need"] = need_units(w, P)
	# v0.27: siradaki asamalarin oklari (bir onceki hattan sonrakine)
	var geo: Array = []
	var prev: Array = P["rem"] if not P["rem"].is_empty() else P["targets"]
	for nx in P.get("next", []):
		geo.append({"targets": nx, "arrow": arrow_spec(w, nx, {"launch": prev, "edge": []})})
		prev = nx
	P["stage_geo"] = geo

# Onizleme (ui.gd): dokunuslardan hedef hatti, koridor, ok, gereken birlik ve gorus. aid: -1 olabilir
static func preview(w, side: int, aid: int, taps: Array) -> Dictionary:
	var line: Array = target_line(w, side, taps)
	var P: Dictionary = {"army": aid, "side": side, "taps": taps, "targets": line, "active": false, "units": [],
		"gained": [], "created": w.hour, "started": -1, "bonus": 0.0, "next": [], "stage": 1, "assign": {}}
	if aid != -1 and w.offenses.has(aid):
		P["bonus"] = float(w.offenses[aid].get("bonus", 0.0)) * 0.5   # hat degisince hazirligin yarisi kalir
	refresh_plan(w, P)
	P["verdict"] = assess(w, P) if aid != -1 else V_NONE
	return P

# ------------------------------------------------------------------ komutlar
static func create_plan(w, aid: int, taps: Array) -> Dictionary:
	if not w.armies.has(aid):
		return {"ok": false, "msg": "Taarruz hattı için ordu seç."}
	var side: int = int(w.armies[aid]["side"])
	var clean: Array = []
	for t in taps:
		if plan_prov(w, int(t), side, true) and not clean.has(int(t)):
			clean.append(int(t))
	if clean.is_empty():
		return {"ok": false, "msg": "Hedef hattı için düşman bölgesi seç."}
	var P: Dictionary = preview(w, side, aid, clean)
	if P["rem"].is_empty() or P["edge"].is_empty():
		return {"ok": false, "msg": "Hedefe düşman toprağı üzerinden kara yolu yok."}
	if w.offenses.has(aid):
		stop(w, aid)
	w.offenses[aid] = P
	w.armies[aid]["verdict"] = int(P["verdict"])
	var tn: Array = []
	for i in range(mini(6, P["rem"].size())):
		tn.append(String(w.provs[int(P["rem"][i])]["name"]))
	w.jcmd(side, "ordu %d taarruz hatti: %s (%d bolge, koridor %d, ~%d birlik)" % [aid, ", ".join(PackedStringArray(tn)), P["rem"].size(), P["corridor"].size(), int(P["need"])])
	var tail: String = "Kartın ok düğmesiyle saldırıyı başlat."
	if bool(P["waiting"]):
		tail = "Ok düğmesine basarsan birlikler sınıra toplanır; savaş ilan edilince taarruz kendiliğinden başlar."
	return {"ok": true, "width": P["rem"].size(), "corridor": P["corridor"].size(), "need": int(P["need"]),
		"verdict": int(P["verdict"]), "waiting": bool(P["waiting"]),
		"msg": "Taarruz hattı çizildi: hedef %d bölge · koridor %d bölge · ~%d saldırı birliği. %s" % [P["rem"].size(), P["corridor"].size(), int(P["need"]), tail]}

static func execute(w, aid: int) -> Dictionary:
	if not w.offenses.has(aid):
		return {"ok": false, "msg": "Önce taarruz hattı çiz (şeritteki ikinci düğme)."}
	var P: Dictionary = w.offenses[aid]
	if bool(P["active"]):
		return {"ok": false, "msg": "Taarruz zaten sürüyor."}
	refresh_plan(w, P)
	if P["rem"].is_empty() and not P.get("next", []).is_empty():
		_advance_stage(w, aid, P)
	if P["rem"].is_empty() or P["edge"].is_empty():
		return {"ok": false, "msg": "Hedefe düşman toprağı üzerinden kara yolu kalmadı."}
	var units: Array = pick_attackers(w, P, int(P["need"]), [])
	if units.is_empty():
		return {"ok": false, "msg": "Saldırı için uygun (dinç) birlik yok."}
	P["units"] = units
	P["active"] = true
	P["started"] = w.hour
	for u in units:
		w.off_units[int(u)] = aid
	DefenseScript.mark_manual(w, units)
	_refill_lines(w, units)
	w.armies[aid]["atk_on"] = true
	order_tick(w, P)
	var msg: String = "%s: taarruz başladı · %d birlik, %d bölgelik hat." % [String(w.armies[aid]["name"]), units.size(), P["rem"].size()]
	if bool(P["waiting"]):
		msg = "%s: %d birlik sınıra toplanıyor. Savaş ilan edilince taarruz kendiliğinden başlar." % [String(w.armies[aid]["name"]), units.size()]
	w.jcmd(int(P["side"]), "ordu %d taarruzu baslatti: %d birlik%s" % [aid, units.size(), " (savas ilani bekliyor)" if bool(P["waiting"]) else ""])
	return {"ok": true, "n": units.size(), "waiting": bool(P["waiting"]), "msg": msg}

# Saldiranlarin ayrildigi savunma hatlarini kalan birliklerle yeniden doldurur (hat bozulmasin)
static func _refill_lines(w, units: Array) -> void:
	var um: Dictionary = DefenseScript.unit_lines(w)
	var done: Dictionary = {}
	for u in units:
		if um.has(int(u)):
			var lid: int = int(um[int(u)])
			if not done.has(lid) and w.def_lines.has(lid):
				done[lid] = true
				DefenseScript.redistribute(w, w.def_lines[lid], true)

static func _release_attackers(w, P: Dictionary) -> void:
	var ids: Array = P["units"].duplicate()
	for u in ids:
		var ui: int = int(u)
		w.off_units.erase(ui)
		if w.divisions.has(ui):
			var d = w.divisions[ui]
			d.path = []
			d.attack_target = -1
			d.progress = 0.0
		w.line_manual.erase(ui)
	P["units"] = []
	_refill_lines(w, ids)

# Saldiriyi durdur: saldiranlar hattina doner; plan kalir (tekrar baslatilabilir)
static func stop(w, aid: int) -> void:
	if not w.offenses.has(aid):
		return
	var P: Dictionary = w.offenses[aid]
	if bool(P["active"]):
		_release_attackers(w, P)
		P["active"] = false
	if w.armies.has(aid):
		w.armies[aid]["atk_on"] = false

static func delete_plan(w, aid: int) -> void:
	if w.offenses.has(aid):
		w.jcmd(int(w.offenses[aid]["side"]), "ordu %d taarruz planini birakti" % aid)
	stop(w, aid)
	w.offenses.erase(aid)
	if w.armies.has(aid):
		w.armies[aid]["verdict"] = V_NONE
		w.armies[aid]["atk_on"] = false

# v0.25: plani baska orduya tasi (eski ordunun tum birlikleri oraya gectiginde)
static func transfer(w, from: int, to: int) -> void:
	if not w.offenses.has(from) or not w.armies.has(to):
		return
	var P: Dictionary = w.offenses[from]
	w.offenses.erase(from)
	P["army"] = to
	w.offenses[to] = P
	for u in P["units"]:
		if w.off_units.has(int(u)):
			w.off_units[int(u)] = to
	w.armies[to]["atk_on"] = bool(P["active"])
	w.armies[to]["verdict"] = int(P.get("verdict", V_NONE))
	if w.armies.has(from):
		w.armies[to]["stance"] = int(w.armies[from].get("stance", 1))

# ------------------------------------------------------------------ cep temizleme (v0.25)
# Karadan sarilmis dusman illeri (icinde birlik varsa: ikmali kesilmis olmali)
static func pocket_targets(w, side: int) -> Array:
	var foe: int = w.other(side)
	var out: Array = []
	for p in range(1, w.provs.size()):
		if not enemy_prov(w, p, side) or not w.is_encircled(foe, p):
			continue
		var has_units: bool = false
		var cut: bool = false
		for id in w.prov_units[p]:
			var d = w.divisions[id]
			if int(d.side) == foe and d.alive:
				has_units = true
				cut = cut or d.pocketed
		if has_units and not cut:
			continue
		out.append(p)
	return out

# Acik ordularin bos birlikleri cepteki illere kendiliginden saldirir
static func pocket_tick(w) -> void:
	var cache: Dictionary = {}
	for aid in w.armies.keys():
		if not bool(w.armies[aid].get("pockets", false)):
			continue
		var side: int = int(w.armies[aid]["side"])
		if not cache.has(side):
			cache[side] = pocket_targets(w, side)
		if not cache[side].is_empty():
			_clear_pockets(w, int(aid), side, cache[side])

static func _clear_pockets(w, aid: int, side: int, targets: Array) -> void:
	var st: int = stance_of(w, aid)
	var ld: Dictionary = {}   # hedefe zaten saldiran/yuruyen
	for u0 in w.divisions.values():
		if u0.alive and int(u0.side) == side:
			var f: int = int(u0.attack_target)
			if f == -1 and not u0.path.is_empty():
				f = int(u0.path[u0.path.size() - 1])
			if f != -1:
				ld[f] = int(ld.get(f, 0)) + 1
	var pool: Dictionary = {}   # il -> bos birlikler
	for u in _army_live(w, aid):
		if u.attack_target != -1 or u.support_target != -1 or u.hold or w.garrison_hold(u) or not u.path.is_empty() or u.routed or u.org < float(STANCE_MIN_ORG[st]) * u.org_max:
			continue
		if w.off_units.has(int(u.id)) and int(w.off_units[int(u.id)]) != aid:
			continue
		if not pool.has(int(u.prov)):
			pool[int(u.prov)] = []
		pool[int(u.prov)].append(u)
	var sent: Array = []
	for t in targets:
		var ti: int = int(t)
		var ring: Array = []
		var seen: Dictionary = {ti: true}
		var first: Dictionary = {}   # il -> hedefe bitisik durak
		for nb in w.provs[ti]["neighbors"]:
			if own_prov(w, int(nb), side):
				ring.append(int(nb))
				seen[int(nb)] = true
				first[int(nb)] = int(nb)
		var depth: int = 1
		while depth <= POCKET_REACH and not ring.is_empty():
			var nxt: Array = []
			for r in ring:
				for u2 in pool.get(int(r), []):
					if int(ld.get(ti, 0)) >= POCKET_STACK:
						break
					if sent.has(int(u2.id)):
						continue
					if depth == 1:
						u2.path = [ti]
						u2.progress = 0.0
						u2.attack_target = -1
					elif not DefenseScript.send_unit(w, int(u2.id), int(first[int(r)])):
						continue
					sent.append(int(u2.id))
					ld[ti] = int(ld.get(ti, 0)) + 1
				for nb2 in w.provs[int(r)]["neighbors"]:
					var n2: int = int(nb2)
					if not seen.has(n2) and own_prov(w, n2, side):
						seen[n2] = true
						first[n2] = first[int(r)]
						nxt.append(n2)
			ring = nxt
			depth += 1
	if not sent.is_empty():
		DefenseScript.mark_manual(w, sent)

static func is_attacker(w, uid: int) -> bool:
	return w.off_units.has(uid)

# ------------------------------------------------------------------ saldiri yurutme (3 saatte bir)
static func _edge_load(w, P: Dictionary) -> Dictionary:
	# v0.47: yuk sayimina birimin SEKTOR ATAMASI da girer (assign: uid -> kenar ili).
	# Tick-ici rezervasyon yetmiyordu: yola cikan birlikler yoldayken sayilmadigi icin
	# arkadaki her tick ayni "en iyi" kenara yollaniyor, ordu tek ayaga funnelliyordu.
	var ld: Dictionary = {}
	var assign: Dictionary = P.get("assign", {})
	for u in P["units"]:
		if not w.divisions.has(int(u)):
			continue
		var d = w.divisions[int(u)]
		var f: int = -1
		if d.attack_target != -1:
			f = int(d.attack_target)
		elif not d.path.is_empty():
			f = int(d.path[d.path.size() - 1])
			if not P["edge"].has(f):
				f = -1   # yuruyus kenara degil, konumlanma noktasina: atamayi say (asagida)
		if f == -1:
			var a0: int = int(assign.get(int(u), -1))
			if a0 != -1 and P["edge"].has(a0):
				f = a0
		if f != -1:
			ld[f] = int(ld.get(f, 0)) + 1
	return ld

static func order_tick(w, P: Dictionary) -> void:
	var side: int = int(P["side"])
	var edge: Array = P["edge"]
	if edge.is_empty():
		return
	var ld: Dictionary = _edge_load(w, P)
	var st: int = stance_of(w, int(P["army"]))
	var waiting: bool = bool(P.get("waiting", false))
	var lc: Dictionary = {}   # toplanma illerinin yuku (savas beklerken yayilsinlar)
	# v0.47 GENIS HAT (HOI4 "offensive line"): saldiranlar hattin TUM genisligine esit yayilir.
	# Her kenar ilinin ADIL PAYI = saldiran sayisi / kenar sayisi (ust sinir tarz yigini).
	# Hat genisken pay incedir -> butun cephe AGIR AGIR birlikte ilerler ve gedik kalmaz;
	# cephe daralinca pay kalinlasir -> dar koridor taarruzunun eski davranisi geri doner.
	var fair: int = clampi(int(ceil(float(P["units"].size()) / maxf(float(edge.size()), 1.0))), 1, int(STANCE_STACK[st]))
	if not P.has("assign"):
		P["assign"] = {}
	var assign: Dictionary = P["assign"]
	var launch_edges: Dictionary = {}   # launch -> bitisik oldugu kenar (edge) illeri
	for l0 in P["launch"]:
		var les: Array = []
		for nb0 in w.provs[int(l0)]["neighbors"]:
			if edge.has(int(nb0)):
				les.append(int(nb0))
		launch_edges[int(l0)] = les
	# v0.48: cikis illerindeki dost birlik sayimi cagri basina BIR kez — oncesi her birim
	# icin kenar x launch x il-ici taramayla ~50 bin islem/plan/tick yapiyordu.
	var all_in0: Dictionary = {}
	for l00 in launch_edges.keys():
		var cnt0: int = 0
		for fid0 in w.prov_units[int(l00)]:
			var fd0 = w.divisions[int(fid0)]
			if fd0.alive and fd0.side == side:
				cnt0 += 1
		all_in0[int(l00)] = cnt0
	for uid in P["units"]:
		var ui: int = int(uid)
		if not w.divisions.has(ui):
			continue
		var u = w.divisions[ui]
		# v0.47: bayat sektor atamasi temizligi (kenar alindi/kaybedildi)
		var my_a: int = int(assign.get(ui, -1))
		if my_a != -1 and not edge.has(my_a):
			assign.erase(ui)
			my_a = -1
		# Dikkatli tarz: yipranan birlik saldiriyi keser
		if u.attack_target != -1 and u.org < float(STANCE_BREAK[st]) * u.org_max:
			u.attack_target = -1
			u.path = []
			u.progress = 0.0
			continue
		if u.embarked or u.routed or not u.path.is_empty() or u.attack_target != -1 or u.support_target != -1 or u.hold or w.garrison_hold(u):
			continue   # v0.50: "yerinde kal" emri verilmiş birlik taarruza cekilmez
		if u.org < float(STANCE_MIN_ORG[st]) * u.org_max or w.hour - u.last_fight < int(STANCE_REST[st]):
			# v0.47: asiri yigin (ikmal olumu) ilinde org'suz birlik bile yer degistirebilir —
			# olum kapanindan kacamaz halde beklemesin. Saglikli ilde yerinde dinlenir.
			if w.prov_units[u.prov].size() <= 12:
				continue
		# 1) bulundugu ilin komsusu olan kenar illerinden ADIL PAYI asmayanlardan en az yuklu olan.
		#    v0.47 oncesi yigin capina (8/10/14) kadar tek kenara yigiliniyordu: 30 birliklik ordu
		#    7 il genisligindeki hatta yalniz 1 kenara saldiriyor, cephenin %86'si bos kaliyordu.
		var best: int = -1
		var bl: int = fair
		for nb in w.provs[u.prov]["neighbors"]:
			var f: int = int(nb)
			if edge.has(f) and enemy_prov(w, f, side):
				var l: int = int(ld.get(f, 0))
				if my_a == f:
					l -= 1   # kendi rezervasyonu kendisini engellemesin: sahibi slotunu her zaman saldiriya cevirebilir
				if l < bl:
					bl = l
					best = f
		if best != -1:
			# Genis cephede tek sira kopma (gedik) olusmasin: bulundugu ilde arkada/yerde
			# baska dost birlik yoksa ve il dusmana komsuysa, yalniz kalan birlik ileri firlamasin.
			var stay_friends: int = 0
			for fid in w.prov_units[u.prov]:
				var fd = w.divisions[int(fid)]
				if fd.alive and fd.side == side and fd.path.is_empty() and fd.attack_target == -1:
					stay_friends += 1
			var coming: bool = false
			for o in P["units"]:
				if int(o) != ui and w.divisions.has(int(o)):
					var op: Array = w.divisions[int(o)].path
					if not op.is_empty() and int(op[op.size() - 1]) == u.prov:
						coming = true
						break
			if P["rem"].size() >= 3 and stay_friends <= 1 and coming:
				continue   # arkadan takviye gelene kadar ili tut, genis hat halinde ilerle
			u.path = [best]
			u.progress = 0.0
			u.attack_target = -1
			ld[best] = int(ld.get(best, 0)) + 1
			assign[ui] = best   # v0.47: bu kenar bu birligin sektoru — saldiri koparsa yine buraya sayilir
			continue
		# 2) v0.47 KAPSAMA GUDDUMLU KONUMLANMA: bitisikte saldirilacak kenar yoksa birlik,
		#    KAPSANMAYAN kenar iline en uygun cikis iline yurur. "Launch'ta sirasini bekliyor"
		#    dondurmesi kalkti: hat boyunca yeniden konumlanir, boylece ordu cizilen hattin
		#    tum genisliginden ilerler (tek ayakta mahsur kalmaz).
		var stage_cap: int = mini(14, maxi(8, int(STANCE_STACK[st]) * 2))
		var stage: int = -1
		var stage_edge: int = -1
		var bd: float = 1.0e18
		for e0 in edge:
			var e_i: int = int(e0)
			var el: int = int(ld.get(e_i, 0))
			if e_i == my_a:
				el -= 1   # kendi sektorunun rezervasyonu baskasi icin gecerli, kendisi icin degil
			if el >= fair:
				continue   # bu kenar adil payini almis; acik olan kenara git
			for l1 in launch_edges.keys():
				if not launch_edges[int(l1)].has(e_i):
					continue
				var lpi: int = int(l1)
				# SERT kap: cikis ilindeki TUM dost birlikler (v0.48: cagri basina bir kez
				# onhesaplanir; onceki hali birim x kenar x launch x il-ici tarama yapiyordu).
				# Birimin KENDI ilinde kendisi asagida cikarilir.
				var all_in: int = int(all_in0.get(lpi, 0)) + int(lc.get(lpi, 0))
				if int(u.prov) == lpi:
					all_in -= 1
				if all_in >= stage_cap:
					continue   # tek cikis ilinde asiri yigilmama (ornegin Rotterdam=57)
				var d: float = (w.provs[lpi]["label"] - w.provs[int(u.prov)]["label"]).length()
				# ayni tick'te bircok birlik ayni cikisa akmasin: rezervasyon basina ceza
				d += (85.0 if not waiting else 60.0) * float(lc.get(lpi, 0))
				if d < bd:
					bd = d
					stage = lpi
					stage_edge = e_i
		if stage != -1:
			if stage != u.prov:
				lc[stage] = int(lc.get(stage, 0)) + 1
				DefenseScript.send_unit(w, ui, stage)
			if stage_edge != -1:
				ld[stage_edge] = int(ld.get(stage_edge, 0)) + 1
				assign[ui] = stage_edge   # v0.47: yoldaki birlik sektorune bagli kalir (funnel onlenir)

static func tick(w) -> void:
	for aid in w.offenses.keys():
		var P: Dictionary = w.offenses[aid]
		if not w.armies.has(aid):
			for u0 in P["units"]:
				w.off_units.erase(int(u0))
			w.offenses.erase(aid)
			continue
		var was_waiting: bool = bool(P.get("waiting", false))
		# v0.48: plan tazeleme maliyeti cephe degisimine baglanir. PASIF plan: gunde bir kez.
		# BEKLEYEN (savas oncesi toplanan) plan: koridoru yalniz cephe/ctrl degisince (epoch)
		# ya da 12 saatte bir tazelenir — bekleyen koridor ctrl degismedikce sabittir.
		# Aktif gercek taarruz her tick tazelenir. Bonus her tick birikir.
		var inactive: bool = not bool(P["active"])
		var rr: int = int(P.get("rr_hour", -1000000))
		var need_rr: bool
		if inactive:
			need_rr = w.hour - rr >= 24 or w.hour % 24 == 2
		elif was_waiting:
			need_rr = (w._fr_epoch != int(P.get("rr_epoch", -1))) or w.hour - rr >= 12
		else:
			need_rr = true
		if need_rr:
			refresh_plan(w, P)
			P["rr_hour"] = w.hour
			P["rr_epoch"] = w._fr_epoch
			if P["rem"].is_empty() and not P.get("next", []).is_empty():
				_advance_stage(w, int(aid), P)
			w.armies[aid]["verdict"] = assess(w, P)
			if was_waiting and not bool(P["waiting"]) and not P["rem"].is_empty():
				# v0.43: savas acildiginda bekleyen planin yasi sifirlanir, biriken hazirlik bonusu korunur
				P["created"] = w.hour
				if bool(P["active"]):
					P["started"] = w.hour
					_announce(w, int(aid), P)
		_update_bonus(w, int(aid), P, 3)
		if not bool(P["active"]):
			continue
		if P["rem"].is_empty():
			_complete(w, int(aid), P)
			continue
		# saldiranlari temizle (olu / denizde)
		var alive: Array = []
		for u in P["units"]:
			var ui: int = int(u)
			if w.divisions.has(ui) and w.divisions[ui].alive and not w.divisions[ui].embarked and int(w.divisions[ui].side) == int(P["side"]):
				alive.append(ui)
			else:
				w.off_units.erase(ui)
		P["units"] = alive
		# v0.47: plandan dusen birliklerin sektor atamalari da dussun
		if P.has("assign"):
			for ak in P["assign"].keys():
				if not alive.has(int(ak)):
					P["assign"].erase(int(ak))
		# eksik kalirsa ordunun dinc birliklerinden tamamla
		if alive.size() < int(P["need"]):
			var more: Array = pick_attackers(w, P, int(P["need"]) - alive.size(), alive)
			for m in more:
				P["units"].append(int(m))
				w.off_units[int(m)] = int(aid)
			DefenseScript.mark_manual(w, more)
			_refill_lines(w, more)
		if P["units"].is_empty():
			stop(w, int(aid))
			w.say("%s: saldırı birlikleri kalmadı, taarruz durdu." % String(w.armies[aid]["name"]), int(P["side"]))
			continue
		if P["edge"].is_empty():
			stop(w, int(aid))
			w.say("%s: hedefe kara yolu kalmadı, taarruz durdu." % String(w.armies[aid]["name"]), int(P["side"]))
			continue
		DefenseScript.mark_manual(w, P["units"])
		order_tick(w, P)

static func _complete(w, aid: int, P: Dictionary) -> void:
	var nm: String = String(w.armies[aid]["name"])
	var side: int = int(P["side"])
	_release_attackers(w, P)
	w.offenses.erase(aid)
	w.armies[aid]["atk_on"] = false
	w.armies[aid]["verdict"] = V_NONE
	w.say("%s: taarruz hedefine ulaştı." % nm, side)

# Ele gecirilen iller (caps: [[il, taraf], ...]): bu planin koridorundaysa "kazanilan" listesine girer
static func on_captures(w, caps: Array) -> void:
	if w.offenses.is_empty() or caps.is_empty():
		return
	for aid in w.offenses.keys():
		var P: Dictionary = w.offenses[aid]
		if not bool(P["active"]):
			continue
		for c in caps:
			if int(c[1]) == int(P["side"]) and P["corridor"].has(int(c[0])) and not P["gained"].has(int(c[0])):
				P["gained"].append(int(c[0]))

# ------------------------------------------------------------------ kayit
static func serialize(w) -> Array:
	var out: Array = []
	for aid in w.offenses.keys():
		var P: Dictionary = w.offenses[aid]
		out.append({"army": int(P["army"]), "side": int(P["side"]), "taps": P["taps"], "targets": P["targets"],
			"active": bool(P["active"]), "units": P["units"], "gained": P["gained"],
			"created": int(P["created"]), "started": int(P["started"]), "bonus": float(P.get("bonus", 0.0)),
			"next": P.get("next", []), "stage": int(P.get("stage", 1)), "sich": bool(P.get("sichelschnitt", false)),
			"assign": P.get("assign", {})})
	return out

static func deserialize(w, arr: Array) -> void:
	w.offenses = {}
	w.off_units = {}
	for d in arr:
		var dd: Dictionary = d
		var aid: int = int(dd["army"])
		if not w.armies.has(aid):
			continue
		var taps: Array = []
		for t in dd.get("taps", []):
			taps.append(int(t))
		var targets: Array = []
		for t2 in dd.get("targets", []):
			targets.append(int(t2))
		var units: Array = []
		for u in dd.get("units", []):
			if w.divisions.has(int(u)):
				units.append(int(u))
		var gained: Array = []
		for g in dd.get("gained", []):
			gained.append(int(g))
		var nexts: Array = []
		for st in dd.get("next", []):
			var line: Array = []
			for t3 in st:
				line.append(int(t3))
			nexts.append(line)
		var P: Dictionary = {"army": aid, "side": int(dd["side"]), "taps": taps, "targets": targets,
			"next": nexts, "stage": int(dd.get("stage", 1)),
			"active": bool(dd.get("active", false)), "units": units, "gained": gained,
			"created": int(dd.get("created", 0)), "started": int(dd.get("started", -1)), "bonus": float(dd.get("bonus", 0.0))}
		P["sichelschnitt"] = bool(dd.get("sich", false))
		var asg: Dictionary = {}
		for ak in dd.get("assign", {}).keys():
			if units.has(int(ak)):
				asg[int(ak)] = int(dd["assign"][ak])
		P["assign"] = asg
		refresh_plan(w, P)
		w.offenses[aid] = P
		if bool(P["active"]):
			for u2 in units:
				w.off_units[int(u2)] = aid

# ------------------------------------------------------------------ cok asamali plan (v0.27)
# Dokunulan illerden yeni hat; onceki hatlarda olan iller cikarilir
static func stage_line(w, P: Dictionary, taps: Array) -> Array:
	var side: int = int(P["side"])
	var used: Dictionary = {}
	for t in P["targets"]:
		used[int(t)] = true
	for st in P.get("next", []):
		for t2 in st:
			used[int(t2)] = true
	var clean: Array = []
	for t3 in taps:
		if plan_prov(w, int(t3), side, true) and not used.has(int(t3)):
			clean.append(int(t3))
	var out: Array = []
	for p in target_line(w, side, clean):
		if not used.has(int(p)):
			out.append(int(p))
	return out

# Cizim modu taslagi: bir onceki hattan yeni hatta ok
static func preview_stage(w, aid: int, taps: Array) -> Dictionary:
	if not w.offenses.has(aid):
		return {}
	var P: Dictionary = w.offenses[aid]
	var line: Array = stage_line(w, P, taps)
	if line.is_empty():
		return {}
	var nx: Array = P.get("next", [])
	var prev: Array = nx[nx.size() - 1] if not nx.is_empty() else P["targets"]
	var no: int = int(P.get("stage", 1)) + nx.size() + 1
	return {"targets": line, "rem": line, "corridor": [], "arrow": arrow_spec(w, line, {"launch": prev, "edge": []}),
		"need": int(P.get("need", 0)), "stage": no, "label": "%d. aşama" % no, "waiting": false}

static func add_stage(w, aid: int, taps: Array) -> Dictionary:
	if not w.offenses.has(aid):
		return {"ok": false, "msg": "Önce birinci hedef hattını çiz."}
	var P: Dictionary = w.offenses[aid]
	var nx: Array = P.get("next", [])
	if nx.size() >= MAX_STAGES - 1:
		return {"ok": false, "msg": "Bir planda en çok %d hedef hattı olabilir." % MAX_STAGES}
	var line: Array = stage_line(w, P, taps)
	if line.is_empty():
		return {"ok": false, "msg": "Yeni aşama için önceki hattın dışında bir düşman bölgesine dokun."}
	nx.append(line)
	P["next"] = nx
	w.jcmd(int(P["side"]), "ordu %d yeni asama ekledi: %d bolge" % [aid, line.size()])
	refresh_plan(w, P)
	var no: int = int(P.get("stage", 1)) + nx.size()
	return {"ok": true, "msg": "%d. aşama eklendi: %d bölge. Önceki hat alınınca ordu kendiliğinden devam eder." % [no, line.size()]}

static func pop_stage(w, aid: int) -> void:
	if not w.offenses.has(aid):
		return
	var P: Dictionary = w.offenses[aid]
	var nx: Array = P.get("next", [])
	if not nx.is_empty():
		nx.pop_back()
		refresh_plan(w, P)

# Gecerli hat tamamen bizde: siradaki hatta gec. Hepsi alinmissa false.
static func _advance_stage(w, aid: int, P: Dictionary) -> bool:
	while not P.get("next", []).is_empty():
		P["targets"] = P["next"].pop_front()
		P["stage"] = int(P.get("stage", 1)) + 1
		refresh_plan(w, P)
		if not P["rem"].is_empty():
			if bool(P["active"]):
				P["started"] = w.hour
			w.say("%s: hedef hattı alındı, %d. aşamaya geçildi." % [String(w.armies[aid]["name"]), int(P["stage"])], int(P["side"]))
			return true
	return false

# ------------------------------------------------------------------ yapay zeka (v0.24)
# Ayni komutlari kullanir: plan cizer, planlama bonusunu bekler, gorusu uygunsa yurutur.
static func _value(w, p: int) -> float:
	var c: Variant = w.provs[p]["city"]
	return 0.0 if c == null else float(c["rank"])

static func _announce(w, aid: int, P: Dictionary) -> void:
	if P["rem"].is_empty():
		return
	var where: String = String(w.provs[int(P["rem"][P["rem"].size() - 1])]["name"])
	if int(P["side"]) == w.player_side:
		w.say("%s: savaş başladı, hazır bekleyen taarruz yürüyor (%s)." % [String(w.armies[aid]["name"]), where], w.player_side)
	else:
		w.say("Düşman taarruzu: %s, %s yönünde saldırıya geçti." % [String(w.armies[aid]["name"]), where], w.player_side)

static func ai_plan(w, side: int, nation: String = "") -> int:
	var agg: int = w.aggressor_side()
	var is_agg: bool = nation == "" and agg > 0 and side == agg
	var is_def: bool = nation != "" or (agg > 0 and side != agg)
	var hold: bool = w.ai_hold_fire()
	var aids: Array = []
	for aid in w.armies.keys():
		if int(w.armies[aid]["side"]) == side and w.army_nation(int(aid)) == nation:
			aids.append(int(aid))
	aids.sort()
	var n_off: int = 0
	for a0 in aids:
		if w.offenses.has(a0):
			n_off += 1
	var frac: float = 0.7 if is_agg else (0.35 if is_def else 0.5)
	var max_off: int = maxi(1, int(ceil(float(aids.size()) * frac)))
	var bold: bool = not is_def   # riskli gorunen taarruzu goze alir
	var started: int = 0
	# v0.50 (fork): "Orak Darbesi" — meta.ai_strategy tanimliysa saldirgan YZ'i 4 fazli plan yonetir:
	# zirhli kol asama asama yarer, kanat ordulari koridoru tek hatla tutar, cep temizlenir,
	# sonra genel YZ. Yonettigi ordular bu dongude genel taarruza girmez.
	var skip: Dictionary = {}
	if is_agg and not hold:
		skip = strategy_tick(w, side, aids)
	for a1 in aids:
		w.armies[a1]["pockets"] = not hold and nation == "" and not skip.has(a1)
		if skip.has(a1):
			continue
		if w.offenses.has(a1):
			started += _ai_manage(w, int(a1), bold, hold)
		elif n_off < max_off:
			if _ai_new(w, side, int(a1), is_agg, is_def, hold):
				n_off += 1
	return started

# Var olan YZ planini yurut / birak
static func _ai_manage(w, aid: int, bold: bool, hold: bool) -> int:
	var P: Dictionary = w.offenses[aid]
	refresh_plan(w, P)
	# v0.46.14: gunluk YZ turu 3 saatlik tick ile ayni kurali kullansin — son hedef
	# alindiysa plani silme, siradaki asamaya gec (silme yalniz asama da bittiyse).
	if P["rem"].is_empty() and not P.get("next", []).is_empty() and _advance_stage(w, aid, P):
		return 0
	if P["rem"].is_empty() or P["edge"].is_empty():
		delete_plan(w, aid)
		return 0
	var v: int = assess(w, P)
	if not bool(P["active"]):
		var age: int = w.hour - int(P["created"])
		var ready: float = float(P.get("bonus", 0.0)) / maxf(bonus_cap(w, aid), 0.01)
		var go: bool = false
		if bool(P["waiting"]):
			go = true
		elif not hold:
			var is_sich: bool = bool(P.get("sichelschnitt", false))
			if v == V_GOOD:
				go = ready >= 0.45 or age >= 72
			elif v == V_RISKY and bold:
				go = ready >= 0.55 and age >= 36
			elif v == V_BAD and bold and is_sich and ready >= 0.80 and age >= 48:
				go = true   # v0.43: yuksek hazirlikli Sichelschnitt bekleme dongusune girmesin
		if not go and not hold and not bool(P["waiting"]):
			# v0.44: iki taraf da risk alabilir
			var det: Dictionary = assess_detail(w, P)
			# v0.50 (fork): org temelli risk — cikis cephesindeki savunanlar yipranmissa (soft)
			# veya sayica ezici ustunlugumuz varsa (few) bonus dolmasi beklenmez
			var soft: bool = enemy_unready(w, P)
			var few: bool = int(det["def_n"]) * 3 <= int(det["att_n"])
			if int(det["def_n"]) <= 2 and int(det["att_n"]) >= 3 * maxi(1, int(det["def_n"])):
				go = true   # zayif savunma: tam hazirlik beklenmez
			elif v == V_RISKY and age >= 48 and ready >= 0.5:
				go = true
			elif v == V_BAD and bold and age >= 48 and float(det["ratio"]) >= 0.65:
				go = true   # yoklama saldirisi
			elif soft and (v == V_GOOD or (v == V_RISKY and age >= 24)):
				go = true   # v0.50: dusman hatti yipranmis — hazirlik dolmadan vur
			elif soft and few and v == V_BAD:
				go = true   # v0.50: hem az hem yipranmis savunma: kirmizi goruste bile
		if go:
			var r: Dictionary = execute(w, aid)
			if bool(r["ok"]):
				if not bool(r["waiting"]):
					_announce(w, aid, P)
				return 1
		elif age >= 168 and not bool(P["waiting"]):
			if bool(P.get("sichelschnitt", false)):
				w.armies[aid]["sich_cd"] = w.hour + 48   # v0.43: ayni plani ertesi gun tekrar kurmasin
			_cool(w, P)   # v0.50: basarisiz hedefleri 10 gun serinlet
			delete_plan(w, aid)
		return 0
	if bool(P["waiting"]):
		return 0
	var run: int = w.hour - int(P["started"])
	if (run >= (168 if bool(P.get("sichelschnitt", false)) else 72) and v == V_BAD) or (run >= 240 and P["gained"].is_empty()):
		if bool(P.get("sichelschnitt", false)):
			w.armies[aid]["sich_cd"] = w.hour + 48
		_cool(w, P)   # v0.50: tikandi — ayni hedeflere 10 gun yeniden saldirmasin
		delete_plan(w, aid)   # sonra yeni hat dene
	return 0

# Cephede bitisik illerden en cok k'lik kume
static func _cluster(w, front: Array, anchor: int, k: int) -> Array:
	var out: Array = [anchor]
	var h: int = 0
	while h < out.size() and out.size() < k:
		for nb in w.provs[int(out[h])]["neighbors"]:
			if out.size() < k and front.has(int(nb)) and not out.has(int(nb)):
				out.append(int(nb))
		h += 1
	return out

# v0.42: Sichelschnitt (Orak Darbesi) tarihsel yarma doktrini
# Lüksemburg -> Arlon/Bastogne -> Sedan -> Charleville -> Hirson -> Cambrai/Saint-Quentin -> Arras -> Lille -> Dunkerque
static func _ai_sichelschnitt(w, side: int, aid: int, is_agg: bool, hold: bool) -> bool:
	if not is_agg or hold:
		return false
	# v0.50: senaryonun kendi strateji katmani (ai_strategy) varsa kodlanmis Sichelschnitt
	# devre disi — iki sürücü aynı orduları itişmesin
	if not w.meta.get("ai_strategy", {}).is_empty():
		return false
	if int(w.armies[aid].get("sich_cd", 0)) > w.hour:
		return false
	# v0.43: yalnizca 3 ozel darbe ordusu Sichelschnitt yapsin; 16. Ordu ve OKH kanat/cephe tutsun
	var aname: String = String(w.armies[aid].get("name", ""))
	var stage_names: Array = []
	if "Kleist" in aname:
		stage_names = [["Lüksemburg", "Arlon", "Sedan"], ["Charleville", "Hirson", "Cambrai"], ["Arras", "Lille", "Dunkerque"]]
	elif "4. Ordu" in aname:
		stage_names = [["Bastogne", "Namur", "Charleville"], ["Hirson", "Saint-Quentin", "Cambrai"], ["Arras", "Lille"]]
	elif "12. Ordu" in aname:
		stage_names = [["Lüksemburg", "Arlon"], ["Sedan", "Charleville"]]
	else:
		return false
	var valid_stages: Array = []
	for st in stage_names:
		var ids: Array = []
		for nm in st:
			if w.city_index.has(nm):
				var pid: int = int(w.city_index[nm])
				if enemy_prov(w, pid, side) or future_enemy(w, pid, side):
					ids.append(pid)
		if not ids.is_empty():
			valid_stages.append(ids)
	if valid_stages.is_empty() and w.city_index.has("Paris") and enemy_prov(w, int(w.city_index["Paris"]), side):
		valid_stages = [[int(w.city_index["Paris"])]]   # v0.44: cep kapandiktan sonra Paris
	if valid_stages.is_empty():
		return false
	var r0: Dictionary = create_plan(w, aid, valid_stages[0])
	if not bool(r0.get("ok", false)):
		return false
	w.offenses[aid]["sichelschnitt"] = true
	for si in range(1, valid_stages.size()):
		add_stage(w, aid, valid_stages[si])
	w.armies[aid]["stance"] = 2 if ("Kleist" in aname or "4. Ordu" in aname) else 1
	return true

static func _ai_new(w, side: int, aid: int, is_agg: bool, is_def: bool, hold: bool) -> bool:
	var live: Array = _army_live(w, aid)
	if live.size() < AI_MIN_ARMY:
		return false
	var org: float = 0.0
	var center := Vector2.ZERO
	for u in live:
		org += u.org / maxf(u.org_max, 1.0)
		center += w.provs[int(u.prov)]["label"]
	org /= float(live.size())
	center /= float(live.size())
	if org < AI_ORG_READY:
		return false
	if _ai_sichelschnitt(w, side, aid, is_agg, hold):
		return true
	var taken: Dictionary = {}
	for a2 in w.offenses.keys():
		if int(w.offenses[a2]["side"]) == side:
			for t in w.offenses[a2]["targets"]:
				taken[int(t)] = true
	var front: Array = []
	for p in front_enemy(w, side, is_agg):
		var pi: int = int(p)
		if taken.has(pi):
			continue
		if hold and enemy_prov(w, pi, side):
			continue
		if is_def and not w.originally_owned(pi, side):
			# v0.50 (fork): savunan taraf kaybettigini geri alir; ama dusman sinirini bos
			# biraktiysa (il bos + cevresinde en cok 2 birlik) planli taarruzla da girer
			if w.army_nation(aid) != "" or not undefended(w, side, pi, 0, 2):
				continue
		if w.army_nation(aid) != "" and String(w.provs[pi].get("country", "")) != w.army_nation(aid):
			continue
		front.append(pi)
	if front.is_empty():
		return false
	# v0.40: adaylari secarken tahkimat (bunk) cezasi ve Ardenler/Mans koridor agirligi uygula; 5 farkli kume dene
	var scored: Array = []
	var ardennes: Array = ["Sedan", "Hirson", "Arlon", "Bastogne", "Charleville", "Dinant", "Cambrai", "Arras", "Amiens", "Calais"]
	for p2 in front:
		var pi2: int = int(p2)
		var bk2: float = float(w.provs[pi2].get("bunk", 0))
		var nm2: String = String(w.provs[pi2].get("name", ""))
		var ard_b: float = -70.0 if (is_agg and ardennes.has(nm2)) else 0.0
		var bpen: float = bk2 * (180.0 if is_agg else 80.0)
		scored.append([(w.provs[pi2]["label"] - center).length() - 40.0 * _value(w, pi2) + bpen + ard_b, pi2])
	scored.sort_custom(_cmp_pair)
	var width: int = clampi(int(round(float(live.size()) / 4.0)), 1, 5)
	var cands: Array = []
	var used_c: Dictionary = {}
	for e in scored:
		if cands.size() >= 5:
			break
		if used_c.has(int(e[1])):
			continue
		var cl: Array = _cluster(w, front, int(e[1]), width)
		cands.append(cl)
		for cx in cl:
			used_c[int(cx)] = true
	# derin hedef: cepheye en cok 5 adimdaki en degerli sehir
	if not is_def:
		var df: Dictionary = bfs_enemy(w, side, front, is_agg)
		var obj: int = -1
		var os: float = -1.0e18
		# v0.50 (fork): stratejik faz 3'te (cep temizlendi, genel taarruz) dusman baskenti
		# oncelikli hedef olur: 10 adim menzil ve +400 puan
		var goal_cap: int = int(w.sides[w.other(side)]["capital"])
		for q in df.keys():
			var qi: int = int(q)
			var goal: bool = qi == goal_cap and int(w.ai_strat.get("phase", 0)) == 3
			if int(df[q]) < 1 or int(df[q]) > (10 if goal else 5) or _value(w, qi) <= 0.0 or taken.has(qi):
				continue
			if is_agg and int(w.provs[qi].get("bunk", 0)) >= 3 and not goal:
				continue
			if hold and enemy_prov(w, qi, side):
				continue
			var sc: float = 100.0 * _value(w, qi) - 30.0 * float(df[q]) - 0.3 * (w.provs[qi]["label"] - center).length() + (400.0 if goal else 0.0)
			if sc > os:
				os = sc
				obj = qi
		if obj != -1:
			cands.append([obj])
	var best: Array = []
	var best_s: float = -1.0
	var best_r: float = 0.0
	for taps in cands:
		var P: Dictionary = preview(w, side, aid, taps)
		if P["rem"].is_empty() or P["edge"].is_empty() or (hold and not bool(P["waiting"])):
			continue
		var det: Dictionary = assess_detail(w, P)
		var v: int = int(det["verdict"])
		var soft: bool = enemy_unready(w, P)   # v0.50: cikis cephesindeki savunanlar yipranmis/bos
		var max_bunk_pre: int = 0
		for tp in P["edge"]:
			max_bunk_pre = maxi(max_bunk_pre, int(w.provs[int(tp)].get("bunk", 0)))
		var probe_ok: bool = is_agg and max_bunk_pre <= 1 and float(det["ratio"]) >= 0.65
		if not bool(P["waiting"]):
			# v0.50 (fork): yeni basarisiz olmus hedefe (10 gun serinleme) ve org'u saglam
			# savunan tahkimata körlemesine girme; yipranmis savunan (soft) istisnadir
			if _cooled(w, P):
				continue
			if not probe_ok and v != V_GOOD and not soft and fort_edge(w, P) >= 2:
				continue
			if not probe_ok and (v == V_BAD or (v == V_RISKY and is_def and not soft)):
				continue
		var val: float = 0.0
		for t2 in P["targets"]:
			val += _value(w, int(t2))
		var dist: float = (w.provs[int(taps[0])]["label"] - center).length()
		# v0.37: Agir tahkimatli (Maginot) hedeflerden kacin, zirhli birliklerle acik yarma koridorunu tercih et
		var max_bunk: int = 0
		for t3 in P["edge"]:
			max_bunk = maxi(max_bunk, int(w.provs[int(t3)].get("bunk", 0)))
		var bunk_pen: float = 1.0
		if max_bunk >= 4:
			bunk_pen = 0.08 if is_agg else 0.5
		elif max_bunk >= 3:
			bunk_pen = 0.40 if is_agg else 0.75
		var has_arm: bool = false
		for ua in live:
			if w.cls_of(ua) == "arm" or w.cls_of(ua) == "mot":
				has_arm = true
				break
		var arm_mult: float = 1.45 if (is_agg and has_arm and max_bunk <= 1) else 1.0
		var score: float = (0.1 + minf(float(det["ratio"]), 4.0)) * (1.0 + 0.2 * val) * bunk_pen * arm_mult / (1.0 + dist / 600.0)
		if score > best_s:
			best_s = score
			best = taps
			best_r = float(det["ratio"])
	if best.is_empty():
		return false
	w.armies[aid]["stance"] = 0 if is_def else (2 if is_agg and best_r >= 1.15 else 1)
	return bool(create_plan(w, aid, best)["ok"])

# ------------------------------------------------------------------ v0.50 (fork): stratejik faz sistemi "Orak Darbesi"
# Hedefte en cok max_here, hedef + cevresinde toplam en cok max_around dusman birligi: bos birakilmis cephe
static func undefended(w, side: int, p: int, max_here: int, max_around: int) -> bool:
	var total: int = _foe_count(w, side, p)
	if total > max_here:
		return false
	for nb in w.provs[p]["neighbors"]:
		if int(w.ctrl[int(nb)]) == w.other(side):
			total += _foe_count(w, side, int(nb))
	return total <= max_around

# Cikis cephesinde dolu en yuksek bunker seviyesi
static func fort_edge(w, P: Dictionary) -> int:
	var lvl: int = 0
	for e in P.get("edge", []):
		if _foe_count(w, int(P["side"]), int(e)) > 0:
			lvl = maxi(lvl, int(w.provs[int(e)].get("bunk", 0)))
	return lvl

static func _foe_count(w, side: int, p: int) -> int:
	var n: int = 0
	for id in w.prov_units[p]:
		if w.divisions.has(id) and int(w.divisions[id].side) != side:
			n += 1
	return n

# Cikis cephesindeki savunanlar yipranmis (ortalama org < %60) ya da hic yok
static func enemy_unready(w, P: Dictionary) -> bool:
	var n: int = 0
	var org: float = 0.0
	for e in P.get("edge", []):
		for id in w.prov_units[int(e)]:
			if not w.divisions.has(id):
				continue
			var u = w.divisions[id]
			if int(u.side) != int(P["side"]):
				n += 1
				org += u.org / maxf(u.org_max, 1.0)
	return n == 0 or org / float(n) < 0.6

# Baskentinden kara baglantisi kesilmis (cepteki) dusman birligi sayisi
static func pocketed_enemy(w, side: int) -> int:
	var foe: int = w.other(side)
	var cap: int = int(w.sides[foe]["capital"])
	if int(w.ctrl[cap]) != foe:
		return 0   # v0.50 fix: baskent dusmusse "cep" tanimsizdir — faz 2 bosuna beklemesin
	var seen: Dictionary = {}
	var queue: Array = [cap]
	seen[cap] = true
	var h: int = 0
	while h < queue.size():
		for nb in w.provs[int(queue[h])]["neighbors"]:
			var q: int = int(nb)
			if not seen.has(q) and int(w.ctrl[q]) == foe:
				seen[q] = true
				queue.append(q)
		h += 1
	var cnt: int = 0
	for u in w.divisions.values():
		if int(u.side) == foe and u.alive and not u.embarked and not seen.has(int(u.prov)):
			cnt += 1
	return cnt

# v0.50: basarisiz planin hedeflerini 10 gun serinlet — YZ ertesi gun ayni olumsuz hedefe
# yeniden saldirmasin (sich_cd yalniz Sichelschnitt ordusunu kapsiyordu)
static func _cool(w, P: Dictionary) -> void:
	var cd: Dictionary = w.ai_strat.get("cooldown", {})
	for t in P["targets"]:
		cd[str(int(t))] = w.hour + 24 * 10
	w.ai_strat["cooldown"] = cd

static func _cooled(w, P: Dictionary) -> bool:
	var cd: Dictionary = w.ai_strat.get("cooldown", {})
	for t in P["targets"]:
		if int(cd.get(str(int(t)), 0)) > w.hour:
			return true
	return false

# "Orak darbesi" (meta.ai_strategy). 1: zirhli kol asamalari yarer, kanat/hold ordulari savunur
# 2: cep temizlenir  3: genel YZ (baskent oncelikli)  4: yarma tutmadiysa genel YZ, zorla taarruz yok
static func strategy_tick(w, side: int, aids: Array) -> Dictionary:
	var S: Dictionary = w.meta.get("ai_strategy", {})
	var skip: Dictionary = {}
	if S.is_empty() or w.aggressor_side() != side:
		return skip
	var st: Dictionary = w.ai_strat
	if not st.has("phase"):
		st["phase"] = 1
		st["since"] = w.hour
		st["corridor"] = {}
		_concentrate(w, side, S, aids)
	var spear: Array = []
	var guard: Array = []
	var phase: int = int(st["phase"])
	for aid in aids:
		var key: String = String(w.armies[aid].get("key", ""))
		if S.get("spear", []).has(key):
			spear.append(aid)
		elif phase <= 2 and (S.get("guard", []).has(key) or S.get("hold", []).has(key)):
			skip[aid] = true   # kanat / Maginot karsisi: yalniz savunur
			if S.get("guard", []).has(key):
				guard.append(aid)
			if w.offenses.has(aid):
				delete_plan(w, aid)
	var age: int = w.hour - int(st["since"])
	if phase == 1:
		var stages: Array = S.get("stages", [])
		var reached: bool = false
		if not stages.is_empty():
			for nm in stages[stages.size() - 1]:
				if w.city_index.has(nm) and int(w.ctrl[int(w.city_index[nm])]) == side:
					reached = true
		if spear.is_empty() or reached or age > 24 * 60:
			_set_phase(w, st, spear, 2 if reached else 4)
		else:
			for aid3 in spear:
				if _strat_drive(w, st, side, aid3, stages):
					skip[aid3] = true
				if w.offenses.has(aid3):
					for p in w.offenses[aid3].get("corridor", []):
						st["corridor"][int(p)] = true
	elif phase == 2:
		if (age >= 24 * 10 and pocketed_enemy(w, side) <= 8) or age > 24 * 30:
			_set_phase(w, st, spear, 3)
	if int(st["phase"]) <= 2:
		_guard_corridor(w, st, side, guard)
	else:
		var lid: int = int(st.get("guard_line", -1))
		if w.def_lines.has(lid):
			# v0.50 fix: eskiden yalniz 'strat' bayragi siliniyordu — hat birlikleriyle birlikte
			# kalici olarak baglaniyor ve _guard_corridor ikinci bir hat aciyordu
			DefenseScript.delete_line(w, lid)
		st.erase("guard_line")
	return skip

static func _set_phase(w, st: Dictionary, spear: Array, ph: int) -> void:
	st["phase"] = ph
	st["since"] = w.hour
	if ph >= 3:
		st["corridor"] = {}
	for aid in spear:
		if w.offenses.has(aid) and bool(w.offenses[aid].get("strat", false)):
			delete_plan(w, aid)
	w.jcmd(w.aggressor_side(), "strateji asamasi %d" % ph)

# Baslangicta tum panzerler (ve ihtiyattaki motorlular) yarma kolunda toplanir (yalniz YZ)
static func _concentrate(w, side: int, S: Dictionary, aids: Array) -> void:
	var count: Dictionary = {}
	for aid in aids:
		if S.get("spear", []).has(String(w.armies[aid].get("key", ""))):
			count[aid] = w.army_units(aid).size()
	if count.is_empty():
		return
	var moved: Array = []
	for u in w.divisions.values():
		if int(u.side) != side or u.nation != "" or not u.alive or not w.armies.has(u.army):
			continue
		var key: String = String(w.armies[u.army].get("key", ""))
		if S.get("spear", []).has(key) or S.get("hold", []).has(key):
			continue
		var cls: String = String(w.cls_of(u))
		if cls == "arm" or (cls == "mot" and key == "g_res"):
			var best: int = -1
			for a in count.keys():
				if best == -1 or int(count[a]) < int(count[best]):
					best = int(a)
			u.army = best
			count[best] = int(count[best]) + 1
			moved.append(int(u.id))
	DefenseScript.release_units(w, moved)
	w.jcmd(side, "zirhlilar yarma koluna toplandi: +%d tumen" % moved.size())

# Koridorun kanatlarini kanat ordulariyla tutar: her gun cepheyle birlikte guncellenen tek savunma hatti
static func _guard_corridor(w, st: Dictionary, side: int, guard: Array) -> void:
	var foe: int = w.other(side)
	var front: Dictionary = {}
	for p in st.get("corridor", {}).keys():
		var around: Array = [int(p)]
		for nb in w.provs[int(p)]["neighbors"]:
			around.append(int(nb))
		for q in around:
			if front.has(q) or int(w.ctrl[q]) != side or w.blocked_arr[q] != 0:
				continue
			for n in w.provs[q]["neighbors"]:
				if int(w.ctrl[int(n)]) == foe:
					front[q] = true
					break
	if front.is_empty():
		return
	var mid := Vector2.ZERO
	for f in front.keys():
		mid += w.provs[int(f)]["label"]
	mid /= float(front.size())
	var scored: Array = []
	for u in w.divisions.values():
		if int(u.side) == side and u.alive and not u.embarked and guard.has(u.army) and not w.off_units.has(u.id):
			scored.append([(w.provs[int(u.prov)]["label"] - mid).length(), int(u.id)])
	scored.sort_custom(_cmp_pair)
	var units: Array = []
	for i in range(mini(scored.size(), front.size() * 5)):
		units.append(int(scored[i][1]))
	if units.is_empty():
		return
	var lid: int = int(st.get("guard_line", -1))
	if w.def_lines.has(lid) and bool(w.def_lines[lid].get("strat", false)):
		var fresh: Array = []
		for uid in units:
			if not w.def_lines[lid]["units"].has(uid):
				fresh.append(uid)
		DefenseScript.release_units(w, fresh)
		if w.def_lines.has(lid):
			var L: Dictionary = w.def_lines[lid]
			L["units"].append_array(fresh)
			L["provs"] = DefenseScript.chain_of(w, front.keys())
			L["army"] = -1
			DefenseScript.redistribute(w, L, true)
			return
	var res: Dictionary = DefenseScript.create(w, side, units, front.keys(), "manual", "")
	if bool(res["ok"]):
		st["guard_line"] = int(res["id"])
		w.def_lines[int(res["id"])]["strat"] = true
		w.def_lines[int(res["id"])]["army"] = -1

# Zirhli kolun asamali planini surdurur: yorulunca dinlenir, 6 gun ilerleyemezse yolu yeniden cizer
static func _strat_drive(w, st: Dictionary, side: int, aid: int, stages: Array) -> bool:
	var live: Array = _army_live(w, aid)
	if live.is_empty():
		return false
	var org: float = 0.0
	for u in live:
		org += u.org / maxf(u.org_max, 1.0)
	org /= float(live.size())
	var key: String = "a%d" % aid
	if not st.has(key):
		st[key] = {"gained": 0, "t": w.hour, "rest": false}
	var rec: Dictionary = st[key]
	w.armies[aid]["stance"] = 1
	if bool(rec["rest"]):
		if org < 0.7:
			stop(w, aid)
			return true
		rec["rest"] = false
		delete_plan(w, aid)   # dinlendi: guncel cepheden yeni yol
	elif org < 0.45:
		rec["rest"] = true
		stop(w, aid)
		return true
	if w.offenses.has(aid) and bool(w.offenses[aid].get("strat", false)):
		var P: Dictionary = w.offenses[aid]
		var g: int = P["gained"].size()
		if g != int(rec["gained"]) or w.hour - int(rec["t"]) <= 24 * 6:
			if g != int(rec["gained"]):
				rec["gained"] = g
				rec["t"] = w.hour
			if not bool(P["active"]):
				execute(w, aid)
			return true
		delete_plan(w, aid)   # 6 gundur ilerleme yok: yolu yeniden ciz
	var rest: Array = []   # henuz alinmamis hedefleri olan asamalar
	for names in stages:
		var ids: Array = []
		for nm in names:
			if w.city_index.has(nm) and int(w.ctrl[int(w.city_index[nm])]) != side:
				ids.append(int(w.city_index[nm]))
		if not ids.is_empty():
			rest.append(ids)
	if rest.is_empty():
		return false
	var made: Dictionary = create_plan(w, aid, rest[0])
	if not bool(made["ok"]):
		return false
	w.offenses[aid]["strat"] = true
	for i in range(1, rest.size()):
		add_stage(w, aid, rest[i])
	rec["gained"] = 0
	rec["t"] = w.hour
	if bool(execute(w, aid)["ok"]):
		_announce(w, aid, w.offenses[aid])
	return true
