extends RefCounted
## v0.28 savaş günlüğü: iki tarafın komutları, muharebeleri, il el değiştirmeleri ve günlük durumu.
## Satır başı harfi: M mesaj, K komut, S muharebe, E el değiştirme, G durum, O ordu, Y yığın.
## Küçük harf (g o y s) = yalnız "tam" dökümde; büyük harf özet dökümde de vardır.
## Yalnız okur; oyun durumuna dokunmaz (rastgele sayı da kullanmaz).

const VERSION := "v0.46"
const MAX_LINES := 8000
const SUMMARY_EVERY := 5   # özet dökümde durum satırları kaç günde bir

static func add(w, tag: String, text: String) -> void:
	w.journal.append("%s %s %s" % [tag, w.date_text(), text])
	if w.journal.size() > MAX_LINES:
		w.journal = w.journal.slice(w.journal.size() - MAX_LINES + 500)

static func short_name(w, side: int) -> String:
	if side < 1 or side >= w.sides.size():   # sides bir Array (v0.28 hatasi: her satirda "-")
		return "-"
	var n: String = String(w.sides[side]["name"])
	if n.contains("Fransa"):
		return "FRA"
	if n.begins_with("Alm"):
		return "ALM"
	return n.substr(0, 4)

static func pname(w, p: int) -> String:
	return String(w.provs[p]["name"])

static func names(w, list: Array, most: int = 6) -> String:
	var out: Array = []
	for i in range(mini(most, list.size())):
		out.append(pname(w, int(list[i])))
	var s: String = ", ".join(PackedStringArray(out))
	if list.size() > most:
		s += " +%d" % (list.size() - most)
	return s

# Her 4 saatte bir: süren muharebeleri izle, biteni sonucuyla yaz
static func scan(w) -> void:
	var now: Dictionary = {}
	for u in w.divisions.values():
		if u.alive and u.attack_target != -1:
			var t: int = int(u.attack_target)
			if not now.has(t):
				now[t] = {"side": int(u.side), "att": []}
			now[t]["att"].append(u)
	for t in now.keys():
		var side: int = int(now[t]["side"])
		var att: Array = now[t]["att"]
		var defs: int = 0
		var dorg: float = 0.0
		for id in w.prov_units[t]:
			var d = w.divisions[id]
			if int(d.side) != side:
				defs += 1
				dorg += d.org / maxf(d.org_max, 1.0)
		var aorg: float = 0.0
		var river: bool = false
		for a in att:
			aorg += a.org / maxf(a.org_max, 1.0)
			if w.provs[t].get("rivers", []).has(a.prov) or w.provs[t].get("rivers", []).has(float(a.prov)):
				river = true
		var oa: int = int(100.0 * aorg / float(att.size()))
		var od: int = int(100.0 * dorg / float(maxi(1, defs)))
		if not w.jbat.has(t):
			w.jbat[t] = {"start": w.hour, "side": side, "att_max": att.size(), "def_max": defs, "att": att.size(), "def": defs, "aorg": oa, "dorg": od, "river": river}
		else:
			var B: Dictionary = w.jbat[t]
			B["att_max"] = maxi(int(B["att_max"]), att.size())
			B["def_max"] = maxi(int(B["def_max"]), defs)
			B["att"] = att.size()
			B["def"] = defs
			B["aorg"] = oa
			B["dorg"] = od
			B["river"] = river
	for t2 in w.jbat.keys():
		if not now.has(t2):
			var B2: Dictionary = w.jbat[t2]
			var won: bool = int(w.ctrl[t2]) == int(B2["side"])
			var hours: int = w.hour - int(B2["start"])
			add(w, "S" if (won or hours >= 24) else "s", "Muharebe bitti: %s · %s saldırdı · %d sa · en çok %d→%d birlik · son org %%%d/%%%d · %s%s · %s" % [
				pname(w, t2), short_name(w, int(B2["side"])), hours, int(B2["att_max"]), int(B2["def_max"]), int(B2["aorg"]), int(B2["dorg"]),
				String(w.provs[t2]["terrain"]), " nehir" if bool(B2["river"]) else "", "İL ALINDI" if won else "savunma tuttu / saldırı kesildi"])
			w.jbat.erase(t2)

# Oyun günü sonu: el değiştirmeler + durum
static func daily(w) -> void:
	var day: int = int(w.hour / 24)
	var big: bool = day % SUMMARY_EVERY == 0
	if w.jprev.size() == w.ctrl.size():
		var got: Dictionary = {}
		for p in range(1, w.provs.size()):
			if w.ctrl[p] != w.jprev[p] and (int(w.ctrl[p]) == 1 or int(w.ctrl[p]) == 2) and not w.provs[p]["blocked"]:
				var s: int = int(w.ctrl[p])
				if not got.has(s):
					got[s] = []
				got[s].append(p)
		for s2 in got.keys():
			add(w, "E", "%s aldı (%d): %s" % [short_name(w, int(s2)), got[s2].size(), names(w, got[s2], 12)])
	w.jprev = w.ctrl.duplicate()
	snapshot(w, big)
	for t in w.jbat.keys():
		var B: Dictionary = w.jbat[t]
		add(w, "s", "sürüyor: %s · %s %d (org %%%d) → %d (org %%%d) · %d sa" % [
			pname(w, t), short_name(w, int(B["side"])), int(B["att"]), int(B["aorg"]), int(B["def"]), int(B["dorg"]), w.hour - int(B["start"])])

static func snapshot(w, big: bool) -> void:
	var line_of: Dictionary = {}
	for lid in w.def_lines.keys():
		for uid in w.def_lines[lid]["units"]:
			line_of[int(uid)] = int(lid)
	var pools: Dictionary = w._vp_pools()
	for side in [1, 2]:
		var sn: String = short_name(w, side)
		var n: int = 0
		var org: float = 0.0
		var sup: float = 0.0
		var cut: int = 0
		var stacks: Dictionary = {}
		for u in w.divisions.values():
			if not u.alive or int(u.side) != side:
				continue
			n += 1
			org += u.org / maxf(u.org_max, 1.0)
			sup += u.supply
			if u.pocketed:
				cut += 1
			stacks[int(u.prov)] = int(stacks.get(int(u.prov), 0)) + 1
		var prov_n: int = 0
		var lost_vp: float = 0.0
		for p in range(1, w.provs.size()):
			if int(w.ctrl[p]) == side and not w.provs[p]["blocked"]:
				prov_n += 1
			var c: Variant = w.provs[p]["city"]
			if c != null and int(w.ctrl[p]) == w.other(side) and String(w.start_ctrl[p]) == w.SIDE_KEYS[side]:
				lost_vp += float(c["rank"]) + (8.0 if p == int(w._cap0.get(side, -1)) else 0.0)
		var tot: float = float(pools.get(w.SIDE_KEYS[side], 0.0))
		add(w, "G" if big else "g", "%s: %d il · %d birlik · org %%%d · ikmal %%%d · kuşatılmış %d · insan %dK · teçhizat %d · eğitimde %d · teslimiyet %%%d" % [
			sn, prov_n, n, int(100.0 * org / maxf(1.0, float(n))), int(100.0 * sup / maxf(1.0, float(n))), cut,
			int(w.manpower.get(side, 0.0)), int(w.sides[side]["equipment"]), w.sides[side]["train"].size(),
			int(100.0 * lost_vp / maxf(1.0, tot))])
		for aid in w.armies.keys():
			if int(w.armies[aid]["side"]) != side:
				continue
			var us: Array = w.army_units(aid)
			if us.is_empty():
				continue
			var in_line: int = 0
			var atk: int = 0
			var walk: int = 0
			var aorg: float = 0.0
			for u2 in us:
				if line_of.has(int(u2.id)):
					in_line += 1
				if u2.attack_target != -1:
					atk += 1
				elif not u2.path.is_empty():
					walk += 1
				aorg += u2.org / maxf(u2.org_max, 1.0)
			var plan: String = "plan yok"
			if w.offenses.has(aid):
				var P: Dictionary = w.offenses[aid]
				plan = "plan [%s] %s%s aşama %d+%d · görüş %s · bonus +%d · taarruzda %d" % [
					names(w, P["rem"], 4), "aktif" if bool(P["active"]) else "bekliyor", " (savaş ilanı)" if bool(P.get("waiting", false)) else "",
					int(P.get("stage", 1)), P.get("next", []).size(),
					["?", "uygun", "riskli", "kötü"][clampi(int(w.armies[aid].get("verdict", 0)), 0, 3)],
					int(round(float(P.get("bonus", 0.0)) * 100.0)), P["units"].size()]
			add(w, "O" if big else "o", "%s ordu %d: %d birlik · hatta %d · saldıran %d · yürüyen %d · org %%%d · %s" % [
				sn, int(aid), us.size(), in_line, atk, walk, int(100.0 * aorg / float(us.size())), plan])
		var front: Array = []
		var rear: int = 0
		for p2 in stacks.keys():
			var on_front: bool = false
			for nb in w.provs[p2]["neighbors"]:
				if not w.provs[int(nb)]["blocked"] and int(w.ctrl[int(nb)]) == w.other(side):
					on_front = true
					break
			if on_front:
				front.append([int(stacks[p2]), int(p2)])
			else:
				rear += int(stacks[p2])
		front.sort_custom(func(a, b): return a[0] > b[0] or (a[0] == b[0] and a[1] < b[1]))
		var parts: Array = []
		for i in range(mini(18, front.size())):
			parts.append("%s %d" % [pname(w, int(front[i][1])), int(front[i][0])])
		add(w, "Y" if big else "y", "%s cephe (%d il): %s · cephe gerisi %d" % [sn, front.size(), ", ".join(PackedStringArray(parts)), rear])

# Kopyalanacak metin. full = false: özet (büyük harfli satırlar)
static func export_text(w, full: bool) -> String:
	var capm: Dictionary = w.meta.get("capitulation", {})
	var out: Array = [
		"=== Grand Strateji %s savaş günlüğü (%s) ===" % [VERSION, "tam" if full else "özet"],
		"oyuncu: %s · şimdi: %s · gün %d" % [short_name(w, w.player_side), w.date_text(), int(w.hour / 24)],
		"kurallar: genişlik %d (ek yön +%%50, en çok 3) · savunan genişlik x%.2f · plan bonusu en çok %%%d (+general) · teslimiyet eşiği %s" % [
			int(w.bal["width"]), float(w.bal.get("def_width_mult", 1.0)), int(100.0 * float(w.bal.get("plan_max", 0.3))), str(capm)],
		"harfler: M mesaj, K komut, S muharebe, E el değiştirme, G durum, O ordu, Y cephe yığınları",
	]
	for line in w.journal:
		var s: String = String(line)
		if full or s.substr(0, 1) == s.substr(0, 1).to_upper():
			out.append(s)
	return "\n".join(PackedStringArray(out))
