extends RefCounted
## Savunma hatlari (v0.21) -- HOI4'teki "front line" (savunma hatti) emrine benzer, sade ve kalici.
##
## Fikir
##   * Hat = bir grup BIRLIK + bir grup SINIR BOLGESI. Birlikler hat boyunca mumkun oldugunca esit yayilir,
##     kendi topraklarindan (dusman/tarafsiz topraga girmeden) yuruyup yerlerini alir ve orada durur.
##   * Uc kurulum bicimi: "single" (tek bolge), "auto" (bir ulkeyle olan TUM sinir), "manual" (oyuncunun dokunarak
##     sectigi bolgeler; birden cok ulkeyi kapsayabilir).
##   * Bolge listesi hat kurulurken SABITLENIR: yeni bir ulkeye savas ilan edilince hat kendiliginden UZAMAZ; yeni
##     sinir icin yeni hat cizmek gerekir (oyuncu ya da YZ). Kaybedilen bolgeler hattan duser.
##   * Bir birlik en cok BIR hatta bagli olur; yeni hat cizilince secili birlikler eski hatlarindan ayrilir.
##   * Ordu-bagli hat: secim bir ordunun TAMAMIysa hat orduya baglanir, orduya sonradan katilan birlikler hatta girer.
##   * v0.22: Elle hareket/saldiri emri (cmd_move) alan birlik hatta BAGLI KALIR (manuel isaretlenir); emri
##     bitince hattina döner. Kalici cikis icin "Hattan çıkar" (cmd_line_release) kullanilir.
##   * v0.22: Manuel ilerlemede ele gecirilen sinir bolgeleri, orada birligi olan hatta cephe olarak eklenir;
##     cephe olmayan (iceride kalan) bolgeler hattan duser -- hat cepheyle birlikte kayar (on_captures).
## Veri world.gd'de tutulur: def_lines (id -> hat), next_line_id, line_free (elle hattan cikarilan birlikler). Bu dosya yalnizca mantiktir; her fonksiyon
## ilk parametre olarak dunyayi (w) alir. Hicbir savas mekanigi (saldiri, muharebe) icermez.
##
## Hat sozlugu:
##   id:int  side:int  kind:"single"|"auto"|"manual"  country:String (karsi ulke etiketi, "" olabilir)
##   provs:Array[int] (zincir sirali)  units:Array[int]  slot:Dictionary (birlik -> hedef il)
##   army:int (-1: birlik-bagli)  anchor:int (etiketin durdugu il)  sent:int (son gonderim saati)  created:int

const AI_DENSITY := 4.0          # agirligi 1 olan sinirda il basina hedef birlik (YZ)
const AI_STACK_CAP := 8          # v0.39: tek bir ilde toplanacak tercih edilen ust yigin siniri
const RESEND_HOURS := 12         # yerinde olmayan bosta birlikleri yeniden gonderme araligi

const COUNTRY_NAMES := {"GER": "Almanya", "FRA": "Fransa", "NED": "Hollanda", "BEL": "Belçika", "LUX": "Lüksemburg",
	"ESP": "İspanya", "POR": "Portekiz", "SPM": "İspanyol Fas", "OUT": "Dış bölge"}

# ------------------------------------------------------------------ sinir analizi
const HOSTILE_TAG := "HOSTILE"

static func country_name(w, tag: String) -> String:
	if tag == HOSTILE_TAG:
		return "%s cephesi" % w.side_label(w.other(w.player_side))
	if w.neutrals.has(tag):
		return String(w.neutrals[tag]["name"])
	return String(COUNTRY_NAMES.get(tag, tag))

# p (side'in) iline komsu YABANCI bolgeler: [{"nb": il, "country": etiket, "hostile": bool}]
# Dusman kontrolundeki bolge = hostile; savasta olmayan tarafsiz ulke (bloke) = hostile degil. Diger her sey sayilmaz.
static func facing(w, p: int, side: int) -> Array:
	var out: Array = []
	for nb in w.provs[p]["neighbors"]:
		var n: int = int(nb)
		if n <= 0 or n >= w.provs.size():
			continue
		var c: String = w.country_of_prov(n)
		if w.provs[n]["blocked"]:
			if (w.neutrals.has(c) and String(w.neutrals[c]["state"]) == "neutral") or (c != "" and w.diplo.has(c) and int(w.ctrl[n]) != side):
				var is_host: bool = w.diplo.has(c) and String(w.diplo[c].get("status", "barış")) == "savaş"
				out.append({"nb": n, "country": c, "hostile": is_host})
		elif int(w.ctrl[n]) == w.other(side):
			out.append({"nb": n, "country": c, "hostile": true})
		elif c != "" and int(w.ctrl[n]) != side and w.diplo.has(c):
			out.append({"nb": n, "country": c, "hostile": String(w.diplo[c].get("status", "barış")) == "savaş"})
	return out

# Hattin o ildeki "baskisi": dusmana bakan komsu 1.0, tarafsiza bakan 0.5
static func pressure(w, p: int, side: int) -> float:
	var s: float = 0.0
	for f in facing(w, p, side):
		s += 1.0 if bool(f["hostile"]) else 0.5
	return s

static func _cmp_comp(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return a.size() > b.size()
	return int(a[0]) < int(b[0])

# Bolgeleri bilesenlere ayirip her bileseni denizden denize (uctan uca) siraya dizer; buyuk bilesen once.
static func chain_of(w, plist: Array) -> Array:
	var fr: Dictionary = {}
	for p in plist:
		fr[int(p)] = 1.0
	var comps: Array = w._components(fr)
	comps.sort_custom(_cmp_comp)
	var out: Array = []
	for c in comps:
		out.append_array(w._front_chain(c))
	return out

# side'in sinir gruplari: ulke etiketi -> {"provs": zincir sirali Array, "hostile": bool}
static func border_groups(w, side: int, nation: String = "") -> Dictionary:
	var raw: Dictionary = {}
	var hostile: Dictionary = {}
	for p in range(1, w.provs.size()):
		if int(w.ctrl[p]) != side or w.provs[p]["blocked"]:
			continue
		if nation != "" and String(w.provs[p].get("country", "")) != nation:
			continue   # v0.33: Benelüks ordusu kendi ulkesinin sinirini tutar
		for f in facing(w, p, side):
			var c: String = String(f["country"])
			if not raw.has(c):
				raw[c] = {}
				hostile[c] = false
			raw[c][p] = true
			if bool(f["hostile"]):
				hostile[c] = true
	var out: Dictionary = {}
	for c2 in raw.keys():
		out[c2] = {"provs": chain_of(w, raw[c2].keys()), "hostile": bool(hostile[c2])}
	return out

# Hat cizilebilecek tum bolgeler: il -> [ulke etiketleri]
static func candidates(w, side: int) -> Dictionary:
	var out: Dictionary = {}
	var g: Dictionary = border_groups(w, side)
	for c in g.keys():
		for p in g[c]["provs"]:
			var pi: int = int(p)
			if not out.has(pi):
				out[pi] = []
			out[pi].append(String(c))
	return out

static func _cmp_cnt(a: String, b: String, cnt: Dictionary, host: Dictionary) -> bool:
	var ha: bool = host.has(a)
	var hb: bool = host.has(b)
	if ha != hb:
		return ha
	if int(cnt[a]) != int(cnt[b]):
		return int(cnt[a]) > int(cnt[b])
	return a < b

# p ilinin yuzlestigi ulkeler (once dusman, sonra komsu sayisi cok olan)
static func countries_at(w, p: int, side: int) -> Array:
	var cnt: Dictionary = {}
	var host: Dictionary = {}
	var has_hostile: bool = false
	for f in facing(w, p, side):
		if bool(f["hostile"]):
			has_hostile = true
		else:
			var c: String = String(f["country"])
			cnt[c] = int(cnt.get(c, 0)) + 1
	var tags: Array = cnt.keys()
	tags.sort_custom(_cmp_cnt.bind(cnt, host))
	if has_hostile:
		tags.push_front(HOSTILE_TAG)
	return tags

# Oto hattin kapsadigi dusman ulkeler (bilgi satiri icin)
static func hostile_names(w, side: int) -> String:
	var g: Dictionary = border_groups(w, side)
	var out: Array = []
	for c in g.keys():
		if bool(g[c]["hostile"]):
			out.append(country_name(w, String(c)))
	return ", ".join(out)

static func auto_provs(w, side: int, country: String) -> Array:
	var g: Dictionary = border_groups(w, side)
	if country == HOSTILE_TAG:
		var merged: Dictionary = {}
		for c in g.keys():
			if bool(g[c]["hostile"]):
				for pi in g[c]["provs"]:
					merged[int(pi)] = true
		return chain_of(w, merged.keys())
	if g.has(country):
		return g[country]["provs"].duplicate()
	return []

# Hattin hangi ulkeye baktigi: bolgelerinin en cok yuzlestigi ulke
static func main_country(w, plist: Array, side: int) -> String:
	var cnt: Dictionary = {}
	for p in plist:
		for f in facing(w, int(p), side):
			var c: String = String(f["country"])
			cnt[c] = int(cnt.get(c, 0)) + 1
	var best: String = ""
	var bn: int = 0
	for c2 in cnt.keys():
		if int(cnt[c2]) > bn or (int(cnt[c2]) == bn and String(c2) < best):
			bn = int(cnt[c2])
			best = String(c2)
	return best

static func valid_line_prov(w, p: int, side: int) -> bool:
	if p <= 0 or p >= w.provs.size():
		return false
	if int(w.ctrl[p]) != side or w.provs[p]["blocked"]:
		return false
	return not facing(w, p, side).is_empty()

# ------------------------------------------------------------------ dagitim
static func _cmp_pr(a: int, b: int, prs: Array) -> bool:
	if float(prs[a]) != float(prs[b]):
		return float(prs[a]) > float(prs[b])
	return a < b

# n birligin zincir (m bolge) uzerindeki yeri: n>=m ise esit pay (fazlalik baskisi yuksek bolgelere),
# n<m ise zincir boyunca esit aralikli n bolge.  Doner: il listesi (bir il birden cok kez olabilir)
static func plan_slots(w, chain: Array, n: int, side: int) -> Array:
	var m: int = chain.size()
	var out: Array = []
	if m == 0 or n <= 0:
		return out
	if side != w.player_side:
		n = mini(n, m * AI_STACK_CAP)   # v0.44: fazla birlik kisa hatta yigilmaz, geride kalir
	if side != w.player_side and side != w.aggressor_side() and w.ai_hold_fire():
		var gar: int = 0   # v0.45: savas oncesi sinirda yalniz bunker garnizonu, gerisi yerinde
		for c0 in chain:
			gar += maxi(2, int(w.provs[int(c0)]["bunk"]))
		n = mini(n, gar)
	if n >= m:
		var counts: Array = []
		var prs: Array = []
		var order: Array = []
		var left_u: int = n
		for i in range(m):
			counts.append(1)
			left_u -= 1
			var bunk: int = int(w.provs[int(chain[i])].get("bunk", 0))
			prs.append(pressure(w, int(chain[i]), side) + float(bunk) * 0.6)
			order.append(i)
		# v0.37: Maginot (bunk>=4) sehirleri mumkunse en az 3, diger tahkimatli (bunk==3) iller en az 2 birlik tutsun
		for i_f in range(m):
			if left_u <= 0:
				break
			var bk_f: int = int(w.provs[int(chain[i_f])].get("bunk", 0))
			var min_f: int = maxi(1, bk_f) if side != w.aggressor_side() else (2 if bk_f >= 3 else 1)
			while counts[i_f] < min_f and left_u > 0:
				counts[i_f] += 1
				left_u -= 1
		var base_add: int = int(floor(float(left_u) / float(m)))
		var extra: int = left_u - base_add * m
		order.sort_custom(_cmp_pr.bind(prs))
		for i_a in range(m):
			counts[i_a] = int(counts[i_a]) + base_add
		# v0.39: fazlaligi AI_STACK_CAP altindaki en baskili illere yay (Maastricht 30 yigini onlenir)
		var rem_ex: int = extra
		while rem_ex > 0:
			var placed_any: bool = false
			for k in range(m):
				if rem_ex <= 0:
					break
				var idx_k: int = int(order[k])
				if int(counts[idx_k]) < AI_STACK_CAP:
					counts[idx_k] = int(counts[idx_k]) + 1
					rem_ex -= 1
					placed_any = true
			if not placed_any:
				for k2 in range(m):
					if rem_ex <= 0:
						break
					var idx_k2: int = int(order[k2])
					counts[idx_k2] = int(counts[idx_k2]) + 1
					rem_ex -= 1
		for i2 in range(m):
			for j in range(int(counts[i2])):
				out.append(int(chain[i2]))
		return out
	for k2 in range(n):
		var idx: int = int(floor((float(k2) + 0.5) * float(m) / float(n)))
		out.append(int(chain[clampi(idx, 0, m - 1)]))
	return out

# Birimleri slotlara atar: zaten slot ilinde duran yerinde kalir; kalan slotlar (zincir sirasinda) en yakin bosta birimle dolar.
# pos: birlik -> mevcut il.  Doner: birlik -> hedef il
static func assign_units(w, pos: Dictionary, slots: Array, side: int = -1) -> Dictionary:
	var left: Dictionary = {}
	for p in slots:
		left[int(p)] = int(left.get(int(p), 0)) + 1
	var res: Dictionary = {}
	var uids: Array = pos.keys()
	uids.sort()
	for uid in uids:
		var p0: int = int(pos[uid])
		if int(left.get(p0, 0)) > 0:
			res[int(uid)] = p0
			left[p0] = int(left[p0]) - 1
	var free: Array = []
	for uid2 in uids:
		if not res.has(int(uid2)):
			free.append(int(uid2))
	# Zayif/bos ve baski altindaki illeri ONCE doldur; takviyeyi uzak ya da tek birlikli cepheden degil
	# en yakin ve en rahat (cok birlikli / dusuk baskili) ilden cek (koridor ortasi bos kalmasin).
	var placed: Dictionary = {}
	for ru in res.values():
		placed[int(ru)] = int(placed.get(int(ru), 0)) + 1
	var need_list: Array = []
	for p2 in slots:
		need_list.append(int(p2))
	var pr_cache: Dictionary = {}
	if side >= 0:
		for p_pr in need_list:
			if not pr_cache.has(p_pr):
				pr_cache[p_pr] = pressure(w, p_pr, side)
		for uid_pr in free:
			var op: int = int(pos[uid_pr])
			if not pr_cache.has(op):
				pr_cache[op] = pressure(w, op, side)
	var orig_free_cnt: Dictionary = {}
	for uid_c in free:
		var op2: int = int(pos[uid_c])
		orig_free_cnt[op2] = int(orig_free_cnt.get(op2, 0)) + 1
	while not free.is_empty():
		# Once bos slot, sonra en az birlikli, sonra en yuksek baskili il
		var target_p: int = -1
		var best_cnt: int = 999999
		var best_pr: float = -1.0
		for pi_c in left.keys():
			var rem_l: int = int(left[pi_c])
			if rem_l <= 0:
				continue
			var cur_c: int = int(placed.get(pi_c, 0))
			var cur_pr: float = float(pr_cache.get(pi_c, 0.0))
			if cur_c < best_cnt or (cur_c == best_cnt and cur_pr > best_pr):
				best_cnt = cur_c
				best_pr = cur_pr
				target_p = int(pi_c)
		if target_p == -1:
			break
		var best: int = -1
		var bd: float = 1.0e18
		for uid3 in free:
			var from_p: int = int(pos[uid3])
			var dist: float = (w.provs[from_p]["label"] - w.provs[target_p]["label"]).length()
			var from_pr: float = float(pr_cache.get(from_p, 0.0))
			var left_here: int = int(placed.get(from_p, 0)) + int(orig_free_cnt.get(from_p, 0))
			# Dusmanla temasli bir ildeki SON birlik baska yere cekilmesin
			var empty_pen: float = 400.0 if (from_pr > 0.0 and left_here <= 1) else 0.0
			var score: float = dist + from_pr * 80.0 + empty_pen
			if score < bd:
				bd = score
				best = int(uid3)
		if best == -1:
			break
		var best_from: int = int(pos[best])
		orig_free_cnt[best_from] = maxi(0, int(orig_free_cnt.get(best_from, 0)) - 1)
		res[best] = target_p
		left[target_p] = int(left[target_p]) - 1
		placed[target_p] = int(placed.get(target_p, 0)) + 1
		free.erase(best)
	# Zincirleme kaydirma (relay): cok uzaktan gelen bir birlik yerine en yakin komsu
	# slottaki birlik yeni bosluga kaysin, uzaktaki birlik eski slotu devralsin.
	var rkeys: Array = res.keys()
	for pass_i in range(2):
		var swapped: bool = false
		for i1 in range(rkeys.size()):
			var u1: int = int(rkeys[i1])
			var p1_to: int = int(res[u1])
			var p1_from: int = int(pos[u1])
			var cur_d: float = (w.provs[p1_from]["label"] - w.provs[p1_to]["label"]).length()
			if cur_d < 1.0:
				continue
			for i2 in range(i1 + 1, rkeys.size()):
				var u2: int = int(rkeys[i2])
				var p2_to: int = int(res[u2])
				var p2_from: int = int(pos[u2])
				var k1: float = cur_d * cur_d + (w.provs[p2_from]["label"] - w.provs[p2_to]["label"]).length_squared()
				var k2: float = (w.provs[p1_from]["label"] - w.provs[p2_to]["label"]).length_squared() + (w.provs[p2_from]["label"] - w.provs[p1_to]["label"]).length_squared()
				if k2 < 0.75 * k1:
					res[u1] = p2_to
					res[u2] = p1_to
					p1_to = p2_to
					cur_d = (w.provs[p1_from]["label"] - w.provs[p1_to]["label"]).length()
					swapped = true
		if not swapped:
			break
	return res

# Birligi hedef ile gonderir (yalniz kendi topraklarindan). Doner: ulasilabilir mi
static func send_unit(w, uid: int, target: int) -> bool:
	if not w.divisions.has(uid):
		return false
	var u = w.divisions[uid]
	if u.embarked or not u.alive:
		return false
	if u.support_target != -1:
		return true
	if u.prov != target and w.garrison_hold(u):
		return true
	if u.prov == target:
		u.path = []
		u.attack_target = -1
		u.progress = 0.0
		return true
	if not u.path.is_empty() and int(u.path[u.path.size() - 1]) == target:
		return true
	var path: Array = w.find_path(u.prov, target, u.side, true)
	if path.is_empty():
		return false
	u.path = path
	u.attack_target = -1
	u.progress = 0.0
	return true

# Hattin birliklerini slot illerine gonderir. Doner: ulasamayan birlik sayisi
static func send_all(w, L: Dictionary) -> int:
	var stuck: int = 0
	for uid in L["units"]:
		var ui: int = int(uid)
		if not L["slot"].has(ui):
			continue
		if w.line_manual.has(ui):
			continue   # v0.22: elle emirli birlik emri bitmeden slotuna geri cagrilmaz
		if not send_unit(w, ui, int(L["slot"][ui])):
			stuck += 1
	L["sent"] = w.hour
	return stuck

# Hattin slotlarini yeniden hesaplar (send: birlikleri yola da cikar). Doner: ulasamayan birlik sayisi
static func redistribute(w, L: Dictionary, send: bool) -> int:
	var pos: Dictionary = {}
	var held: Dictionary = {}
	for uid in L["units"]:
		var ui: int = int(uid)
		if w.divisions.has(ui) and not w.line_manual.has(ui):   # v0.22: manuel birlik emriyle yerinde
			if w.garrison_hold(w.divisions[ui]) or w.divisions[ui].hold:   # v0.50: "yerinde kal" emri
				held[ui] = int(w.divisions[ui].prov)
			else:
				pos[ui] = int(w.divisions[ui].prov)
	var slots: Array = plan_slots(w, L["provs"], pos.size() + held.size(), int(L["side"]))
	for h in held.keys():
		var at: int = slots.find(held[h])
		if at != -1:
			slots.remove_at(at)
		elif not slots.is_empty():
			slots.pop_back()
	L["slot"] = assign_units(w, pos, slots, int(L["side"]))
	for h2 in held.keys():
		L["slot"][h2] = held[h2]
	L["anchor"] = anchor_of(w, L["provs"])
	if send:
		return send_all(w, L)
	return 0

# Etiketin duracagi il: en buyuk bilesenin ortasi (provs zaten buyuk bilesen once siralidir)
static func anchor_of(w, plist: Array) -> int:
	if plist.is_empty():
		return 0
	var fr: Dictionary = {}
	for p in plist:
		fr[int(p)] = 1.0
	var comps: Array = w._components(fr)
	comps.sort_custom(_cmp_comp)
	var chain: Array = w._front_chain(comps[0])
	return int(chain[int(floor(float(chain.size()) / 2.0))])

# Secim bir ordunun TAMAMIysa o ordunun kimligi, degilse -1
static func army_of_units(w, ids: Array) -> int:
	var aid: int = -2
	for id in ids:
		var a: int = int(w.divisions[int(id)].army)
		if aid == -2:
			aid = a
		elif aid != a:
			return -1
	if aid < 0 or not w.armies.has(aid):
		return -1
	var set_: Dictionary = {}
	for id2 in ids:
		set_[int(id2)] = true
	for u in w.army_units(aid):
		if not set_.has(int(u.id)):
			return -1
	return aid

# ------------------------------------------------------------------ kurma / birakma
# Birlik -> hat kimligi
static func unit_lines(w) -> Dictionary:
	var m: Dictionary = {}
	for lid in w.def_lines.keys():
		for u in w.def_lines[lid]["units"]:
			m[int(u)] = int(lid)
	return m

# Birlikleri hatlarindan ayirir; bos kalan hatlar silinir, digerleri yeniden yayilir. Doner: ayrilan birlik sayisi
# manual=true: oyuncu elle cikardi (elle emir / "Hattan cikar") -> ordu esitlemesi bu birlikleri geri almaz (line_free)
static func release_units(w, ids: Array, manual: bool = false) -> int:
	var set_: Dictionary = {}
	for id in ids:
		set_[int(id)] = true
		if manual:
			w.line_free[int(id)] = true
	var removed: int = 0
	for lid in w.def_lines.keys():
		var L: Dictionary = w.def_lines[lid]
		var keep: Array = []
		var hit: bool = false
		for u in L["units"]:
			if set_.has(int(u)):
				hit = true
				removed += 1
				L["slot"].erase(int(u))
			else:
				keep.append(int(u))
		if not hit:
			continue
		L["units"] = keep
		if keep.is_empty():
			w.def_lines.erase(lid)
		else:
			redistribute(w, L, true)
	return removed

# Yeni hat kurar. kind: "single" | "auto" | "manual".  Doner: {"ok","msg","id","n","m","stuck"}
static func create(w, side: int, unit_ids: Array, plist: Array, kind: String, country: String) -> Dictionary:
	var provs: Array = []
	for p in plist:
		var pi: int = int(p)
		if not provs.has(pi) and valid_line_prov(w, pi, side):
			provs.append(pi)
	if provs.is_empty():
		return {"ok": false, "msg": "Hat için geçerli sınır bölgesi yok."}
	var units: Array = []
	for id in unit_ids:
		var ui: int = int(id)
		if not w.divisions.has(ui) or units.has(ui):
			continue
		var u = w.divisions[ui]
		if u.side == side and u.alive and not u.embarked:
			units.append(ui)
	if units.is_empty():
		return {"ok": false, "msg": "Hatta atanacak birlik yok."}
	var army: int = army_of_units(w, units)
	release_units(w, units)
	for fu in units:
		w.line_free.erase(int(fu))
	var chain: Array = chain_of(w, provs)
	var lid: int = int(w.next_line_id)
	w.next_line_id = lid + 1
	var cname: String = country if country != "" else main_country(w, chain, side)
	var L: Dictionary = {"id": lid, "side": side, "nation": String(w.divisions[units[0]].nation), "kind": kind, "country": cname, "provs": chain, "units": units,
		"slot": {}, "army": army, "anchor": 0, "sent": w.hour, "created": w.hour}
	w.def_lines[lid] = L
	var stuck: int = redistribute(w, L, true)
	return {"ok": true, "id": lid, "n": units.size(), "m": chain.size(), "stuck": stuck, "country": cname,
		"msg": "Savunma hattı kuruldu: %s · %d bölge · %d birlik." % [country_name(w, cname) if cname != "" else "sınır", chain.size(), units.size()]}

# Hatta birlik ekler (YZ ve ordu esitleme icin)
static func add_units(w, L: Dictionary, ids: Array) -> void:
	var cur: Dictionary = unit_lines(w)
	var moved: Array = []
	for id in ids:
		var ui: int = int(id)
		if w.divisions.has(ui) and not L["units"].has(ui) and not cur.has(ui) and w.divisions[ui].nation == String(L.get("nation", "")):
			L["units"].append(ui)
			w.line_free.erase(ui)
			moved.append(ui)
	if not moved.is_empty():
		redistribute(w, L, true)

# ------------------------------------------------------------------ bakim (6 saatte bir)
static func _cmp_density(a: Dictionary, b: Dictionary) -> bool:
	var da: float = float(a["units"].size()) / float(maxi(a["provs"].size(), 1))
	var db: float = float(b["units"].size()) / float(maxi(b["provs"].size(), 1))
	if da != db:
		return da < db
	return int(a["id"]) < int(b["id"])

# Ordu-bagli hatlar: orduya sonradan katilan, hicbir hatta bagli olmayan birlikleri en seyrek hatta alir
static func _sync_armies(w) -> void:
	var assigned: Dictionary = unit_lines(w)
	var by_army: Dictionary = {}
	for lid in w.def_lines.keys():
		var L: Dictionary = w.def_lines[lid]
		var a: int = int(L["army"])
		if a == -1:
			continue
		if not w.armies.has(a):
			L["army"] = -1
			continue
		if not by_army.has(a):
			by_army[a] = []
		by_army[a].append(L)
	for a2 in by_army.keys():
		var lst: Array = by_army[a2]
		var fresh: Array = []
		for u in w.army_units(int(a2)):
			# v0.46.14: aktif taarruzdaki birlikler (off_units) hatlara yutulmasin;
			# onceki hali suren savaslari 6 saatte bir kendiliginden bozuyordu.
			if not assigned.has(int(u.id)) and not w.line_free.has(int(u.id)) and not u.embarked \
					and not w.off_units.has(int(u.id)):
				fresh.append(int(u.id))
		if fresh.is_empty():
			continue
		for uid in fresh:
			lst.sort_custom(_cmp_density)
			var tgt: Dictionary = lst[0]
			tgt["units"].append(int(uid))
			assigned[int(uid)] = int(tgt["id"])
		for L2 in lst:
			redistribute(w, L2, true)

static func tick(w) -> void:
	_sync_armies(w)
	var back: Array = _prune_manual(w)   # v0.22: emri biten manuel birlikler hattina döner
	for lid in w.def_lines.keys():
		var L: Dictionary = w.def_lines[lid]
		var side: int = int(L["side"])
		var dirty: bool = false
		var np: Array = []
		for p in L["provs"]:
			var pi: int = int(p)
			# v0.22: cephe olmayan (dusmana/tarafsiza yuzu kalmayan) bolge hattan duser -- hat cepheyle kayar
			if int(w.ctrl[pi]) == side and not w.provs[pi]["blocked"] and not facing(w, pi, side).is_empty():
				np.append(pi)
			else:
				dirty = true
		L["provs"] = np
		var nu: Array = []
		for uid in L["units"]:
			var ui: int = int(uid)
			if w.divisions.has(ui) and w.divisions[ui].alive and int(w.divisions[ui].side) == side and not w.divisions[ui].embarked:
				nu.append(ui)
			else:
				dirty = true
				L["slot"].erase(ui)
		L["units"] = nu
		if not back.is_empty():
			for ui2 in back:
				if nu.has(ui2):
					dirty = true   # v0.22: emri biten birlik hatta geri kazandiriliyor
					break
		if np.is_empty() or nu.is_empty():
			w.def_lines.erase(lid)
			continue
		if dirty:
			redistribute(w, L, true)
		elif w.hour - int(L["sent"]) >= RESEND_HOURS:
			_resend_idle(w, L)

# Yerinde olmayan, yolda ya da savasta olmayan birlikleri yeniden slotuna gonderir
static func _resend_idle(w, L: Dictionary) -> void:
	for uid in L["units"]:
		var ui: int = int(uid)
		if not L["slot"].has(ui) or w.line_manual.has(ui):
			continue
		var u = w.divisions[ui]
		if not u.path.is_empty() or u.attack_target != -1 or u.support_target != -1:
			continue
		if u.prov != int(L["slot"][ui]):
			send_unit(w, ui, int(L["slot"][ui]))
	L["sent"] = w.hour

# ------------------------------------------------------------------ yapay zeka
static func _ai_weight(w, side: int, tag: String, hostile: bool) -> float:
	if hostile:
		return 1.0
	if w.neutrals.has(tag):
		if side == w.aggressor_side():
			return 0.6          # istila hazirligi: hedef ulkeye hat
		if int(w.neutrals[tag]["ally"]) == w.other(side):
			return 0.3          # tarafsiz ama dusman safina katilabilir: temkin
	return 0.0

static func _centroid(w, plist: Array) -> Vector2:
	var s := Vector2.ZERO
	for p in plist:
		s += w.provs[int(p)]["label"]
	return s / float(maxi(plist.size(), 1))

static func _cmp_dist(a: Array, b: Array) -> bool:
	if float(a[0]) != float(b[0]):
		return float(a[0]) < float(b[0])
	return int(a[1]) < int(b[1])

# near'e en yakin k birlik kimligi (adaylar: Division listesi)
static func _nearest(w, cands: Array, near: Vector2, k: int) -> Array:
	var scored: Array = []
	for u in cands:
		scored.append([(w.provs[int(u.prov)]["label"] - near).length(), int(u.id)])
	scored.sort_custom(_cmp_dist)
	var out: Array = []
	for i in range(mini(k, scored.size())):
		out.append(int(scored[i][1]))
	return out

static func _cmp_prio(a: Array, b: Array) -> bool:
	if float(a[0]) != float(b[0]):
		return float(a[0]) > float(b[0])
	return String(a[1]) < String(b[1])

# Bir tarafin hatlarini kurar/tamamlar: her sinir grubu icin (agirligina gore) hat; hatsiz bolgeler yeni hat alir,
# eksik kalan hatlar bostaki birliklerle takviye edilir. Mevcut hatlar KENDILIGINDEN UZAMAZ. Doner: kurulan hat sayisi
static func ai_plan(w, side: int, nation: String = "") -> int:
	var groups: Dictionary = border_groups(w, side, nation)
	if groups.is_empty():
		return 0
	# v0.50 (fork): yarma kolundaki ordular (faz <= 1) savunma havuzuna hic girmez; var olan
	# hatlardan da cekilir — butun tumenleri taarruza kalsin
	var spear: Dictionary = _spear_armies(w, side, nation)
	if not spear.is_empty():
		var back: Array = []
		for Ls in w.def_lines.values():
			if spear.has(int(Ls["army"])):
				Ls["army"] = -1
			for us in Ls["units"]:
				if w.divisions.has(int(us)) and spear.has(w.divisions[int(us)].army):
					back.append(int(us))
		if not back.is_empty():
			release_units(w, back)
	var pool: Array = []
	for u in w.divisions.values():
		if u.side == side and u.nation == nation and not spear.has(u.army) and u.alive and not u.embarked and u.support_target == -1 and not u.hold and not w.off_units.has(u.id) and not w.garrison_hold(u):
			pool.append(u)
	if pool.is_empty():
		return 0
	var prio: Array = []
	var need: Dictionary = {}
	var total: float = 0.0
	for c in groups.keys():
		var wt: float = _ai_weight(w, side, String(c), bool(groups[c]["hostile"]))
		if wt <= 0.0:
			continue
		prio.append([wt, String(c)])
		need[String(c)] = _group_need(w, side, groups[c]["provs"], wt)
		total += float(need[String(c)])
	if prio.is_empty() or total <= 0.0:
		return 0
	prio.sort_custom(_cmp_prio)
	var scale: float = minf(1.0, float(pool.size()) / total)
	var target: Dictionary = {}
	for tag in need.keys():
		target[tag] = maxi(1, int(round(float(need[tag]) * scale)))
	var cover: Dictionary = {}
	var cur: Dictionary = {}
	for lid in w.def_lines.keys():
		var L: Dictionary = w.def_lines[lid]
		if int(L["side"]) != side or String(L.get("nation", "")) != nation:
			continue
		for p in L["provs"]:
			cover[int(p)] = true
		var ct: String = String(L["country"])
		cur[ct] = int(cur.get(ct, 0)) + L["units"].size()
	var assigned: Dictionary = unit_lines(w)
	var made: int = 0
	for pr in prio:
		var c2: String = String(pr[1])
		var gp: Array = groups[c2]["provs"]
		var near: Vector2 = _centroid(w, gp)
		var want: int = int(target[c2]) - int(cur.get(c2, 0))
		var unc: Array = []
		for p2 in gp:
			if not cover.has(int(p2)):
				unc.append(int(p2))
		var free: Array = []
		for u2 in pool:
			if not assigned.has(int(u2.id)):
				free.append(u2)
		if not unc.is_empty():
			var per: float = float(target[c2]) / float(maxi(gp.size(), 1))
			var k: int = maxi(1, int(round(per * float(unc.size()))))
			var picked: Array = _nearest(w, free, near, k)
			if picked.size() < k:
				picked.append_array(_take_surplus(w, side, cur, target, k - picked.size(), near, c2, nation))
			if picked.is_empty():
				continue
			var res: Dictionary = create(w, side, picked, unc, "auto", c2)
			if bool(res["ok"]):
				made += 1
				cur[c2] = int(cur.get(c2, 0)) + picked.size()
				for p3 in unc:
					cover[int(p3)] = true
				assigned = unit_lines(w)
		elif want > 0 and not free.is_empty():
			var best: Dictionary = {}
			for lid2 in w.def_lines.keys():
				var L2: Dictionary = w.def_lines[lid2]
				if int(L2["side"]) == side and String(L2["country"]) == c2 and String(L2.get("nation", "")) == nation:
					if best.is_empty() or L2["provs"].size() > best["provs"].size():
						best = L2
			if not best.is_empty():
				var add: Array = _nearest(w, free, near, want)
				add_units(w, best, add)
				cur[c2] = int(cur.get(c2, 0)) + add.size()
				assigned = unit_lines(w)
	# v0.43: hedef sayisi dolsa bile baskentte/geride bos bekleyen birlikleri dusman cephesine gonder
	var leftover: Array = []
	for u3 in pool:
		if not assigned.has(int(u3.id)):
			leftover.append(u3)
	if not leftover.is_empty():
		var hlines: Array = []
		for pr2 in prio:
			var ct2: String = String(pr2[1])
			if not bool(groups[ct2]["hostile"]):
				continue
			for lid3 in w.def_lines.keys():
				var L3: Dictionary = w.def_lines[lid3]
				if int(L3["side"]) == side and String(L3["country"]) == ct2 and String(L3.get("nation", "")) == nation:
					hlines.append(L3)
		if not hlines.is_empty():
			hlines.sort_custom(_cmp_density)
			var dst: Dictionary = hlines[0]
			var dst_near: Vector2 = _centroid(w, dst["provs"])
			var extra_ids: Array = _nearest(w, leftover, dst_near, leftover.size())
			if not extra_ids.is_empty():
				add_units(w, dst, extra_ids)
	# v0.50 (fork): hatlar arasi gunluk dengeleme — fazlasi olan hat birlik birakir,
	# bosta kalanlar doluluk orani en dusuk hatta katilir
	if nation == "":
		_rebalance(w, side, pool, groups)
	return made

# v0.50 (fork): yarma kolu (asama 1 ve oncesi) savunmaya ayrilmaz, butun tumenleri taarruza girer
static func _spear_armies(w, side: int, nation: String) -> Dictionary:
	var out: Dictionary = {}
	if nation != "" or side != w.aggressor_side() or side == w.player_side or int(w.ai_strat.get("phase", 0)) > 1:
		return out
	var keys: Array = w.meta.get("ai_strategy", {}).get("spear", [])
	for aid in w.armies.keys():
		if int(w.armies[aid]["side"]) == side and keys.has(String(w.armies[aid].get("key", ""))):
			out[int(aid)] = true
	return out

# v0.50 (fork): dusmana bakan tahkimatli il (bunk >= 2) — bunlar yogunluk degil garnizonla tutulur
static func _is_wall(w, side: int, p: int) -> bool:
	if int(w.provs[p].get("bunk", 0)) < 2:
		return false
	for nb in w.provs[p]["neighbors"]:
		if int(w.ctrl[int(nb)]) == w.other(side):
			return true
	return false

# v0.50 (fork): il ihtiyaci — tahkimat garnizonla tutulur; acik sinirda yogunluk; karsi
# yigilma varsa ihtiyac ona gore artar (eskiden her il icin duz AI_DENSITY vardi)
static func _group_need(w, side: int, plist: Array, wt: float) -> float:
	var total: float = 0.0
	for p0 in plist:
		var p: int = int(p0)
		var foe: int = 0
		for nb in w.provs[p]["neighbors"]:
			if int(w.ctrl[int(nb)]) == w.other(side):
				for id in w.prov_units[int(nb)]:
					if w.divisions.has(id) and int(w.divisions[id].side) != side:
						foe += 1
		var base: float = AI_DENSITY * wt
		if _is_wall(w, side, p):
			base = float(maxi(w.fort_min(p, side), 2))
		total += maxf(base, 0.4 * float(foe))
	return total

# v0.50 (fork): hatlar arasi dagilim — fazlasi olan hat birlik birakir (1.2x + 1 histerezis),
# bosta kalanlar doluluk orani en dusuk hatta katilir; tahkimat agirlikli hatlar asla ihtiyacini asmaz
static func _rebalance(w, side: int, pool: Array, groups: Dictionary) -> void:
	var lines: Array = []
	var need: Dictionary = {}
	var fort: Dictionary = {}
	var have: Dictionary = {}
	var total_need: float = 0.0
	var total: int = 0
	for L in w.def_lines.values():
		var c: String = String(L["country"])
		if int(L["side"]) != side or String(L.get("nation", "")) != "" or bool(L.get("strat", false)) or not groups.has(c):
			continue
		var n: float = _group_need(w, side, L["provs"], _ai_weight(w, side, c, bool(groups[c]["hostile"])))
		if n <= 0.0:
			continue
		var walls: int = 0
		for p in L["provs"]:
			if _is_wall(w, side, int(p)):
				walls += 1
		var lid: int = int(L["id"])
		lines.append(lid)
		need[lid] = n
		fort[lid] = walls * 2 > L["provs"].size()
		have[lid] = L["units"].size()
		total_need += n
		total += L["units"].size()
	if lines.is_empty():
		return
	var assigned: Dictionary = unit_lines(w)
	var idle: Array = []
	for u in pool:
		var ui: int = int(u.id)
		if w.divisions.has(ui) and not assigned.has(ui) and not w.off_units.has(ui) and u.attack_target == -1:
			idle.append(ui)
	var ratio: float = float(total + idle.size()) / total_need
	var leaving: Array = []
	for lid2 in lines:
		var share: float = float(need[lid2]) * (minf(ratio, 1.0) if bool(fort[lid2]) else ratio)
		var extra: int = int(have[lid2]) - int(ceil(share * 1.2)) - 1
		if extra <= 0:
			continue
		var cnt: int = 0
		for uid in w.def_lines[lid2]["units"]:
			if cnt >= extra:
				break
			var i: int = int(uid)
			if not w.divisions.has(i):
				continue
			var d = w.divisions[i]
			if d.hold or d.attack_target != -1 or w.off_units.has(i) or w.garrison_hold(d):
				continue
			leaving.append(i)
			cnt += 1
		if cnt > 0:
			have[lid2] = int(have[lid2]) - cnt
			w.def_lines[lid2]["army"] = -1   # ordu eslemesi birakilanlari geri cekmesin
	if not leaving.is_empty():
		release_units(w, leaving)
		idle.append_array(leaving)
	var add: Dictionary = {}
	for ui2 in idle:
		var best: int = -1
		var low: float = 1.0e9
		for lid3 in lines:
			if not w.def_lines.has(lid3) or (bool(fort[lid3]) and float(have[lid3]) >= float(need[lid3])):
				continue
			var r: float = float(have[lid3]) / float(need[lid3])
			if r < low:
				low = r
				best = int(lid3)
		if best == -1:
			break
		if not add.has(best):
			add[best] = []
		add[best].append(ui2)
		have[best] = int(have[best]) + 1
	for lid4 in add.keys():
		if w.def_lines.has(lid4):
			add_units(w, w.def_lines[lid4], add[lid4])

# Hedefinin ustundeki hatlardan k birlik al (hedefe en yakin olanlar)
static func _take_surplus(w, side: int, cur: Dictionary, target: Dictionary, k: int, near: Vector2, skip: String, nation: String = "") -> Array:
	var cands: Array = []
	for lid in w.def_lines.keys():
		var L: Dictionary = w.def_lines[lid]
		if int(L["side"]) != side or String(L.get("nation", "")) != nation or bool(L.get("strat", false)):
			continue
		var ct: String = String(L["country"])
		if ct == skip or not target.has(ct):
			continue
		var extra: int = int(cur.get(ct, 0)) - int(target[ct])
		if extra <= 0:
			continue
		var members: Array = []
		for uid in L["units"]:
			# v0.46.14: son 6 saatte olen birlik listede hala duruyor olabilir; null erisim
			# gunun tamaminda YZ hat planlamasini kesebiliyordu.
			if not w.divisions.has(int(uid)):
				continue
			if not w.off_units.has(int(uid)) and not w.garrison_hold(w.divisions[int(uid)]):
				members.append(w.divisions[int(uid)])
		for id in _nearest(w, members, near, mini(extra, k)):
			cands.append(int(id))
	var out: Array = []
	for id2 in cands:
		if out.size() >= k:
			break
		out.append(int(id2))
	return out

# v0.22: elle emri biten birlikleri 'manuel' durumdan cikarir. Döner: emri biten birlikler (bulunduklari
# hat yeniden yayilirken hesaba katilmak icin). Olu/silinen birliklerin isareti sessizce temizlenir.
static func _prune_manual(w) -> Array:
	var back: Array = []
	for uid in w.line_manual.keys():
		var ui: int = int(uid)
		if not w.divisions.has(ui) or not w.divisions[ui].alive:
			w.line_manual.erase(ui)
			continue
		var u = w.divisions[ui]
		if w.off_units.has(ui):
			continue   # v0.23: taarruz suresince saldiran birlik hatta geri cagrilmaz
		if u.path.is_empty() and u.attack_target == -1 and not (w.cap_guard.has(ui) and u.prov == int(w.sides[u.side]["capital"])):
			w.line_manual.erase(ui)
			back.append(ui)
	return back

# v0.22: ele gecirilen illeri (caps: [[il, taraf], ...]) ORADA birligi olan hatlara cephe olarak ekler.
# Boylece hat manuel ilerlemeyi izler: yeni cephe hatta girer, iceride kalanlar tick ile hattan duser.
static func on_captures(w, caps: Array) -> void:
	if caps.is_empty() or w.def_lines.is_empty():
		return
	var by_side: Dictionary = {}
	for c in caps:
		var s: int = int(c[1])
		if not by_side.has(s):
			by_side[s] = {}
		by_side[s][int(c[0])] = true
	for s2 in by_side.keys():
		var newp: Dictionary = by_side[s2]
		var hit: Array = []
		for lid in w.def_lines.keys():
			var L: Dictionary = w.def_lines[lid]
			if int(L["side"]) != int(s2):
				continue
			for uid in L["units"]:
				var ui: int = int(uid)
				if w.divisions.has(ui) and newp.has(int(w.divisions[ui].prov)):
					hit.append(int(lid))
					break
		for lid2 in hit:
			var L2: Dictionary = w.def_lines[int(lid2)]
			var kept: Array = []
			for q in L2["provs"]:
				var qi: int = int(q)
				if not kept.has(qi) and valid_line_prov(w, qi, int(s2)):
					kept.append(qi)
			for p2 in newp.keys():
				var pi: int = int(p2)
				if not kept.has(pi) and valid_line_prov(w, pi, int(s2)):
					kept.append(pi)
			L2["provs"] = chain_of(w, kept)
			redistribute(w, L2, true)

# v0.22: elle hareket/saldiri emri alan hat birliklerini 'manuel' isaretler; hatta baglilik SURER.
# Emri biten birlik tick ile hattina döner. Kalici cikis icin cmd_line_release ("Hattan çıkar") kullanilir.
static func mark_manual(w, ids: Array) -> void:
	var um: Dictionary = unit_lines(w)
	for id in ids:
		var ui: int = int(id)
		if um.has(ui) and w.divisions.has(ui) and w.divisions[ui].alive and not w.divisions[ui].embarked:
			w.line_manual[ui] = true

# ------------------------------------------------------------------ kayit
static func serialize(w) -> Array:
	var out: Array = []
	for lid in w.def_lines.keys():
		var L: Dictionary = w.def_lines[lid]
		var pairs: Array = []
		for uid in L["slot"].keys():
			pairs.append([int(uid), int(L["slot"][uid])])
		out.append({"id": int(L["id"]), "side": int(L["side"]), "kind": String(L["kind"]), "nation": String(L.get("nation", "")), "country": String(L["country"]),
			"provs": L["provs"], "units": L["units"], "slot": pairs, "army": int(L["army"]), "anchor": int(L["anchor"]),
			"sent": int(L["sent"]), "created": int(L["created"]), "strat": bool(L.get("strat", false))})
	return out

static func deserialize(w, arr: Array) -> void:
	w.def_lines = {}
	for d in arr:
		var dd: Dictionary = d
		var provs: Array = []
		for p in dd.get("provs", []):
			provs.append(int(p))
		var units: Array = []
		for u in dd.get("units", []):
			units.append(int(u))
		var slot: Dictionary = {}
		for pr in dd.get("slot", []):
			slot[int(pr[0])] = int(pr[1])
		var lid: int = int(dd["id"])
		w.def_lines[lid] = {"id": lid, "side": int(dd["side"]), "kind": String(dd.get("kind", "manual")), "nation": String(dd.get("nation", "")),
			"country": String(dd.get("country", "")), "provs": provs, "units": units, "slot": slot,
			"army": int(dd.get("army", -1)), "anchor": int(dd.get("anchor", 0)), "sent": int(dd.get("sent", 0)),
			"created": int(dd.get("created", 0)), "strat": bool(dd.get("strat", false))}
		w.next_line_id = maxi(int(w.next_line_id), lid + 1)

# Mevcut savunma hattini tamamen siler
static func delete_line(w, lid: int) -> bool:
	if not w.def_lines.has(lid):
		return false
	var L: Dictionary = w.def_lines[lid]
	for uid in L["units"]:
		w.line_manual.erase(int(uid))
		w.line_free[int(uid)] = true
	w.def_lines.erase(lid)
	return true

# Mevcut savunma hattina yeni sinir bolgeleri ekler
static func add_provs(w, lid: int, plist: Array) -> Dictionary:
	if not w.def_lines.has(lid):
		return {"ok": false, "msg": "Savunma hattı bulunamadı."}
	var L: Dictionary = w.def_lines[lid]
	var side: int = int(L["side"])
	var merged: Array = L["provs"].duplicate()
	var added: int = 0
	for p in plist:
		var pi: int = int(p)
		if not merged.has(pi) and valid_line_prov(w, pi, side):
			merged.append(pi)
			added += 1
	if added == 0:
		return {"ok": false, "msg": "Eklenecek yeni geçerli sınır bölgesi yok."}
	L["provs"] = chain_of(w, merged)
	var stuck: int = redistribute(w, L, true)
	return {"ok": true, "id": lid, "added": added, "m": L["provs"].size(), "stuck": stuck,
		"msg": "Plana %d bölge eklendi (toplam %d bölge)." % [added, L["provs"].size()]}

# Mevcut savunma hattinin bolge listesini duzenler (hem ekleme hem cikarma)
static func set_provs(w, lid: int, plist: Array) -> Dictionary:
	if not w.def_lines.has(lid):
		return {"ok": false, "msg": "Savunma hattı bulunamadı."}
	var L: Dictionary = w.def_lines[lid]
	var side: int = int(L["side"])
	var cleaned: Array = []
	for p in plist:
		var pi: int = int(p)
		if not cleaned.has(pi) and valid_line_prov(w, pi, side):
			cleaned.append(pi)
	if cleaned.is_empty():
		return {"ok": false, "msg": "Hatta en az 1 geçerli sınır bölgesi kalmalı."}
	var old_list: Array = L["provs"]
	var added: int = 0
	var removed: int = 0
	for p_new in cleaned:
		if not old_list.has(p_new):
			added += 1
	for p_old in old_list:
		if not cleaned.has(int(p_old)):
			removed += 1
	L["provs"] = chain_of(w, cleaned)
	var stuck: int = redistribute(w, L, true)
	return {"ok": true, "id": lid, "added": added, "removed": removed, "m": L["provs"].size(), "stuck": stuck,
		"msg": "Hat güncellendi: +%d / -%d bölge (toplam %d)." % [added, removed, L["provs"].size()]}

# v0.33: ordu ikiye bolununce hat da bolunur -- her yari kendi bolumunu tutar, cephede gedik acilmaz
static func split_lines(w, old_aid: int, new_aid: int, moved: Array) -> void:
	var set_: Dictionary = {}
	for m in moved:
		set_[int(m)] = true
	for lid in w.def_lines.keys():
		var L: Dictionary = w.def_lines[lid]
		var gone: Array = []
		var kept: Array = []
		for u in L["units"]:
			if set_.has(int(u)):
				gone.append(int(u))
			else:
				kept.append(int(u))
		if gone.is_empty():
			continue
		if kept.is_empty():
			L["army"] = new_aid if int(L["army"]) == old_aid else int(L["army"])
			continue
		var chain: Array = L["provs"]
		if chain.size() < 2:
			L["army"] = -1
			continue
		var cut: int = clampi(int(round(float(chain.size()) * float(kept.size()) / float(kept.size() + gone.size()))), 1, chain.size() - 1)
		var part_a: Array = chain.slice(0, cut)
		var part_b: Array = chain.slice(cut)
		# hareket eden yariya, birliklerine yakin olan parca verilir
		var gc := Vector2.ZERO
		for g in gone:
			gc += w.provs[int(w.divisions[g].prov)]["label"]
		gc /= float(gone.size())
		var first_is_gone: bool = (_centroid(w, part_a) - gc).length() < (_centroid(w, part_b) - gc).length()
		if first_is_gone:   # ayrilan yari hattin basinda: parca boylari birlik sayisina gore kalsin
			var gone_n: int = chain.size() - cut
			part_b = chain.slice(0, gone_n)
			part_a = chain.slice(gone_n)
		for g2 in gone:
			L["slot"].erase(g2)
		L["units"] = kept
		L["provs"] = part_a
		var nl: int = int(w.next_line_id)
		w.next_line_id = nl + 1
		var N: Dictionary = L.duplicate()
		N["id"] = nl
		N["units"] = gone
		N["provs"] = part_b
		N["slot"] = {}
		N["army"] = new_aid if int(L["army"]) == old_aid else -1
		w.def_lines[nl] = N
		redistribute(w, L, true)
		redistribute(w, N, true)
