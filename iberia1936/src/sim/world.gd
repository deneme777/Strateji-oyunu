extends RefCounted
## Saf simulasyon: Node kullanmaz. UI sadece okur ve cmd_* fonksiyonlarini cagirir.

signal log_msg(text: String, side: int)
signal event_fired(ev: Dictionary)
signal colors_changed()
signal alert(kind: String, text: String, prov: int, side: int)
signal autosave()
signal game_ended()
signal neutral_changed()
signal peace_conference_ready(info: Dictionary)
const ARMY_COLORS := ["#ffd400", "#00e5ff", "#ff3df0", "#7cff00", "#ff8c00", "#ffffff", "#b36bff", "#00b894", "#ff9ecf", "#c58a52", "#9be564", "#5ec8ff"]

const REP := 1
const NAC := 2
const POR := 3
const OUT := 4
const SIDE_KEYS := ["", "REP", "NAC", "POR", "OUT"]
const DefenseScript := preload("res://src/sim/defense.gd")
const OffenseScript := preload("res://src/sim/offense.gd")
const JournalScript := preload("res://src/sim/journal.gd")

# v0.20 -- general/ordular paneli (alt panel) icin ordu durumlari. Savas sistemi henuz yok:
# bunlar yalnizca emir/gorus DURUMUDUR; sonraki asamalarda savas mekanigi bunlari okuyacak.
const VERDICT_NONE := 0      # plan yok / degerlendirilemedi
const VERDICT_GOOD := 1      # saldiri uygun (yesil tik)
const VERDICT_RISKY := 2     # riskli / belirsiz (sari unlem)
const VERDICT_BAD := 3       # kayip cok, ilerleme imkani yok (kirmizi carpi)

class Division:
        var id: int = 0
        var name: String = ""
        var side: int = 0
        var tpl: String = ""
        var org: float = 0.0
        var org_max: float = 0.0
        var hp: float = 0.0
        var hp_max: float = 0.0
        var moral: float = 65.0
        var atk: float = 0.0
        var df: float = 0.0
        var speed: float = 1.0
        var sup_use: float = 1.0
        var prov: int = 0
        var path: Array = []
        var progress: float = 0.0
        var attack_target: int = -1
        var support_target: int = -1
        var nation: String = ""   # v0.33: "" = tarafin asil ordusu; BEL/NED/LUX = kendi komutanligi (yapay zeka)
        var army: int = -1
        var tags: Array = []
        var routed: bool = false
        var supply: float = 1.0
        var pocketed: bool = false
        var last_fight: int = -1000
        var alive: bool = true
        var entrench: float = 0.0
        var embarked: bool = false
        var hold: bool = false   # v0.50: "yerinde kal" emri — yeni emre kadar hat/plan oynatmaz (fork)

var bal: Dictionary = {}
var templates: Dictionary = {}
var provs: Array = []
var states: Dictionary = {}
var city_index: Dictionary = {}
var ctrl: PackedInt32Array = PackedInt32Array()
var sup: Array = []                 # [0]=REP, [1]=NAC : PackedFloat32Array
var prov_units: Array = []
var divisions: Dictionary = {}
var next_div_id: int = 1
var armies: Dictionary = {}
var next_army_id: int = 1
var def_lines: Dictionary = {}      # v0.21 savunma hatlari (mantik: defense.gd): id -> hat
var next_line_id: int = 1
var line_free: Dictionary = {}      # elle hattan cikarilan birlikler (ordu esitlemesi geri almaz)
var line_manual: Dictionary = {}    # v0.22: elle emirli hat birlikleri; hatta bagli kalirlar, emri bitince hatta döner
var cap_guard: Dictionary = {}   # v0.44: baskent korumasindaki birlikler
var offenses: Dictionary = {}       # v0.23 ofansif (taarruz) hatlari (mantik: offense.gd): ordu -> plan
var off_units: Dictionary = {}      # saldiran birlikler: birlik -> ordu (taarruz suresince hatta geri cagrilmaz)
var generals: Dictionary = {}
var sides: Array = []
var events: Array = []
var fired: Dictionary = {}
var hour: int = 0
var start_unix: int = 0
var end_unix: int = 0
var player_side: int = REP
var rng := RandomNumberGenerator.new()
var weather: Dictionary = {}
var pending_event: Dictionary = {}
var map_w: int = 0
var map_h: int = 0
var battles_now: Dictionary = {}
var battle_share: Dictionary = {}
var game_over: bool = false
var _unit_count: Dictionary = {}
# --- ulus sistemleri (v0.4): SG, insan gucu, hava, arastirma, milli hedefler
var focus_tree: Dictionary = {}
var tech_defs: Dictionary = {}
var pp: Dictionary = {}
var manpower: Dictionary = {}
var air: Dictionary = {}
var conscription: Dictionary = {}
var techs: Dictionary = {}
var research: Dictionary = {}
var focus_active: Dictionary = {}
var focus_done: Dictionary = {}
var logi_until: Dictionary = {}
var start_ctrl: PackedStringArray = PackedStringArray()
var _cap0: Dictionary = {}
var capt_at: Dictionary = {}
var winner: int = 0
var _ended_emitted: bool = false
# --- v0.5: gercek sinir cizgileri + muharebe detay istatistikleri
var borders: Dictionary = {}
var battle_stats: Dictionary = {}
# --- v0.6: deniz nakliyesi ve deniz kontrolu
var sea_regions: Dictionary = {}
var sea_links: Array = []
var transits: Array = []
var sea_used: Dictionary = {}
# --- v0.13: senaryolar, tarafsiz ulkeler (diplomasi), karar sayaclari
var scn_id: String = "iberia"
var meta: Dictionary = {}
var neutrals: Dictionary = {}       # etiket -> {name, state, provs, units, ally, army_name}
var diplo: Dictionary = {}          # v0.46.4: ulke etiketi -> diplomasi sozlugu
var world_tension: float = 0.0      # v0.46.4: 0..100 dunya gerilimi
var war_started: bool = false       # v0.46.4: gercek savas/catisma basladi mi
var player_country: String = ""     # v0.46.5: secili oyuncu ulkesi (or. "TUR")
var fog_enabled: bool = true        # v0.46.5: savas sisi
var _vis_provs: Dictionary = {}     # v0.46.5: gorunur iller cache
var war_casualties: Dictionary = {1: 0, 2: 0}   # v0.46.8: taraf -> kayip (bin)
var peace_score: int = 0            # v0.46.8: baris konferansi puani
var peace_demands: Array = []       # v0.46.8: [{"type", "sid", "cost"}]
var country_capitals: Dictionary = {}      # v0.46.10: tag -> guncel baskent prov_id
var country_cap_moves: Dictionary = {}     # v0.46.10: tag -> baskent tasima sayisi
var country_vp_totals: Dictionary = {}     # v0.46.10: tag -> toplam sehir VP
var country_capitulated: Dictionary = {}   # v0.46.10: tag -> bool
var country_war_score: Dictionary = {}     # v0.46.10: tag -> int
var peace_context: Dictionary = {}         # v0.46.10: otomatik/aktif baris konferansi baglami
var pending_peace_conf: bool = false       # v0.46.10: otomatik baris konferansi tetiklendi mi
var _dec_used: Dictionary = {}      # karar id -> {n, until}
var _peak: Dictionary = {}          # taraf -> ulasilan en yuksek bolge sayisi (cokus esigi icin)
var ai_strat: Dictionary = {}       # v0.50: stratejik faz sistemi — {phase, since, corridor, cooldown, a<aid>: {gained, t, rest}, guard_line}
var trained_total: Dictionary = {}  # v0.50: taraf -> bu senaryoda egitilen birlik sayisi (YZ ekseninin alt siniri)

# ------------------------------------------------------------------ yukleme
func _read_json(path: String):
        var txt: String = FileAccess.get_file_as_string(path)
        return JSON.parse_string(txt)

func data_path(f: String) -> String:
        return "res://data/%s/%s" % [scn_id, f]

func save_path() -> String:
        if scn_id == "iberia":
                return "user://save.json"
        return "user://save_%s.json" % scn_id

func meta_str(key: String, dflt: String = "") -> String:
        return String(meta.get(key, dflt))

func load_data(scn: String = "iberia") -> void:
        scn_id = scn
        meta = {}
        if FileAccess.file_exists(data_path("meta.json")):
                var mj: Variant = _read_json(data_path("meta.json"))
                if typeof(mj) == TYPE_DICTIONARY:
                        meta = mj
        rng.seed = int(meta.get("seed", 1936))
        CAPITAL_MAX_MOVES = int(meta.get("cap_moves", 2))
        bal = _read_json(data_path("balance.json"))
        var raw_t: Dictionary = _read_json(data_path("templates.json"))
        templates = raw_t
        var pj: Dictionary = _read_json(data_path("provinces.json"))
        map_w = int(pj["map_w"])
        map_h = int(pj["map_h"])
        provs = [{}]
        for p in pj["provinces"]:
                var d: Dictionary = p
                d["id"] = int(d["id"])
                var nb: Array = []
                for x in d["neighbors"]:
                        nb.append(int(x))
                d["neighbors"] = nb
                var rv: Array = []
                for x in d["rivers"]:
                        rv.append(int(x))
                d["rivers"] = rv
                var lb: Array = d["label"]
                d["label"] = Vector2(float(lb[0]), float(lb[1]))
                d["infra"] = int(d["infra"])
                d["bunk"] = int(d.get("bunk", 0))
                d["port"] = bool(d.get("port", false))
                provs.append(d)
                if d["city"] != null:
                        city_index[d["city"]["name"]] = d["id"]
        var sj: Array = _read_json(data_path("states.json"))
        states = {}
        for s in sj:
                var st: Dictionary = s
                var pl: Array = []
                for x in st["provinces"]:
                        pl.append(int(x))
                st["provinces"] = pl
                st["center"] = int(st["center"])
                st["civ"] = int(st["civ"])
                st["mil"] = int(st["mil"])
                st["slots"] = int(st["slots"])
                st["civ_b"] = 0
                st["mil_b"] = 0
                st["infra_b"] = 0
                st["fort"] = 0
                st["stock"] = {"1": float(bal["local_stock_days"]), "2": float(bal["local_stock_days"])}
                states[st["id"]] = st
                weather[st["id"]] = "clear"
        # v0.48: il->ulke dizisi ve ulke->il indeksi (provinces VE states hazir; statik veri)
        _build_prov_country()
        _rebuild_blocked_arr()
        country_provs = {}
        for ci in range(1, provs.size()):
                var ctag: String = prov_country[ci]
                if ctag != "":
                        if not country_provs.has(ctag):
                                country_provs[ctag] = []
                        country_provs[ctag].append(ci)
        var n: int = provs.size()
        ctrl.resize(n)
        prov_units = []
        for i in range(n):
                prov_units.append([])
        var sc: Dictionary = _read_json(data_path("start_control.json"))
        start_ctrl.resize(provs.size())
        start_ctrl.fill("")
        for k in sc.keys():
                var v: String = sc[k]
                ctrl[int(k)] = SIDE_KEYS.find(v)
                start_ctrl[int(k)] = v
        sup = [PackedFloat32Array(), PackedFloat32Array()]
        for i in range(2):
                sup[i].resize(n)
        events = _read_json(data_path("events.json"))
        focus_tree = _read_json(data_path("focus_tree.json"))
        tech_defs = _read_json(data_path("research.json"))
        _init_neutrals()
        _init_diplo()
        ai_strat = {}          # v0.50: stratejik faz durumu senaryo basinda sifir
        trained_total = {}     # v0.50: egitim sayaci
        var bj: Variant = _read_json(data_path("borders.json"))
        if typeof(bj) == TYPE_DICTIONARY:
                borders = bj.get("pairs", {})
        for side in [REP, NAC]:
                pp[side] = 25.0
                var mpd: Dictionary = meta.get("manpower", {})
                manpower[side] = float(mpd.get(SIDE_KEYS[side], 180.0 if side == REP else 150.0))
                air[side] = 0
                conscription[side] = 0
                techs[side] = {"inf": 0, "art": 0, "arm": 0, "ind": 0, "doc": 0}
                research[side] = {}
                focus_active[side] = {}
                focus_done[side] = {}
                logi_until[side] = -1000
        var scn_data: Dictionary = _read_json(data_path("scenario.json"))
        sides = [{}, {}, {}, {}, {}]
        for key in ["REP", "NAC"]:
                var sd: Dictionary = scn_data["sides"][key]
                var idx: int = SIDE_KEYS.find(key)
                var col: Array = sd["color"]
                sides[idx] = {"name": sd["name"], "color": Color(col[0], col[1], col[2]), "capital": int(sd["capital"]),
                        "equipment": float(sd["equipment"]), "trainable": sd["trainable"].duplicate(), "queue": [], "train": [], "civ": 0, "mil": 0}
        for g in scn_data["generals"]:
                var gd: Dictionary = g
                gd["id"] = int(gd["id"])
                gd["side"] = SIDE_KEYS.find(gd["side"])
                generals[gd["id"]] = gd
        var army_keys: Dictionary = {}
        for a in scn_data["armies"]:
                var ad: Dictionary = a
                var aid: int = next_army_id
                next_army_id += 1
                var gen: int = -1
                if ad["general"] != null:
                        gen = int(ad["general"])
                armies[aid] = _new_army(aid, ad["name"], SIDE_KEYS.find(ad["side"]), gen)
                armies[aid]["key"] = String(ad.get("key", ""))   # v0.50: strateji katmani ordu anahtari (spear/guard/hold)
                army_keys[ad["key"]] = aid
        var counter: Dictionary = {}
        for u in scn_data["units"]:
                var ud: Dictionary = u
                for i in range(int(ud["n"])):
                        var key: String = str(ud["side"]) + ud["tpl"] + ud["city"]
                        counter[key] = int(counter.get(key, 0)) + 1
                        create_division(SIDE_KEYS.find(ud["side"]), ud["tpl"], int(ud["prov"]), army_keys.get(ud["army"], -1), ud["tags"], ud["city"], int(counter[key]))
        _cap0 = {REP: int(sides[REP]["capital"]), NAC: int(sides[NAC]["capital"])}
        _init_country_war_state()
        start_unix = Time.get_unix_time_from_datetime_string(bal["start_date"])
        end_unix = Time.get_unix_time_from_datetime_string(bal["end_date"])
        hour = 0
        if bool(meta.get("deploy", true)):
                _deploy_start()
        _init_production()
        _compute_supply()
        _update_economy_totals()
        if FileAccess.file_exists(data_path("sea_links.json")):
                var sl: Dictionary = _read_json(data_path("sea_links.json"))
                for rid in sl["regions"].keys():
                        var cv: int = SIDE_KEYS.find(String(sl["regions"][rid]["control"]))
                        sea_regions[rid] = {"name": String(sl["regions"][rid]["name"]), "control": max(0, cv)}
                for l in sl["links"]:
                        var la: int = int(city_index.get(l["a"], 0))
                        var lb: int = int(city_index.get(l["b"], 0))
                        if la > 0 and lb > 0 and la != lb:
                                sea_links.append({"a": la, "b": lb, "region": String(l["region"]), "hours": int(l["hours"])})

func create_division(side: int, tpl: String, prov: int, army: int, tags: Array, city: String, idx: int) -> Division:
        var t: Dictionary = templates[tpl]
        var u := Division.new()
        u.id = next_div_id
        next_div_id += 1
        u.side = side
        u.tpl = tpl
        u.name = "%d. %s (%s)" % [idx, t["name"], city]
        u.org_max = float(t["org"]) * side_org_mod(side)
        u.org = u.org_max
        u.hp_max = float(t["hp"])
        u.hp = u.hp_max
        u.atk = float(t["atk"])
        u.df = float(t["df"])
        u.speed = float(t["speed"])
        u.sup_use = float(t["sup"])
        var base_moral: float = 65.0
        if tpl in ["legion", "regulares", "intl"]:
                base_moral = 85.0
        elif tpl in ["ctv", "tank", "regular", "guardia"]:
                base_moral = 72.0
        if t.has("moral"):
                base_moral = float(t["moral"])
        u.moral = base_moral
        u.prov = prov
        u.army = army
        u.tags = tags.duplicate()
        divisions[u.id] = u
        prov_units[prov].append(u.id)
        return u

# ------------------------------------------------------------------ yardimcilar
func date_dict() -> Dictionary:
        return Time.get_datetime_dict_from_unix_time(start_unix + hour * 3600)

func date_text() -> String:
        var d: Dictionary = date_dict()
        return "%02d.%02d.%d %02d:00" % [d["day"], d["month"], d["year"], d["hour"]]

func date_key() -> String:
        var d: Dictionary = date_dict()
        return "%04d-%02d-%02d" % [d["year"], d["month"], d["day"]]

func other(side: int) -> int:
        return NAC if side == REP else REP

func infra_eff(p: int) -> int:
        var pd: Dictionary = provs[p]
        var sid: String = pd["state"]
        var add: int = 0
        var dmg: int = 0
        if sid != "" and states.has(sid):
                add = int(states[sid]["infra_b"])
                dmg = int(round(float(states[sid].get("bomb_inf", 0.0)) * 2.0))
        return int(max(0, min(5, int(pd["infra"]) + add) - dmg))

func weather_at(p: int) -> String:
        var sid: String = provs[p]["state"]
        if sid != "" and weather.has(sid):
                return weather[sid]
        return "clear"

func fort_mult(p: int) -> float:
        var f: float = 0.0
        var sid: String = provs[p]["state"]
        if sid != "" and states.has(sid):
                var st: Dictionary = states[sid]
                f = float(st["fort"]) * float(bal["fort_per_level"])
                if int(st["center"]) != p:
                        f *= 0.5
        f += float(int(provs[p].get("bunk", 0))) * float(bal.get("bunker_per_level", 0.0))
        return 1.0 + f

func cls_of(u: Division) -> String:
        if templates.has(u.tpl):
                return String(templates[u.tpl].get("cls", "inf"))
        return "inf"

func units_of_side_in(p: int, side: int) -> Array:
        var out: Array = []
        for id in prov_units[p]:
                var u: Division = divisions[id]
                if u.side == side:
                        out.append(u)
        return out

func enemy_present(p: int, side: int) -> bool:
        for id in prov_units[p]:
                var u: Division = divisions[id]
                if u.side != side:
                        return true
        return false

func friendly_present(p: int, side: int) -> bool:
        for id in prov_units[p]:
                var u: Division = divisions[id]
                if u.side == side:
                        return true
        return false

func adjacent_enemy_units(p: int, side: int) -> bool:
        for nb in provs[p]["neighbors"]:
                if enemy_present(nb, side):
                        return true
        return false

func count_provinces(side: int) -> int:
        var c: int = 0
        for i in range(1, provs.size()):
                if ctrl[i] == side:
                        c += 1
        return c

func count_units(side: int) -> int:
        var c: int = 0
        for u in divisions.values():
                if u.side == side and u.alive:
                        c += 1
        return c

func gen_att(u: Division) -> float:
        var b: float = 0.0
        if u.army != -1 and armies.has(u.army):
                var g: int = int(armies[u.army]["general"])
                if g != -1 and generals.has(g):
                        b += 0.03 * float(generals[g]["atk"])
        return b

func gen_def(u: Division) -> float:
        var b: float = 0.0
        if u.army != -1 and armies.has(u.army):
                var g: int = int(armies[u.army]["general"])
                if g != -1 and generals.has(g):
                        b += 0.03 * float(generals[g]["df"])
        return b

func unit_mod(u: Division) -> float:
        var m: float = (0.5 + 0.5 * u.org / max(u.org_max, 1.0)) * (0.6 + 0.4 * u.moral / 100.0) * (0.5 + 0.5 * u.supply)
        return m

# ------------------------------------------------------------------ ulus yardimcilari
func side_atk_mod(side: int) -> float:
        var t: Dictionary = techs.get(side, {})
        return 1.0 + 0.06 * float(t.get("inf", 0)) + 0.08 * float(t.get("art", 0)) + 0.05 * float(t.get("arm", 0))

func side_def_mod(side: int) -> float:
        return 1.0 + 0.06 * float(techs.get(side, {}).get("inf", 0))

func side_equip_mod(side: int) -> float:
        return 1.0 + 0.15 * float(techs.get(side, {}).get("ind", 0))

func side_org_mod(side: int) -> float:
        return 1.0 + 0.04 * float(techs.get(side, {}).get("doc", 0))

func air_mult(side: int, atk_side: bool, weather: String) -> float:
        var base: float = 0.05 if atk_side else 0.03
        var f: float = 1.0
        if weather == "rain" or weather == "snow" or weather == "mud":
                f = 0.4
        return 1.0 + base * float(air.get(side, 0)) * f

func _refresh_org(side: int) -> void:
        for u in divisions.values():
                if u.side == side:
                        var tpl: Dictionary = templates[u.tpl]
                        var om: float = float(tpl["org"]) * side_org_mod(side)
                        u.org_max = om
                        u.org = min(u.org, om)

# v0.28 savas gunlugu (journal.gd)
var journal: Array = []
var jbat: Dictionary = {}   # suren muharebeler
var jprev = []              # onceki gunun il denetimi

func jlog(tag: String, text: String) -> void:
        JournalScript.add(self, tag, text)

func jcmd(side: int, text: String) -> void:
        JournalScript.add(self, "K", "%s %s" % [JournalScript.short_name(self, side), text])

func journal_text(full: bool) -> String:
        return JournalScript.export_text(self, full)

func say(text: String, side: int = 0) -> void:
        log_msg.emit(text, side)
        var tag: String = "m" if text.ends_with("geri çekildi.") else "M"
        jlog(tag, text if side == 0 else "[%s] %s" % [JournalScript.short_name(self, side), text])

# ------------------------------------------------------------------ yol bulma
func _terr_move(p: int) -> float:
        var t: String = provs[p]["terrain"]
        return float(bal["terrain_move"].get(t, 1.0))

func move_cost(u: Division, from: int, to: int) -> float:
        var h: float = float(bal["move_base_hours"]) * _terr_move(to)
        h /= (0.6 + 0.12 * float(infra_eff(to)))
        h /= max(u.speed, 0.1)
        h /= float(bal["weather_move"].get(weather_at(to), 1.0))
        if provs[from]["rivers"].has(to):
                h *= 1.3
        if adjacent_enemy_units(to, u.side):
                h *= float(bal["zoc_mult"])
        return h

func _hpush(h: Array, d: float, v: int) -> void:
        h.append([d, v])
        var i: int = h.size() - 1
        while i > 0:
                var up: int = (i - 1) >> 1
                if h[up][0] <= h[i][0]:
                        break
                var tmp: Array = h[up]
                h[up] = h[i]
                h[i] = tmp
                i = up

func _hpop(h: Array) -> Array:
        var top: Array = h[0]
        var last: Array = h.pop_back()
        if h.is_empty():
                return top
        h[0] = last
        var i: int = 0
        while 2 * i + 1 < h.size():
                var ch: int = 2 * i + 1
                if ch + 1 < h.size() and h[ch + 1][0] < h[ch][0]:
                        ch += 1
                if h[i][0] <= h[ch][0]:
                        break
                var tmp: Array = h[i]
                h[i] = h[ch]
                h[ch] = tmp
                i = ch
        return top

func find_path(from: int, to: int, side: int, safe: bool = false) -> Array:
        if from == to:
                return []
        var n: int = provs.size()
        var dist := PackedFloat32Array()
        dist.resize(n)
        dist.fill(1.0e9)
        var prev := PackedInt32Array()
        prev.resize(n)
        prev.fill(-1)
        var done := PackedByteArray()
        done.resize(n)
        dist[from] = 0.0
        var open: Array = [[0.0, from]]
        while open.size() > 0:
                var cur: int = _hpop(open)[1]
                if done[cur] == 1:
                        continue
                done[cur] = 1
                if cur == to:
                        break
                for nb in provs[cur]["neighbors"]:
                        if done[nb] == 1:
                                continue
                        if provs[nb]["blocked"]:
                                continue
                        if safe and nb != to and (ctrl[nb] != side or enemy_present(nb, side)):
                                continue
                        var c: float = float(bal["move_base_hours"]) * _terr_move(nb) / (0.6 + 0.12 * float(infra_eff(nb)))
                        if enemy_present(nb, side) and nb != to:
                                c += 400.0
                        if ctrl[nb] != side:
                                c += 6.0
                        var nd: float = dist[cur] + c
                        if nd < dist[nb]:
                                dist[nb] = nd
                                prev[nb] = cur
                                _hpush(open, nd, nb)
        if prev[to] == -1:
                return []
        var path: Array = []
        var c2: int = to
        while c2 != from and c2 != -1:
                path.push_front(c2)
                c2 = prev[c2]
        return path

# ------------------------------------------------------------------ komutlar
func cmd_move(unit_ids: Array, target: int) -> int:
        if provs[target]["blocked"]:
                return 0
        if not unit_ids.is_empty() and divisions.has(unit_ids[0]):
                var mside: int = int(divisions[unit_ids[0]].side)
                if _is_peaceful_foreign(mside, target):
                        var pcty: String = country_of_prov(target)
                        var pnm: String = String(DIPLO_NAMES.get(pcty, pcty))
                        say("Savaşta olmadığın %s toprağına giremezsin. Önce Diplomasi panelinden savaş ilan et." % pnm, mside)
                        return 0
        if not unit_ids.is_empty() and divisions.has(unit_ids[0]):
                jcmd(int(divisions[unit_ids[0]].side), "elle emir: %d birlik -> %s" % [unit_ids.size(), String(provs[target]["name"])])
        DefenseScript.mark_manual(self, unit_ids)   # v0.22: elle emir hattan cikarmaz; emir bitince birlik hattina döner
        var n: int = 0
        for id in unit_ids:
                if not divisions.has(id):
                        continue
                var u: Division = divisions[id]
                if u.embarked:
                        continue
                u.attack_target = -1
                u.support_target = -1
                u.hold = false   # v0.50: yeni emir "yerinde kal"i kaldirir
                u.progress = 0.0
                if u.prov == target:
                        u.path = []
                        if enemy_present(target, u.side):
                                u.attack_target = target
                                n += 1
                        continue
                if ctrl[target] != u.side or enemy_present(target, u.side):
                        war_started = true
                if ctrl[target] == u.side and not enemy_present(target, u.side):
                        u.path = find_path(u.prov, target, u.side, true)
                        if u.path.is_empty():
                                u.path = find_path(u.prov, target, u.side, false)
                else:
                        u.path = find_path(u.prov, target, u.side, false)
                if u.path.size() > 0:
                        n += 1
        return n


func cmd_stop(unit_ids: Array) -> void:
        for id in unit_ids:
                if divisions.has(id):
                        var u: Division = divisions[id]
                        u.path = []
                        u.attack_target = -1
                        u.support_target = -1
                        u.progress = 0.0

# v0.50 (fork): secili birliklerin hareket / saldiri / destek emri iptal; birlik bulundugu ilde kalir.
# YZ hat/plan yonetimi bu birliklere artik dokunmaz (savunma redistribute + taarruz order_tick atlar).
func cmd_hold(unit_ids: Array) -> int:
        var n: int = 0
        for id in unit_ids:
                if not divisions.has(id):
                        continue
                var u: Division = divisions[id]
                if u.embarked:
                        continue
                u.path = []
                u.attack_target = -1
                u.support_target = -1
                u.progress = 0.0
                u.hold = true
                _leave_offense(id)
                n += 1
        if n > 0:
                jcmd(int(divisions[unit_ids[0]].side) if divisions.has(unit_ids[0]) else player_side, "yerinde kal: %d birlik" % n)
        return n

func _clear_hold(ids: Array) -> void:
        for id in ids:
                if divisions.has(id):
                        divisions[id].hold = false

func cmd_create_army(unit_ids: Array, side: int) -> int:
        var aid: int = next_army_id
        next_army_id += 1
        armies[aid] = _new_army(aid, "%d. Ordu" % aid, side, -1)
        for id in unit_ids:
                if divisions.has(id) and divisions[id].side == side:
                        divisions[id].army = aid
        _inherit_plan(aid)
        _cleanup_armies()
        jcmd(side, "yeni ordu %d (%d birlik)" % [aid, unit_ids.size()])
        return aid

func cmd_assign_general(army_id: int, general_id: int) -> void:
        if not armies.has(army_id):
                return
        for aid in armies.keys():
                if int(armies[aid]["general"]) == general_id and general_id != -1:
                        armies[aid]["general"] = -1
        armies[army_id]["general"] = general_id

# v0.33 (HOI4 "support attack"): birlik kendi ilinden SUREN bir saldiriya katilir, il dusse de iceri girmez.
# Doner: {"n": destege gecen birlik, "msg"}
func cmd_support_attack(unit_ids: Array, target: int) -> Dictionary:
        if target <= 0 or target >= provs.size() or provs[target]["blocked"] or unit_ids.is_empty() or not divisions.has(unit_ids[0]):
                return {"n": 0, "msg": "Destek için saldırı altındaki bir düşman iline dokun."}
        var side: int = divisions[unit_ids[0]].side
        if int(ctrl[target]) == side or not enemy_present(target, side):
                return {"n": 0, "msg": "Destek için düşman birliği olan bir il seç."}
        var ok: Array = []
        for id in unit_ids:
                if not divisions.has(id):
                        continue
                var u: Division = divisions[id]
                if u.alive and not u.embarked and not u.routed and u.side == side and provs[u.prov]["neighbors"].has(target):
                        ok.append(u)
        if ok.is_empty():
                return {"n": 0, "msg": "Seçili birliklerin hiçbiri %s iline komşu değil." % String(provs[target]["name"])}
        # desteklenecek asil saldiri, destege gecirilenlerin DISINDA kalmali
        var main: bool = false
        for v in divisions.values():
                if v.alive and v.side == side and not ok.has(v) and (v.attack_target == target or (not v.path.is_empty() and int(v.path[0]) == target)):
                        main = true
                        break
        if not main:
                return {"n": 0, "msg": "%s üzerinde süren bir saldırı yok. Önce saldır, sonra destek ver." % String(provs[target]["name"])}
        for u2 in ok:
                u2.path = []
                u2.attack_target = -1
                u2.support_target = target
                u2.hold = false   # v0.50: destek emri de "yerinde kal"i kaldirir
                u2.progress = 0.0
                _leave_offense(u2.id)
        jcmd(side, "destek saldirisi: %d birlik -> %s" % [ok.size(), String(provs[target]["name"])])
        return {"n": ok.size(), "msg": "%d birlik %s saldırısını destekliyor." % [ok.size(), String(provs[target]["name"])]}

# Birligi suren taarruz planinin saldiran listesinden cikarir
func _leave_offense(uid: int) -> void:
        if off_units.has(uid):
                var aid: int = int(off_units[uid])
                if offenses.has(aid):
                        offenses[aid]["units"].erase(uid)
                off_units.erase(uid)

# v0.33: orduyu cografi olarak ikiye boler (yan yana iki parca). Savunma hatti varsa hat da ikiye ayrilir.
func cmd_split_army(aid: int) -> int:
        if not armies.has(aid):
                return -1
        var list: Array = army_units(aid)
        if list.size() < 2:
                return -1
        var mean := Vector2.ZERO
        for u in list:
                mean += provs[u.prov]["label"]
        mean /= float(list.size())
        var sxx: float = 0.0
        var syy: float = 0.0
        var sxy: float = 0.0
        for u1 in list:
                var d: Vector2 = provs[u1.prov]["label"] - mean
                sxx += d.x * d.x
                syy += d.y * d.y
                sxy += d.x * d.y
        var axis: Vector2 = Vector2.from_angle(0.5 * atan2(2.0 * sxy, sxx - syy))
        var scored: Array = []
        for u2 in list:
                scored.append([(provs[u2.prov]["label"] - mean).dot(axis), int(u2.id)])
        scored.sort()
        var moved: Array = []
        for i in range(int(scored.size() / 2), scored.size()):
                moved.append(int(scored[i][1]))
        var old: Dictionary = armies[aid]
        var side: int = int(old["side"])
        var new_aid: int = next_army_id
        next_army_id += 1
        armies[new_aid] = _new_army(new_aid, "%s (2)" % String(old["name"]), side, -1)
        armies[new_aid]["stance"] = int(old.get("stance", 1))
        armies[new_aid]["nation"] = String(old.get("nation", ""))
        for id in moved:
                _leave_offense(id)
                divisions[id].army = new_aid
        DefenseScript.split_lines(self, aid, new_aid, moved)
        jcmd(side, "ordu bolundu: %d -> %d (%d/%d birlik)" % [aid, new_aid, list.size() - moved.size(), moved.size()])
        return new_aid

# ------------------------------------------------------------------ ordular ve generaller
func nation_color(tag: String) -> Color:
        var a: Array = meta.get("neutral_colors", {}).get(tag, [0.7, 0.7, 0.7])
        return Color(float(a[0]), float(a[1]), float(a[2]))

# v0.50 (fork): YZ'nin cepheye bakan bir ilde tutacagi en az birlik sayisi — savunma hatlari
# (_group_need) ve koridor nobeti bu olcuyu paylasir. Savunan: bunker seviyesi. Saldirgan YZ:
# karsisinda insan oyuncu yoksa yarim seviye; acilan taarruz koridorunda en az corridor_min.
func fort_min(p: int, side: int) -> int:
        if side == player_side:
                return 0
        var front: bool = false
        for nb in provs[p]["neighbors"]:
                if int(ctrl[nb]) == other(side):
                        front = true
                        break
        if not front:
                return 0
        var b: int = int(provs[p].get("bunk", 0))
        if side == aggressor_side():
                if player_side != other(side):
                        b = int(ceil(float(b) / 2.0))
                if ai_strat.get("corridor", {}).has(p):
                        b = maxi(b, int(meta.get("ai_strategy", {}).get("corridor_min", 2)))
        return b

# v0.33.1: yapay zeka cepheye bakan tahkimatli (Maginot/Siegfried) illeri bosaltmaz.
# bunk 4+ -> 2 birlik, bunk 2-3 -> 1 birlik yerinde kalir (once kale birlikleri). Oyuncunun birliklerine uygulanmaz.
# v0.50 (fork): yarma kolu (faz <= 1) nobete baglanmaz; taarruz koridorunda corridor_min birlik kalir;
# tahkimatsiz ilde nobet zirhli/motorluyu baglamaz (koridor nobeti yarma gucunu yemesin).
func garrison_hold(u: Division) -> bool:
        if u.side == player_side and u.nation == "":
                return false
        if u.embarked or u.routed:
                return false
        if u.side == aggressor_side() and int(ai_strat.get("phase", 0)) <= 1 and armies.has(u.army) \
                        and meta.get("ai_strategy", {}).get("spear", []).has(armies[u.army].get("key", "")):
                return false   # v0.50: yarma kolunun tumenleri tahkimat nobetine takilmaz
        var front: bool = false
        for nb in provs[u.prov]["neighbors"]:
                if int(ctrl[nb]) == other(u.side):
                        front = true
                        break
        if not front:
                return false
        var b: int = int(provs[u.prov].get("bunk", 0))
        var fortified: bool = b > 0
        if not fortified and cls_of(u) in ["arm", "mot"]:
                return false   # koridor nobeti zirhliyi baglamaz
        var need: int = 0
        if b >= 2:
                need = (1 if u.side == aggressor_side() else b)   # v0.44: savunan en az bunker seviyesi kadar tutar
        if u.side == aggressor_side() and ai_strat.get("corridor", {}).has(u.prov):
                need = maxi(need, int(meta.get("ai_strategy", {}).get("corridor_min", 2)))
        if need <= 0:
                return false
        var mine_fort: bool = cls_of(u) == "fort"
        var rank: int = 0
        for id in prov_units[u.prov]:
                if id == u.id or not divisions.has(id):
                        continue
                var v: Division = divisions[id]
                if v.side != u.side or v.routed or (not fortified and cls_of(v) in ["arm", "mot"]):
                        continue
                var fort: bool = cls_of(v) == "fort"
                if (fort and not mine_fort) or (fort == mine_fort and v.id < u.id):
                        rank += 1
        return rank < need

func army_nation(aid: int) -> String:
        return String(armies[aid].get("nation", "")) if armies.has(aid) else ""

# Oyuncu yalniz kendi asil ordusunu yonetir (Benelüks ordulari kendi komutanliginda)
func is_commandable(u: Division) -> bool:
        return u.side == player_side and u.nation == ""

func army_color(aid: int) -> Color:
        if aid != -1 and armies.has(aid):
                return Color.html(String(armies[aid]["color"]))
        return Color(0.7, 0.7, 0.7)

func next_color(side: int) -> String:
        var used: Dictionary = {}
        for a in armies.values():
                if a["side"] == side:
                        used[a["color"]] = true
        for c in ARMY_COLORS:
                if not used.has(c):
                        return c
        return ARMY_COLORS[armies.size() % ARMY_COLORS.size()]

func _new_army(aid: int, nm: String, side: int, gen: int) -> Dictionary:
        return {"id": aid, "name": nm, "side": side, "general": gen, "color": next_color(side),
                "atk_on": false, "verdict": VERDICT_NONE, "stance": 1, "pockets": false, "key": ""}

func army_units(aid: int) -> Array:
        var out: Array = []
        for u in divisions.values():
                if u.army == aid and u.alive:
                        out.append(u)
        return out

func army_of_selection(unit_ids: Array, side: int) -> int:
        var a: int = -2
        for id in unit_ids:
                if not divisions.has(id):
                        continue
                var d: Division = divisions[id]
                if d.side != side:
                        continue
                if a == -2:
                        a = d.army
                elif a != d.army:
                        return -1
        if a == -2:
                return -1
        return a

func cmd_army_rename(aid: int, nm: String) -> void:
        if armies.has(aid) and nm.strip_edges() != "":
                armies[aid]["name"] = nm.strip_edges()

func cmd_army_color(aid: int, hex: String) -> void:
        if armies.has(aid):
                armies[aid]["color"] = hex

func cmd_disband_army(aid: int) -> void:
        if armies.has(aid):
                jcmd(int(armies[aid]["side"]), "ordu %d dagitildi" % aid)
        OffenseScript.delete_plan(self, aid)
        for u in army_units(aid):
                u.army = -1
        armies.erase(aid)

func cmd_remove_from_army(unit_ids: Array) -> void:
        for id in unit_ids:
                if divisions.has(id):
                        divisions[id].army = -1
        _cleanup_armies()

# v0.25: butun birlikleri baska orduya tasinan ordunun taarruz plani kaybolmasin
func _inherit_plan(dest: int) -> void:
        if offenses.has(dest) or not armies.has(dest):
                return
        for old in offenses.keys():
                if old != dest and armies.has(old) and army_units(old).is_empty() and int(armies[old]["side"]) == int(armies[dest]["side"]):
                        OffenseScript.transfer(self, int(old), dest)
                        say("%s: taarruz planı bu orduya devredildi." % String(armies[dest]["name"]), int(armies[dest]["side"]))
                        return

# v0.25: cep temizleme emri (ordu basina ac/kapa)
func army_pockets(aid: int) -> bool:
        return armies.has(aid) and bool(armies[aid].get("pockets", false))

func cmd_army_set_pockets(aid: int, on: bool) -> void:
        if armies.has(aid):
                armies[aid]["pockets"] = on
                jcmd(int(armies[aid]["side"]), "ordu %d cep temizleme %s" % [aid, "acik" if on else "kapali"])
                if on:
                        OffenseScript.pocket_tick(self)

func _cleanup_armies() -> void:
        for aid in armies.keys():
                if army_units(aid).is_empty():
                        armies.erase(aid)

# ------------------------------------------------------------------ general-ordular paneli (v0.20)
# Alt paneldeki ordu kartlari bu fonksiyonlari okur/cagirir. Savas sistemi yeniden kurulana dek
# bunlar yalnizca ordunun EMIR DURUMUNU tutar (kayit dosyasina yazilir).
func army_attack_on(aid: int) -> bool:
        if not armies.has(aid):
                return false
        return bool(armies[aid].get("atk_on", false))

func army_verdict(aid: int) -> int:
        if not armies.has(aid):
                return VERDICT_NONE
        return int(armies[aid].get("verdict", VERDICT_NONE))


# Saldiri emri ver / kaldir. Emir yalnizca durum olarak saklanir (savas mekanigi sonraki asama).
func cmd_army_attack(aid: int, on: bool) -> void:
        if armies.has(aid):
                if not on:
                        jcmd(int(armies[aid]["side"]), "ordu %d saldiriyi durdurdu" % aid)
                armies[aid]["atk_on"] = on

# Saldiriyi durdur: emri kaldirir, su an saldiran birliklerin saldirisini keser.
func cmd_army_stop_attack(aid: int) -> void:
        if not armies.has(aid):
                return
        OffenseScript.stop(self, aid)   # v0.23: taarruz plani varsa saldiranlar hattina doner
        armies[aid]["atk_on"] = false
        for u in army_units(aid):
                u.support_target = -1
                if u.attack_target != -1:
                        u.attack_target = -1
                        u.path = []
                        u.progress = 0.0


# YZ gorusu (yesil tik / sari unlem / kirmizi carpi). Degerlendirmeyi yapan sistem henuz yok;
# ileride saldiri plani cozumleyicisi bu fonksiyonu cagiracak.
func cmd_army_set_verdict(aid: int, verdict: int) -> void:
        if armies.has(aid) and verdict >= VERDICT_NONE and verdict <= VERDICT_BAD:
                armies[aid]["verdict"] = verdict

# ------------------------------------------------------------------ savunma hatlari (v0.21; mantik defense.gd'de)
func line_candidates(side: int) -> Dictionary:
        return DefenseScript.candidates(self, side)

func line_countries_at(pid: int, side: int) -> Array:
        return DefenseScript.countries_at(self, pid, side)

func line_auto_provs(side: int, country: String) -> Array:
        return DefenseScript.auto_provs(self, side, country)

func line_main_country(plist: Array, side: int) -> String:
        return DefenseScript.main_country(self, plist, side)

func line_country_name(tag: String) -> String:
        return DefenseScript.country_name(self, tag)

func line_hostile_names(side: int) -> String:
        return DefenseScript.hostile_names(self, side)

func line_facing(pid: int, side: int) -> Array:
        return DefenseScript.facing(self, pid, side)

# Secili birliklerle hat kurar (kind: "single" | "auto" | "manual"). Doner: {"ok", "msg", ...}
func cmd_line_create(unit_ids: Array, provs_in: Array, kind: String, country: String) -> Dictionary:
        _clear_hold(unit_ids)   # v0.50: hat kurmak "yerinde kal"i kaldirir
        var side: int = player_side
        for id in unit_ids:
                if divisions.has(id):
                        side = divisions[id].side
                        break
        var names: Array = []
        for i in range(mini(8, provs_in.size())):
                names.append(String(provs[int(provs_in[i])]["name"]))
        jcmd(side, "savunma hatti: %d birlik, %d il (%s)" % [unit_ids.size(), provs_in.size(), ", ".join(PackedStringArray(names))])
        return DefenseScript.create(self, side, unit_ids, provs_in, kind, country)

# Birlikleri hatlarindan cikarir. Doner: cikarilan birlik sayisi
func cmd_line_release(unit_ids: Array) -> int:
        return DefenseScript.release_units(self, unit_ids, true)

# v0.33: secili birliklerin bagli oldugu TUM savunma hatlarini siler. Doner: silinen hat sayisi
func cmd_line_delete(unit_ids: Array) -> int:
        var um: Dictionary = DefenseScript.unit_lines(self)
        var n: int = 0
        for id in unit_ids:
                if um.has(id) and DefenseScript.delete_line(self, int(um[id])):
                        n += 1
        return n

func cmd_line_add_provs(lid: int, provs_in: Array) -> Dictionary:
        return DefenseScript.add_provs(self, lid, provs_in)

func cmd_line_set_provs(lid: int, provs_in: Array) -> Dictionary:
        return DefenseScript.set_provs(self, lid, provs_in)

# birlik -> hat kimligi
func line_unit_map() -> Dictionary:
        return DefenseScript.unit_lines(self)

func lines_of_side(side: int) -> Array:
        var out: Array = []
        for lid in def_lines.keys():
                if int(def_lines[lid]["side"]) == side:
                        out.append(def_lines[lid])
        return out

# ------------------------------------------------------------------ ofansif (taarruz) hatti (v0.23; mantik offense.gd'de)
func offense_valid_target(side: int, pid: int) -> bool:
        return OffenseScript.valid_target(self, side, pid)

# Dokunuslardan onizleme: {"targets", "corridor", "edge", "arrow", "need", "verdict", ...}
func offense_preview(side: int, aid: int, taps: Array) -> Dictionary:
        return OffenseScript.preview(self, side, aid, taps)

func offense_of(aid: int) -> Dictionary:
        if offenses.has(aid):
                return offenses[aid]
        return {}

# Ordu icin taarruz plani (hedef hatti) kurar. Doner: {"ok", "msg", ...}
func cmd_offense_plan(aid: int, taps: Array) -> Dictionary:
        return OffenseScript.create_plan(self, aid, taps)

# Plani yurutur (kart: saldiri oku). Doner: {"ok", "msg", ...}
func cmd_offense_execute(aid: int) -> Dictionary:
        for u in army_units(aid):
                u.hold = false   # v0.50: taarruz emri "yerinde kal"i kaldirir
        return OffenseScript.execute(self, aid)

# v0.24: taarruz tarzi (0 Dikkatli, 1 Dengeli, 2 Agresif), ordu basina
func army_stance(aid: int) -> int:
        return OffenseScript.stance_of(self, aid)

func cmd_army_set_stance(aid: int, s: int) -> void:
        if armies.has(aid):
                armies[aid]["stance"] = clampi(s, 0, 2)
                jcmd(int(armies[aid]["side"]), "ordu %d tarz: %s" % [aid, ["Dikkatli", "Dengeli", "Agresif"][clampi(s, 0, 2)]])

# v0.24: YZ gorusunun sayisal ayrintisi (plan yoksa bos)
func offense_detail(aid: int) -> Dictionary:
        if not offenses.has(aid):
                return {}
        var P: Dictionary = offenses[aid]
        OffenseScript.refresh_plan(self, P)
        var d: Dictionary = OffenseScript.assess_detail(self, P)
        d["active"] = bool(P["active"])
        d["cap"] = OffenseScript.bonus_cap(self, aid)
        d["stage"] = int(P.get("stage", 1))
        d["queued"] = P.get("next", []).size()
        return d

# v0.24: saldiran birligin planlama bonusu (muharebede saldiri gucune eklenir)
func plan_bonus(u: Division) -> float:
        if not off_units.has(u.id):
                return 0.0
        var P: Dictionary = offense_of(int(off_units[u.id]))
        if P.is_empty() or not bool(P["active"]):
                return 0.0
        return float(P.get("bonus", 0.0))

func originally_owned(p: int, side: int) -> bool:
        if String(start_ctrl[p]) == SIDE_KEYS[side]:
                return true
        var tag: String = String(provs[p].get("country", ""))
        return neutrals.has(tag) and int(neutrals[tag]["ally"]) == side

# v0.27: cok asamali taarruz
func offense_stage_preview(aid: int, taps: Array) -> Dictionary:
        return OffenseScript.preview_stage(self, aid, taps)

func cmd_offense_add_stage(aid: int, taps: Array) -> Dictionary:
        return OffenseScript.add_stage(self, aid, taps)

func cmd_offense_pop_stage(aid: int) -> void:
        OffenseScript.pop_stage(self, aid)

func cmd_offense_delete(aid: int) -> void:
        OffenseScript.delete_plan(self, aid)

# Bir ilde baslangic konuslanmasinda en fazla bu kadar birlik (v0.20: savas plani sistemi kaldirildi).
const MAX_PER_PROV := 4
var CAPITAL_MAX_MOVES: int = 2      # hukumet en fazla bu kadar kez tasinabilir (Madrid -> Valencia -> Barselona)
var _cap_moves: Dictionary = {}
const POCKET_GRACE := 12         # saat: kara yolu bu kadar sure kesik kalirsa birlik kusatilmis sayilir
const POCKET_ALERT_GAP := 48     # saat: ayni taraf icin iki kusatma uyarisi arasi en az sure
var _cut_since: Dictionary = {}
var _pocket_alert_hour: Dictionary = {}

var _fr_cache: Dictionary = {}
var _linked: Array = [PackedByteArray(), PackedByteArray()]   # 0 kusatilmis, 1 bagli, 2 liman cebi
var _comp: Array = [PackedInt32Array(), PackedInt32Array()]     # v0.25: il -> toprak parcasi no
var _home_comp: Array = [-1, -1]                                # v0.29: ana vatan parcasi
var _port_set: Dictionary = {}
# v0.48 PERFORMANS: offense.gd cephe/BFS taramalari (4946 il) her plan-preview'da yeniden kosuyordu;
# ai_plan tek gunde ~50 preview x ~28 ms = saniyeler. Ayni (taraf, pre) sonucu onbellekten gelir;
# ctrl degisince colors_changed uzerinden dusuyor (_invalidate_fr).
var _snap_front: Dictionary = {}        # "side|pre" -> {"front": Array, "bfs": Dictionary}
# v0.48: "savas acilinca dusman olacak il" haritasi taraf basina bir kez hesaplanir
# (PackedByteArray; etiket bazli memo ile kurulum ~3-6 ms) ve colors_changed'de dusmus olur.
# plan_prov(pre) cagrilari artik dizi okuma — 4946 illik YZ plan taramalari 20-60 kat hizlanir.
var _future_arr_cache: Dictionary = {}   # side -> PackedByteArray

func future_arr(side: int) -> PackedByteArray:
        _ensure_fresh()
        var hit: Variant = _future_arr_cache.get(side, null)
        if typeof(hit) == TYPE_PACKED_BYTE_ARRAY:
                return hit
        # Memo (ulke etiketi -> ctrl sinifi -> bool): future_enemy'in sonucu etiket VE ctrl
        # sinifina baglidir (ayni ulkenin illeri savasa katilmadan POR, katildiktan sonra REP
        # kontrollu olabilir). blocked'a BAKILMAZ: tarafsiz ulke illeri bloklu olsa da bekleyen
        # taarruz hatti cizilebilir (future_enemy ile birebir ayni semantik).
        var tmemo: Dictionary = {}
        var arr := PackedByteArray()
        arr.resize(provs.size())
        for p in range(1, provs.size()):
                var c: int = int(ctrl[p])
                if c == side:
                        arr[p] = 0
                        continue
                var tag: String = prov_country[p]
                if tag == "":
                        arr[p] = 0
                        continue
                var tg = tmemo.get(tag, null)
                if tg == null:
                        tg = {}
                        tmemo[tag] = tg
                if not tg.has(c):
                        tg[c] = OffenseScript.future_enemy(self, p, side)
                arr[p] = 1 if bool(tg[c]) else 0
        _future_arr_cache[side] = arr
        return arr
# v0.48: ulke etiketi -> il listesi (surrender/overview/ilan taramalari 40 ulke x 4946 il yerine)
var country_provs: Dictionary = {}
# v0.48: political palet yalnizca gercek ctrl/cep degisiminde yeniden yapilir (map_view filtresi)
var _palette_dirty: bool = true
# v0.49: baris konferansinda ILHAK edilen iller (il -> taraf). Ilhak topragi kontrol eden
# tarafin EGEMEN topragidir: kendi renginde gorunur, isgal taramasi cizilmez. Baslangictan
# tarafa ait toprakla (Fransa-REP gibi) karismasin diye start_ctrl'den ayri tutulur.
var annex_provs: Dictionary = {}

func _init() -> void:
        colors_changed.connect(_invalidate_fr)

func _invalidate_fr() -> void:
        _fr_cache.clear()
        # v0.48: ele gecirme gibi ucuslarin invalidatesi TAM temizlik yapmaz; onbellek en fazla
        # 3 oyun saati bayat hizmet eder (savasta saatlik ele gecirme = gunde 10-24 kez
        # ~50 ms'lik cephe/BFS yeniden kurulumuydu). Yapisal degisimler hard_invalidate_front
        # ile aninda dusurur.
        _fr_stale = true
        _fr_epoch += 1   # v0.48: bekleyen YZ planlari "cephe degisti"yi tek int karsilastirmayla anlar

var _fr_epoch: int = 0
var _fr_stale: bool = false
var _fr_built_hour: int = -10

func hard_invalidate_front() -> void:
        _rebuild_blocked_arr()   # v0.48: blocked degisimi de burada yansir
        _snap_front.clear()
        _future_arr_cache.clear()
        _fr_stale = false
        _fr_built_hour = hour
        _fr_epoch += 1

func _ensure_fresh() -> void:
        if _fr_stale and hour - _fr_built_hour >= 3:
                _snap_front.clear()
                _future_arr_cache.clear()
                _fr_stale = false
                _fr_built_hour = hour

# ------------------------------------------------------------------ cephe analizi
func frontier_dict(side: int, neutral_too: bool = false) -> Dictionary:
        var ck: int = side + (100 if neutral_too else 0)
        var ce: Variant = _fr_cache.get(ck, null)
        if ce != null and int(ce[0]) == hour:
                return ce[1]
        var enemy: int = other(side)
        var out: Dictionary = {}
        for p in range(1, provs.size()):
                if ctrl[p] != side or provs[p]["blocked"]:
                        continue
                var threat: float = 0.0
                for id in prov_units[p]:
                        if divisions.has(id) and divisions[id].side == enemy:
                                threat += 2.0
                for nb in provs[p]["neighbors"]:
                        if nb <= 0:
                                continue
                        # v0.15: tarafsız/dış toprağa bakan sınır barışta da hat çizilebilir (HOI4 border front)
                        if neutral_too and ctrl[nb] != side and ctrl[nb] != enemy:
                                threat += 0.75
                        if provs[nb]["blocked"]:
                                continue
                        if ctrl[nb] == enemy:
                                threat += 1.0
                        for id2 in prov_units[nb]:
                                if divisions[id2].side == enemy:
                                        threat += 1.5
                if threat > 0.0:
                        out[p] = threat
        _fr_cache[ck] = [hour, out]
        return out


func frontier_component(seeds: Array, fr: Dictionary) -> Array:
        var seen: Dictionary = {}
        var q: Array = []
        for s in seeds:
                if fr.has(s) and not seen.has(s):
                        seen[s] = true
                        q.append(s)
        var head: int = 0
        while head < q.size():
                var cur: int = q[head]
                head += 1
                for nb in provs[cur]["neighbors"]:
                        if fr.has(nb) and not seen.has(nb):
                                seen[nb] = true
                                q.append(nb)
        var out: Array = seen.keys()
        out.sort()
        return out


func _components(fr: Dictionary) -> Array:
        var seen: Dictionary = {}
        var comps: Array = []
        for s in fr.keys():
                if seen.has(s):
                        continue
                var comp: Array = frontier_component([s], fr)
                for p in comp:
                        seen[p] = true
                comps.append(comp)
        return comps

func _bfs_dist(start: int, set_: Dictionary) -> Dictionary:
        var d: Dictionary = {start: 0}
        var q: Array = [start]
        var head: int = 0
        while head < q.size():
                var c: int = q[head]
                head += 1
                for nb in provs[c]["neighbors"]:
                        if set_.has(nb) and not d.has(nb):
                                d[nb] = int(d[c]) + 1
                                q.append(nb)
        return d

func _cmp_chain(x, y, d1: Dictionary, ref: Vector2) -> bool:
        var dx: int = int(d1.get(int(x), 0))
        var dy: int = int(d1.get(int(y), 0))
        if dx != dy:
                return dx < dy
        return (provs[int(x)]["label"] - ref).length() < (provs[int(y)]["label"] - ref).length()

# Bir cephe bilesenini denizden denize sirali zincir haline getirir (uc noktadan BFS mesafesi)
func _front_chain(comp: Array) -> Array:
        if comp.size() <= 2:
                return comp.duplicate()
        var set_: Dictionary = {}
        for p in comp:
                set_[int(p)] = true
        var d0: Dictionary = _bfs_dist(int(comp[0]), set_)
        var e1: int = int(comp[0])
        var best: int = -1
        for k in d0.keys():
                if int(d0[k]) > best or (int(d0[k]) == best and int(k) > e1):
                        best = int(d0[k])
                        e1 = int(k)
        var d1: Dictionary = _bfs_dist(e1, set_)
        var lst: Array = comp.duplicate()
        lst.sort_custom(_cmp_chain.bind(d1, provs[e1]["label"]))
        return lst


# ------------------------------------------------------------------ cephe bolusturme (AI tum cephe)
func _split_lengths(total: int, weights: Array) -> Array:
        var wsum: float = 0.0
        for w in weights:
                wsum += float(w)
        var out: Array = []
        if wsum <= 0.0:
                for i in range(weights.size()):
                        out.append(0)
                return out
        var given: int = 0
        var rema: Array = []
        for i2 in range(weights.size()):
                var ex: float = float(total) * float(weights[i2]) / wsum
                var l: int = int(floor(ex))
                out.append(l)
                given += l
                rema.append([ex - floor(ex), i2])
        rema.sort_custom(func(x, y): return x[0] > y[0])
        var left: int = total - given
        var k: int = 0
        while left > 0 and not rema.is_empty() and k < rema.size() * 4:
                var idx: int = int(rema[k % rema.size()][1])
                if float(weights[idx]) > 0.0:
                        out[idx] = int(out[idx]) + 1
                        left -= 1
                k += 1
        return out


# ------------------------------------------------------------------ muharebe ozeti (UI balonu icin)
func _brief_units(lst: Array) -> Array:
        var out: Array = []
        var sorted_l: Array = lst.duplicate()
        sorted_l.sort_custom(func(x, y): return x.org > y.org)
        for u in sorted_l:
                if out.size() >= 8:
                        break
                out.append({"name": u.name, "org": int(100.0 * u.org / max(u.org_max, 1.0)), "hp": int(100.0 * u.hp / max(u.hp_max, 1.0)),
                        "moral": int(u.moral), "sup": int(100.0 * u.supply), "ent": u.entrench, "army": u.army})
        return out

# ------------------------------------------------------------------ oyun basi: konuslanma + hazirlik
const START_UNITS_PER_FRONT := 1.7   # ilk konuslanmada cephe ili basina hedef birlik sayisi
const START_MAX_DIST := 2            # birlikler cepheye en fazla bu kadar il uzakta baslar
var _hist_armies: Array = []         # oyuncu tarafinin tarihi ordulari (hazirlik ekraninda geri yuklenebilir)

func _front_dist(side: int, fr: Dictionary) -> Dictionary:
        var dist: Dictionary = {}
        var q: Array = []
        for p in fr.keys():
                dist[int(p)] = 0
                q.append(int(p))
        var head: int = 0
        while head < q.size():
                var c: int = q[head]
                head += 1
                for nb in provs[c]["neighbors"]:
                        if dist.has(nb) or provs[nb]["blocked"] or ctrl[nb] != side:
                                continue
                        dist[nb] = int(dist[c]) + 1
                        q.append(nb)
        return dist

func _relocate_unit(u: Division, to: int) -> void:
        prov_units[u.prov].erase(u.id)
        u.prov = to
        prov_units[to].append(u.id)
        u.path = []
        u.progress = 0.0

func _deploy_start() -> void:
        for side in [REP, NAC]:
                _fr_cache.clear()
                var fr: Dictionary = frontier_dict(side)
                if fr.is_empty():
                        continue
                var dist: Dictionary = _front_dist(side, fr)
                var count: Dictionary = {}
                var total: int = 0
                for u in divisions.values():
                        if u.side == side and u.alive:
                                count[u.prov] = int(count.get(u.prov, 0)) + 1
                                if dist.has(u.prov):
                                        total += 1
                var near: Array = []
                for p in dist.keys():
                        if int(dist[p]) <= START_MAX_DIST:
                                near.append(int(p))
                # 1) cepheden uzak (ama karadan ulasilabilir) birlikleri yakin illere cek
                var far: Array = []
                for u2 in divisions.values():
                        if u2.side == side and u2.alive and dist.has(u2.prov) and int(dist[u2.prov]) > START_MAX_DIST:
                                far.append(u2)
                far.sort_custom(func(x, y): return int(dist[x.prov]) > int(dist[y.prov]))
                for u3 in far:
                        var best: int = -1
                        var bs: float = 1.0e9
                        for p2 in near:
                                var cn: int = int(count.get(p2, 0))
                                if cn >= MAX_PER_PROV:
                                        continue
                                var sc: float = (provs[p2]["label"] - provs[u3.prov]["label"]).length() + 120.0 * float(cn) + 60.0 * float(dist[p2])
                                if sc < bs:
                                        bs = sc
                                        best = p2
                        if best == -1:
                                continue
                        count[u3.prov] = int(count.get(u3.prov, 0)) - 1
                        count[best] = int(count.get(best, 0)) + 1
                        _relocate_unit(u3, best)
                # 2) cephe uzunluguna gore takviye: once en bos ve en tehditli cephe illerine
                var want: int = int(ceil(START_UNITS_PER_FRONT * float(fr.size())))
                var tpls: Array = ["falange", "falange", "requete"] if side == NAC else ["milicia"]
                var added: int = 0
                while total < want and added < 200:
                        var bp: int = -1
                        var bsc: float = 1.0e9
                        for p3 in fr.keys():
                                var c3: int = int(count.get(int(p3), 0))
                                if c3 >= MAX_PER_PROV:
                                        continue
                                var s3: float = float(c3) * 10.0 - float(fr[p3])
                                if s3 < bsc:
                                        bsc = s3
                                        bp = int(p3)
                        if bp == -1:
                                break
                        var tpl: String = String(tpls[added % tpls.size()])
                        if not templates.has(tpl):
                                break
                        var cname: String = String(provs[bp]["name"])
                        var cv: Variant = provs[bp]["city"]
                        if cv != null:
                                cname = String(cv["name"])
                        var same: int = 0
                        for d in divisions.values():
                                if d.side == side and d.tpl == tpl and d.name.ends_with("(%s)" % cname):
                                        same += 1
                        create_division(side, tpl, bp, -1, [], cname, same + 1)
                        count[bp] = int(count.get(bp, 0)) + 1
                        total += 1
                        added += 1
        _fr_cache.clear()

# Hazirlik: oyuncu tarafinin hazir ordulari dagitilir (birlikler ordusuz kalir); oyuncu kendi kurar.
func begin_setup(side: int) -> void:
        _hist_armies = []
        for aid in armies.keys():
                var a: Dictionary = armies[aid]
                if int(a["side"]) != side:
                        continue
                var ids: Array = []
                for u in army_units(int(aid)):
                        ids.append(u.id)
                        u.army = -1
                _hist_armies.append({"name": String(a["name"]), "general": int(a["general"]), "ids": ids})
                armies.erase(aid)

func cmd_restore_historic_armies(side: int) -> int:
        var n: int = 0
        for h in _hist_armies:
                var ids: Array = []
                for id in h["ids"]:
                        if divisions.has(id) and divisions[id].alive and divisions[id].side == side and divisions[id].army == -1:
                                ids.append(id)
                if ids.is_empty():
                        continue
                var aid: int = next_army_id
                next_army_id += 1
                var gen: int = int(h["general"])
                var gen_taken: bool = false
                for a2 in armies.values():
                        if int(a2["general"]) == gen:
                                gen_taken = true
                armies[aid] = _new_army(aid, String(h["name"]), side, -1 if gen_taken else gen)
                for id2 in ids:
                        divisions[id2].army = aid
                n += 1
        _hist_armies = []
        return n

# Hizli kurulum: ordusuz birlikleri cephe boyunca ~10'luk ordulara ayirir (yalnizca ordu kurar).
func cmd_quick_setup(side: int) -> String:
        var fr: Dictionary = frontier_dict(side)
        if fr.is_empty():
                return "Cephe hattı yok."
        var comps: Array = _components(fr)
        comps.sort_custom(func(x, y): return x.size() > y.size())
        var chain: Array = []
        for c in comps:
                chain.append_array(_front_chain(c))
        var free: Array = []
        for u in divisions.values():
                if u.side == side and u.alive and not u.embarked and u.army == -1:
                        free.append(u)
        if free.is_empty():
                return "Ordusuz birlik yok."
        var idx_of: Dictionary = {}
        for u2 in free:
                var bi: int = 0
                var bd: float = 1.0e9
                for i in range(chain.size()):
                        var d: float = (provs[chain[i]]["label"] - provs[u2.prov]["label"]).length()
                        if d < bd:
                                bd = d
                                bi = i
                idx_of[u2.id] = bi
        free.sort_custom(func(x, y): return int(idx_of[x.id]) < int(idx_of[y.id]))
        var per: int = 10
        var na: int = int(ceil(float(free.size()) / float(per)))
        var base: int = int(ceil(float(free.size()) / float(na)))
        var made: int = 0
        var k: int = 0
        while k < free.size():
                var aid: int = next_army_id
                next_army_id += 1
                made += 1
                armies[aid] = _new_army(aid, "%d. Ordu" % made, side, -1)
                for j in range(k, min(k + base, free.size())):
                        free[j].army = aid
                k += base
        var lines_made: int = DefenseScript.ai_plan(self, side)
        return "%d ordu kuruldu, %d savunma hattı çizildi." % [made, lines_made]

# Ordu birlestirme: diger ordulardaki tum birlikler hedef orduya gecer, diger ordular kaldirilir.
func cmd_merge_armies(target: int, others: Array) -> String:
        if not armies.has(target):
                return "Hedef ordu yok."
        var side: int = int(armies[target]["side"])
        var moved: int = 0
        for oa in others:
                var aid: int = int(oa)
                if aid == target or not armies.has(aid) or int(armies[aid]["side"]) != side or army_nation(aid) != army_nation(target):
                        continue
                for u in army_units(aid):
                        u.army = target
                        moved += 1
                armies.erase(aid)
        return "%d birlik %s ordusuna katıldı." % [moved, String(armies[target]["name"])]

# ================================================================== URETIM / HAVA / EKIPMAN / STRATEJIK YZ (v0.11)
# HOI4 mantigi: askeri fabrikalar URETIM HATLARINA atanir; hat verimi zamanla artar, fabrika eklemek/degistirmek
# verimi dusurur. Ekipman: piyade, topcu, zirhli (kara) + avci, yakin destek, bombardiman (hava).
# Hava: kanatlar bir USSE (hava alani) bagli, bir BOLGEYE (eyalet) gorev yapar. Gorevler: hava ustunlugu,
# yakin hava destegi, bombardiman (fabrika / altyapi). Hava ustunlugu +-%20'ye kadar kara savasina yansir.
const EQ_TYPES := ["inf", "art", "tank", "fighter", "cas", "bomber"]
const EQ_NAMES := {"inf": "Piyade Teçhizatı", "art": "Topçu", "tank": "Zırhlı", "fighter": "Avcı", "cas": "Yakın Destek", "bomber": "Bombardıman"}
const EQ_RATE := {"inf": 0.5, "art": 0.10, "tank": 0.04, "fighter": 0.10, "cas": 0.08, "bomber": 0.06}
const EFF_START := 0.25
const AIR_TYPES := ["fighter", "cas", "bomber"]
const WING_SIZE := 12
const AIRF_CAP := 24
const AIR_RANGE := {"fighter": 1100.0, "cas": 900.0, "bomber": 1600.0}
const MISSION_NAMES := {"rest": "Dinlenme", "sup": "Hava Üstünlüğü", "cas": "Yakın Hava Desteği", "bomb_ind": "Bombardıman: Fabrikalar", "bomb_inf": "Bombardıman: Altyapı"}
const TYPE_MISSIONS := {"fighter": ["rest", "sup"], "cas": ["rest", "cas"], "bomber": ["rest", "cas", "bomb_ind", "bomb_inf"]}

var prod: Dictionary = {}          # taraf -> {tur: {"f": fabrika, "eff": verim}}
var eq_stock: Dictionary = {}      # taraf -> {art, tank, fighter, cas, bomber}; piyade = sides[taraf]["equipment"]
var air_wings: Dictionary = {}     # id -> kanat
var next_wing_id: int = 1
var air_sup: Dictionary = {}       # eyalet -> {taraf: ustunluk payi}
var air_cas: Dictionary = {}       # eyalet -> {taraf: etkin yakin destek}
var art_ready: Dictionary = {1: 1.0, 2: 1.0}
var tank_ready: Dictionary = {1: 1.0, 2: 1.0}
var ai_campaign: Dictionary = {}
var ai_focus: Dictionary = {}
var ai_counter: Dictionary = {}   # v0.19: savunan YZ karsi taarruz iznini aldi mi (taraf -> bool)
var _air_loss_day: Dictionary = {1: 0, 2: 0}

func _init_production() -> void:
        for side in [REP, NAC]:
                var lines: Dictionary = {}
                for t in EQ_TYPES:
                        lines[t] = {"f": 0, "eff": 1.0 if t == "inf" else EFF_START}
                lines["inf"]["f"] = int(side_totals(side)["mil"])
                prod[side] = lines
                if side == REP:
                        eq_stock[side] = {"art": 24.0, "tank": 6.0, "fighter": 22.0, "cas": 8.0, "bomber": 10.0}
                else:
                        eq_stock[side] = {"art": 18.0, "tank": 3.0, "fighter": 8.0, "cas": 3.0, "bomber": 7.0}
                var eqm: Dictionary = meta.get("eq_start", {})
                if eqm.has(SIDE_KEYS[side]):
                        for ek in eqm[SIDE_KEYS[side]].keys():
                                eq_stock[side][ek] = float(eqm[SIDE_KEYS[side]][ek])
        for sid in states.keys():
                var st: Dictionary = states[sid]
                var mr: int = 0
                for p in st.get("provinces", []):
                        var c: Variant = provs[int(p)]["city"]
                        if c != null:
                                mr = max(mr, int(c["rank"]))
                st["airf"] = 2 if mr >= 2 else (1 if mr >= 1 else 0)
                st["bomb_ind"] = 0.0
                st["bomb_inf"] = 0.0
        _refresh_air_count()

# ------------------------------------------------------------------ uretim
func prod_avail(side: int) -> int:
        return int(side_totals(side)["mil"])

func prod_assigned(side: int) -> int:
        var n: int = 0
        for t in EQ_TYPES:
                n += int(prod[side][t]["f"])
        return n

func stock_of(side: int, t: String) -> float:
        if t == "inf":
                return float(sides[side]["equipment"])
        return float(eq_stock[side].get(t, 0.0))

func ind_damage(side: int) -> float:
        var tot: float = 0.0
        var dmg: float = 0.0
        for sid in states.keys():
                var st: Dictionary = states[sid]
                if ctrl[int(st["center"])] != side:
                        continue
                var m: float = float(int(st["mil"]) + int(st["mil_b"]) + int(st["civ"]) + int(st["civ_b"])) + 0.5
                tot += m
                dmg += m * float(st.get("bomb_ind", 0.0))
        return dmg / max(tot, 1.0)

func _steel_mult(side: int) -> float:
        var t: Dictionary = side_totals(side)
        return 0.6 + 0.4 * min(1.0, float(t["steel"]) / 6.0)

# Gunluk uretim miktari (UI icin de kullanilir)
func prod_output(side: int, t: String) -> float:
        var ln: Dictionary = prod[side][t]
        var smod: float = _steel_mult(side) * side_equip_mod(side) * (1.0 - 0.6 * ind_damage(side))
        return float(int(ln["f"])) * float(EQ_RATE[t]) * float(ln["eff"]) * smod

func _production_daily(side: int, steel_mult: float) -> void:
        var over: int = prod_assigned(side) - prod_avail(side)
        if over > 0:
                for t0 in ["bomber", "cas", "fighter", "tank", "art", "inf"]:
                        var cut: int = min(over, int(prod[side][t0]["f"]))
                        prod[side][t0]["f"] = int(prod[side][t0]["f"]) - cut
                        over -= cut
                        if over <= 0:
                                break
        var smod: float = steel_mult * side_equip_mod(side) * (1.0 - 0.6 * ind_damage(side))
        for t in EQ_TYPES:
                var ln: Dictionary = prod[side][t]
                var f: int = int(ln["f"])
                if f > 0:
                        var out: float = float(f) * float(EQ_RATE[t]) * float(ln["eff"]) * smod
                        if t == "inf":
                                sides[side]["equipment"] = float(sides[side]["equipment"]) + out
                        else:
                                eq_stock[side][t] = float(eq_stock[side][t]) + out
                        ln["eff"] = min(1.0, float(ln["eff"]) + 0.004 / max(float(ln["eff"]), 0.1))
                else:
                        ln["eff"] = max(0.1, float(ln["eff"]) - 0.004)

func _prod_set_f(side: int, t: String, nf: int) -> void:
        var ln: Dictionary = prod[side][t]
        var f: int = int(ln["f"])
        if nf > f and f > 0:
                # yeni fabrikalar verimi dusurur (HOI4: hatta fabrika eklemek verim kaybettirir)
                ln["eff"] = (float(ln["eff"]) * float(f) + 0.1 * float(nf - f)) / float(nf)
        ln["f"] = nf

func cmd_prod_set(side: int, t: String, delta: int) -> String:
        if not prod.has(side) or not prod[side].has(t):
                return "Geçersiz hat"
        var f: int = int(prod[side][t]["f"])
        var nf: int = f + delta
        if nf < 0:
                nf = 0
        if nf == f:
                return ""
        if nf > f:
                var free: int = prod_avail(side) - prod_assigned(side)
                if free <= 0:
                        return "Boşta askeri fabrika yok (inşa et ya da başka hattan al)"
                nf = min(nf, f + free)
        _prod_set_f(side, t, nf)
        return ""

# ------------------------------------------------------------------ ekipman: topcu / zirh destegi ve tuketim
func equip_short_mult(side: int) -> float:
        return 0.9 + 0.1 * clampf(float(sides[side]["equipment"]) / 20.0, 0.0, 1.0)

func support_mult(side: int, atk: bool, terr: String) -> float:
        var ar: float = float(art_ready.get(side, 1.0))
        var tr: float = float(tank_ready.get(side, 1.0))
        var sh: float = equip_short_mult(side)
        if atk:
                var tk: float = tr if (terr == "plains" or terr == "desert" or terr == "hills") else tr * 0.3
                return sh * (1.0 + 0.15 * ar + 0.12 * tk)
        return sh * (1.0 + 0.08 * ar)

func _equipment_daily() -> void:
        for side in [REP, NAC]:
                var n: int = 0
                var fighting: int = 0
                for u in divisions.values():
                        if u.side == side and u.alive:
                                n += 1
                                if hour - u.last_fight < 24:
                                        fighting += 1
                var st: Dictionary = eq_stock[side]
                st["art"] = max(0.0, float(st["art"]) - 0.02 * float(fighting))
                st["tank"] = max(0.0, float(st["tank"]) - 0.012 * float(fighting))
                sides[side]["equipment"] = max(0.0, float(sides[side]["equipment"]) - 0.03 * float(fighting))
                art_ready[side] = clampf(float(st["art"]) / max(1.0, 0.3 * float(n)), 0.0, 1.0)
                tank_ready[side] = clampf(float(st["tank"]) / max(1.0, 0.08 * float(n)), 0.0, 1.0)

# ------------------------------------------------------------------ hava
func total_planes(side: int) -> int:
        var n: int = 0
        for w in air_wings.values():
                if int(w["side"]) == side:
                        n += int(w["planes"])
        for t in AIR_TYPES:
                n += int(floor(float(eq_stock.get(side, {}).get(t, 0.0))))
        return n

func _refresh_air_count() -> void:
        for side in [REP, NAC]:
                air[side] = int(total_planes(side) / WING_SIZE)

func _state_ctrl(sid: String) -> int:
        return int(ctrl[int(states[sid]["center"])])

func _capital_state(side: int) -> String:
        return String(provs[int(sides[side]["capital"])]["state"])

func airf_cap(sid: String) -> int:
        if not states.has(sid):
                return 0
        return int(states[sid].get("airf", 0)) * AIRF_CAP

func base_used(sid: String, side: int, skip: int = -1) -> int:
        var n: int = 0
        for w in air_wings.values():
                if int(w["side"]) == side and String(w["base"]) == sid and int(w["id"]) != skip:
                        n += int(w["planes"])
        return n

func state_dist(a: String, b: String) -> float:
        return (provs[int(states[a]["center"])]["label"] - provs[int(states[b]["center"])]["label"]).length()

func wing_in_range(t: String, base: String, region: String) -> bool:
        if not states.has(base) or not states.has(region):
                return false
        return state_dist(base, region) <= float(AIR_RANGE[t])

func best_base(side: int, need: int, near: String = "") -> String:
        var best: String = ""
        var bs: float = -1.0e9
        var capst: String = _capital_state(side)
        for sid in states.keys():
                if _state_ctrl(sid) != side:
                        continue
                var cap: int = airf_cap(sid)
                if cap <= 0:
                        continue
                var free: int = cap - base_used(sid, side)
                if free < need:
                        continue
                var sc: float = float(free)
                if sid == capst:
                        sc += 30.0
                if near != "":
                        sc -= state_dist(sid, near) * 0.05
                if sc > bs:
                        bs = sc
                        best = sid
        return best

func wing_name(w: Dictionary) -> String:
        return "%s #%d" % [String(EQ_NAMES[String(w["type"])]), int(w["id"])]

func cmd_wing_create(side: int, t: String) -> String:
        if not AIR_TYPES.has(t):
                return "Geçersiz uçak türü"
        var stock: float = float(eq_stock[side].get(t, 0.0))
        if stock < float(WING_SIZE):
                return "Yetersiz uçak (%d/%d). Üretim hattı kur." % [int(stock), WING_SIZE]
        var base: String = best_base(side, WING_SIZE, _capital_state(side))
        if base == "":
                return "Boş hava alanı kapasitesi yok: İnşa'dan Hava Alanı yap."
        eq_stock[side][t] = stock - float(WING_SIZE)
        var wid: int = next_wing_id
        next_wing_id += 1
        air_wings[wid] = {"id": wid, "side": side, "type": t, "planes": WING_SIZE, "base": base, "region": base, "mission": "rest", "exp": 0.0, "lost": 0}
        _refresh_air_count()
        return ""

func cmd_wing_mission(side: int, wid: int, mission: String) -> String:
        if not air_wings.has(wid) or int(air_wings[wid]["side"]) != side:
                return "Kanat yok"
        var w: Dictionary = air_wings[wid]
        if not TYPE_MISSIONS[String(w["type"])].has(mission):
                return "Bu uçak türü bu görevi yapamaz"
        if mission != "rest" and not wing_in_range(String(w["type"]), String(w["base"]), String(w["region"])):
                return "Bölge menzil dışında: önce yakın bir bölge ya da üs seç"
        w["mission"] = mission
        return ""

func cmd_wing_region(side: int, wid: int, sid: String) -> String:
        if not air_wings.has(wid) or int(air_wings[wid]["side"]) != side:
                return "Kanat yok"
        if not states.has(sid):
                return "Geçersiz bölge"
        var w: Dictionary = air_wings[wid]
        if not wing_in_range(String(w["type"]), String(w["base"]), sid):
                return "Menzil dışı (%s menzili ~%d)" % [String(EQ_NAMES[String(w["type"])]), int(AIR_RANGE[String(w["type"])])]
        w["region"] = sid
        return ""

func cmd_wing_base(side: int, wid: int, sid: String) -> String:
        if not air_wings.has(wid) or int(air_wings[wid]["side"]) != side:
                return "Kanat yok"
        if not states.has(sid) or _state_ctrl(sid) != side:
                return "Üs kendi bölgen olmalı"
        var w: Dictionary = air_wings[wid]
        if airf_cap(sid) - base_used(sid, side, wid) < int(w["planes"]):
                return "Bu bölgede hava alanı kapasitesi yetersiz"
        w["base"] = sid
        if not wing_in_range(String(w["type"]), sid, String(w["region"])):
                w["region"] = sid
                w["mission"] = "rest"
        return ""

func cmd_wing_disband(side: int, wid: int) -> void:
        if air_wings.has(wid) and int(air_wings[wid]["side"]) == side:
                var t: String = String(air_wings[wid]["type"])
                eq_stock[side][t] = float(eq_stock[side][t]) + float(int(air_wings[wid]["planes"]))
                air_wings.erase(wid)
                _refresh_air_count()

func _wing_loss(w: Dictionary, frac: float) -> void:
        var lost: int = int(floor(float(w["planes"]) * frac + rng.randf()))
        lost = min(lost, int(w["planes"]))
        if lost > 0:
                w["planes"] = int(w["planes"]) - lost
                w["lost"] = int(w.get("lost", 0)) + lost
                _air_loss_day[int(w["side"])] = int(_air_loss_day.get(int(w["side"]), 0)) + lost

# Hava ustunlugunun karaya etkisi (+-%20) ve yakin hava destegi (en fazla +%35)
func air_ground_mod(prov: int, side: int) -> float:
        var sid: String = String(provs[prov]["state"])
        var m: float = 1.0
        if air_sup.has(sid):
                var share: float = float(air_sup[sid].get(side, 0.5))
                m += clampf((share - 0.5) * 0.4, -0.2, 0.2)
        if air_cas.has(sid):
                m += min(0.35, 0.02 * float(air_cas[sid].get(side, 0.0)))
        return m

func air_share(sid: String, side: int) -> float:
        if air_sup.has(sid):
                return float(air_sup[sid].get(side, 0.5))
        return 0.5

func _air_daily() -> void:
        air_sup.clear()
        air_cas.clear()
        _air_loss_day = {1: 0, 2: 0}
        var bombed: Dictionary = {}
        # 1) ussu kaybedilen kanatlar baska ussa gecer ya da dagilir
        for wid in air_wings.keys():
                var w0: Dictionary = air_wings[wid]
                var b0: String = String(w0["base"])
                if not states.has(b0) or _state_ctrl(b0) != int(w0["side"]):
                        var nb: String = best_base(int(w0["side"]), int(w0["planes"]), "")
                        if nb == "":
                                say("Hava üssü kaybedildi: %s dağıldı!" % wing_name(w0), int(w0["side"]))
                                air_wings.erase(wid)
                        else:
                                w0["base"] = nb
                                w0["region"] = nb
                                w0["mission"] = "rest"
                                say("Hava üssü kaybedildi: %s yeni üse çekildi." % wing_name(w0), int(w0["side"]))
        # 2) takviye (stoktan)
        for w1 in air_wings.values():
                var s1: int = int(w1["side"])
                var t1: String = String(w1["type"])
                var need: int = WING_SIZE - int(w1["planes"])
                if need > 0:
                        var give: int = int(min(float(need), floor(float(eq_stock[s1].get(t1, 0.0)))))
                        if give > 0:
                                w1["planes"] = int(w1["planes"]) + give
                                eq_stock[s1][t1] = float(eq_stock[s1][t1]) - float(give)
        # 3) etkin guc (kapasite asimi, deneyim, hava durumu)
        var used_at: Dictionary = {}
        for w2 in air_wings.values():
                var k: String = "%d|%s" % [int(w2["side"]), String(w2["base"])]
                used_at[k] = int(used_at.get(k, 0)) + int(w2["planes"])
        var ef: Dictionary = {}
        var fighters: Dictionary = {}
        var tact: Array = []
        for w3 in air_wings.values():
                if String(w3["mission"]) == "rest":
                        continue
                var side3: int = int(w3["side"])
                var base3: String = String(w3["base"])
                var region3: String = String(w3["region"])
                if not states.has(region3):
                        continue
                var cap3: int = airf_cap(base3)
                var used3: int = int(used_at.get("%d|%s" % [side3, base3], 0))
                var over: float = 1.0 if used3 <= cap3 else float(cap3) / float(max(used3, 1))
                var wthr: String = weather_at(int(states[region3]["center"]))
                var bad: bool = wthr == "rain" or wthr == "snow" or wthr == "mud"
                var e: float = float(w3["planes"]) * over * (0.8 + 0.4 * float(w3["exp"]))
                w3["exp"] = min(1.0, float(w3["exp"]) + 0.01)
                if String(w3["type"]) == "fighter":
                        e *= 0.75 if bad else 1.0
                        if not fighters.has(region3):
                                fighters[region3] = {REP: 0.0, NAC: 0.0}
                        fighters[region3][side3] = float(fighters[region3][side3]) + e
                else:
                        e *= 0.4 if bad else 1.0
                        tact.append(w3)
                ef[int(w3["id"])] = e
        # 4) hava muharebesi (bolge bazli): ustunluk payi ve avci kayiplari
        for region in fighters.keys():
                var fa: float = float(fighters[region][REP])
                var fb: float = float(fighters[region][NAC])
                var share_r: float = (fa + 0.5) / (fa + fb + 1.0)
                air_sup[region] = {REP: share_r, NAC: 1.0 - share_r}
                if fa > 0.0 and fb > 0.0:
                        var la: float = min(0.18, 0.05 * sqrt(fb / fa))
                        var lb: float = min(0.18, 0.05 * sqrt(fa / fb))
                        for w4 in air_wings.values():
                                if String(w4["region"]) == region and String(w4["type"]) == "fighter" and String(w4["mission"]) == "sup":
                                        _wing_loss(w4, la if int(w4["side"]) == REP else lb)
        # 5) yakin destek / bombardiman: dusman avcilari tarafindan engellenir, uçaksavar kaybi
        for w5 in tact:
                var side5: int = int(w5["side"])
                var region5: String = String(w5["region"])
                var eside: int = other(side5)
                var share5: float = 0.5
                if air_sup.has(region5):
                        share5 = float(air_sup[region5][side5])
                var fe: float = 0.0
                if fighters.has(region5):
                        fe = float(fighters[region5][eside])
                _wing_loss(w5, min(0.12, 0.03 * fe / max(float(w5["planes"]), 1.0)) + 0.008)
                var e5: float = float(ef.get(int(w5["id"]), 0.0)) * (0.5 + share5)
                var m5: String = String(w5["mission"])
                if m5 == "cas":
                        var mult: float = 1.0 if String(w5["type"]) == "cas" else 0.6
                        if not air_cas.has(region5):
                                air_cas[region5] = {REP: 0.0, NAC: 0.0}
                        air_cas[region5][side5] = float(air_cas[region5][side5]) + e5 * mult
                elif m5 == "bomb_ind" or m5 == "bomb_inf":
                        if _state_ctrl(region5) != eside:
                                continue
                        var key: String = "bomb_ind" if m5 == "bomb_ind" else "bomb_inf"
                        var stb: Dictionary = states[region5]
                        stb[key] = min(1.0, float(stb.get(key, 0.0)) + e5 * 0.005)
                        bombed[region5 + key] = true
        # 6) onarim
        for sid in states.keys():
                var st: Dictionary = states[sid]
                if not bombed.has(String(sid) + "bomb_ind"):
                        st["bomb_ind"] = max(0.0, float(st.get("bomb_ind", 0.0)) - 0.03)
                if not bombed.has(String(sid) + "bomb_inf"):
                        st["bomb_inf"] = max(0.0, float(st.get("bomb_inf", 0.0)) - 0.04)
        for side in [REP, NAC]:
                if int(_air_loss_day.get(side, 0)) > 0:
                        say("Hava kayıpları: %d uçak." % int(_air_loss_day[side]), side)
        _refresh_air_count()
        colors_changed.emit()

# ------------------------------------------------------------------ yapay zeka: uretim, hava, stratejik kara plani
func _ai_production(side: int) -> void:
        var day: int = int(hour / 24)
        if day % 15 != 3 and prod_assigned(side) > prod_avail(side) - 1:
                return
        var avail: int = prod_avail(side)
        if avail <= 0:
                return
        var w: Dictionary = {"inf": 0.46, "art": 0.14, "tank": float(meta.get("ai_tank_w", 0.06)), "fighter": 0.14, "cas": 0.10, "bomber": 0.10}
        if float(art_ready.get(side, 1.0)) > 0.9:
                w["art"] = 0.05
        if float(tank_ready.get(side, 1.0)) > 0.9:
                w["tank"] = 0.02
        if float(sides[side]["equipment"]) > 80.0:
                w["inf"] = 0.25
        if float(sides[side]["equipment"]) < 12.0:
                w["inf"] = 0.7
        var ws: Array = []
        for t in EQ_TYPES:
                ws.append(w[t])
        var alloc: Array = _split_lengths(avail, ws)
        for i in range(EQ_TYPES.size()):
                var tt: String = String(EQ_TYPES[i])
                if int(prod[side][tt]["f"]) != int(alloc[i]):
                        _prod_set_f(side, tt, int(alloc[i]))

func _ai_focus_state(side: int) -> String:
        if ai_focus.has(side) and states.has(String(ai_focus[side])):
                return String(ai_focus[side])
        var fr: Dictionary = frontier_dict(side)
        var bp: int = -1
        var bt: float = -1.0
        for p in fr.keys():
                if float(fr[p]) > bt:
                        bt = float(fr[p])
                        bp = int(p)
        if bp == -1:
                return ""
        return String(provs[bp]["state"])

func _ai_bomb_target(side: int, base: String) -> String:
        var best: String = ""
        var bs: float = 0.0
        for sid in states.keys():
                if _state_ctrl(sid) != other(side):
                        continue
                if not wing_in_range("bomber", base, sid):
                        continue
                var st: Dictionary = states[sid]
                var sc: float = float(int(st["mil"]) + int(st["mil_b"])) * (1.0 - float(st.get("bomb_ind", 0.0))) * 2.0 + float(int(st["civ"]) + int(st["civ_b"])) * 0.4
                if sc > bs:
                        bs = sc
                        best = String(sid)
        return best

func _ai_air(side: int) -> void:
        var day: int = int(hour / 24)
        var limits: Dictionary = {"fighter": 4, "cas": 3, "bomber": 3}
        for t in AIR_TYPES:
                var cnt: int = 0
                for w in air_wings.values():
                        if int(w["side"]) == side and String(w["type"]) == t:
                                cnt += 1
                if cnt < int(limits[t]) and float(eq_stock[side].get(t, 0.0)) >= float(WING_SIZE):
                        cmd_wing_create(side, t)
        if day % 3 != 0:
                return
        var focus: String = _ai_focus_state(side)
        for w2 in air_wings.values():
                if int(w2["side"]) != side:
                        continue
                var t2: String = String(w2["type"])
                var base: String = String(w2["base"])
                if t2 == "fighter":
                        w2["region"] = focus if (focus != "" and wing_in_range(t2, base, focus)) else base
                        w2["mission"] = "sup"
                elif t2 == "cas":
                        if focus != "" and wing_in_range(t2, base, focus):
                                w2["region"] = focus
                                w2["mission"] = "cas"
                        else:
                                w2["mission"] = "rest"
                else:
                        var tgt: String = _ai_bomb_target(side, base)
                        if tgt != "":
                                w2["region"] = tgt
                                w2["mission"] = "bomb_ind"
                        elif focus != "" and wing_in_range(t2, base, focus):
                                w2["region"] = focus
                                w2["mission"] = "cas"
                        else:
                                w2["mission"] = "rest"


# Yapay zeka: en tehdit altindaki eyalette tahkimat
func _ai_fort_state(side: int) -> String:
        var fr: Dictionary = frontier_dict(side)
        var sc: Dictionary = {}
        for p in fr.keys():
                var sid: String = String(provs[int(p)]["state"])
                if sid == "" or not states.has(sid) or _state_ctrl(sid) != side:
                        continue
                sc[sid] = float(sc.get(sid, 0.0)) + float(fr[p])
        var best: String = ""
        var bv: float = 0.0
        for k in sc.keys():
                if float(sc[k]) > bv and int(states[k]["fort"]) < 2:
                        bv = float(sc[k])
                        best = String(k)
        return best


func cmd_join_army(aid: int, unit_ids: Array) -> int:
        if not armies.has(aid):
                return 0
        var side: int = int(armies[aid]["side"])
        var n: int = 0
        for id in unit_ids:
                if not divisions.has(id):
                        continue
                var u: Division = divisions[id]
                if u.side != side or u.army == aid or u.nation != army_nation(aid):
                        continue
                u.army = aid
                n += 1
        _inherit_plan(aid)
        _cleanup_armies()
        if n > 0:
                jcmd(side, "ordu %d'ye %d birlik eklendi" % [aid, n])
        return n


# ------------------------------------------------------------------ kusatma (pocket) tespiti
# Her birligin kendi baskentine veya bir limana kesintisiz KARA yolu (BFS) var mi? Yoksa pocketed ve ikmali kesilir.
func _ports_of(side: int) -> Array:
        if _port_set.is_empty():
                for l in sea_links:
                        _port_set[int(l["a"])] = true
                        _port_set[int(l["b"])] = true
        var out: Array = []
        for p in _port_set.keys():
                if ctrl[int(p)] == side and not provs[int(p)]["blocked"]:
                        out.append(int(p))
        return out

# v0.25: her tarafin topragi parcalara ayrilir. Baskent ya da liman iceren BUYUK parca baglidir.
# Kucuk parca (< siege_min_provs) baskenti icerse bile KUSATILMISTIR (eski hata: sarilmis baskent sonsuz ikmal
# aliyordu); limani varsa denizden sinirli ikmal alir.
func _compute_linked() -> void:
        var n: int = provs.size()
        var siege_min: int = int(bal.get("siege_min_provs", 12))
        for side in [REP, NAC]:
                var ok := PackedByteArray()
                ok.resize(n)
                var comp := PackedInt32Array()
                comp.resize(n)
                comp.fill(-1)
                var cap: int = int(sides[side]["capital"])
                var ports: Dictionary = {}
                for pt in _ports_of(side):
                        ports[int(pt)] = true
                var cid: int = 0
                var comps: Array = []   # [iller, baskent var, liman var, ilk bizim olan il sayisi]
                for start in range(1, n):
                        if comp[start] != -1 or ctrl[start] != side or provs[start]["blocked"]:
                                continue
                        if enemy_cut_present(start, side) and not friendly_present(start, side):
                                continue
                        var q: Array = [start]
                        comp[start] = cid
                        var head: int = 0
                        var has_cap: bool = false
                        var has_port: bool = false
                        while head < q.size():
                                var cur: int = q[head]
                                head += 1
                                if cur == cap:
                                        has_cap = true
                                if ports.has(cur):
                                        has_port = true
                                for nb in provs[cur]["neighbors"]:
                                        var ni: int = int(nb)
                                        if comp[ni] != -1 or provs[ni]["blocked"] or ctrl[ni] != side:
                                                continue
                                        if enemy_cut_present(ni, side) and not friendly_present(ni, side):
                                                continue
                                        comp[ni] = cid
                                        q.append(ni)
                        var home: int = 0
                        for hp0 in q:
                                if String(start_ctrl[int(hp0)]) == SIDE_KEYS[side]:
                                        home += 1
                        comps.append([q, has_cap, has_port, home])
                        cid += 1
                # v0.29: ana vatan (ilk topragin en buyuk parcasi) baskent baska yerde olsa da ikmallidir
                var home_cid: int = -1
                var home_best: int = 0
                for k in range(comps.size()):
                        if int(comps[k][3]) > home_best:
                                home_best = int(comps[k][3])
                                home_cid = k
                var peace: bool = not has_real_combat()
                for k2 in range(comps.size()):
                        var C: Array = comps[k2]
                        var v: int = 0
                        if peace or (C[0].size() >= siege_min and (C[1] or C[2] or k2 == home_cid)):
                                v = 1
                        elif C[2]:
                                v = 2
                        for pp in C[0]:
                                ok[int(pp)] = v
                _home_comp[side - 1] = home_cid
                _linked[side - 1] = ok
                _comp[side - 1] = comp

func is_linked(side: int, p: int) -> bool:
        if side != REP and side != NAC:
                return true
        var arr: PackedByteArray = _linked[side - 1]
        if arr.size() <= p:
                return true
        return arr[p] != 0

# v0.25: karadan sarilmis mi (liman cebi dahil)
func is_encircled(side: int, p: int) -> bool:
        if side != REP and side != NAC:
                return false
        var arr: PackedByteArray = _linked[side - 1]
        return arr.size() > p and arr[p] != 1


func _check_pockets() -> void:
        _compute_linked()
        _apply_supply_to_units(false)
        # v0.48: 6 saatlik cep kontrolu paleti yalniz cep durumu DEGISMisse tazeler; gunde 4-5
        # gereksiz 4946-illik palet yeniden yapimini (her biri onlarca ms) engeller.
        var psig: int = 0
        for u in divisions.values():
                if u.alive and u.pocketed:
                        psig += 1
        for s2 in [REP, NAC]:
                if not is_linked(s2, int(sides[s2]["capital"])):
                        psig += 100
        if psig != _pocket_sig:
                _pocket_sig = psig
                _palette_dirty = true
        colors_changed.emit()

var _pocket_sig: int = -1

# consume = true: gunluk cagri (yerel stok tuketimi/dolumu); false: sadece kusatma bayragi ve ikmal orani guncellenir
func _apply_supply_to_units(consume: bool = true) -> void:
        var newly: Dictionary = {}
        var comp_dem: Dictionary = {}   # v0.25: liman cebindeki toplam talep (taraf*100000 + parca)
        for u0 in divisions.values():
                if u0.alive and (u0.side == REP or u0.side == NAC) and _comp[u0.side - 1].size() > u0.prov:
                        var ck: int = u0.side * 100000 + _comp[u0.side - 1][u0.prov]
                        comp_dem[ck] = float(comp_dem.get(ck, 0.0)) + u0.sup_use
        for p in range(1, provs.size()):
                if prov_units[p].is_empty():
                        continue
                for side in [REP, NAC]:
                        var list: Array = units_of_side_in(p, side)
                        if list.is_empty():
                                continue
                        var demand: float = 0.0
                        for u in list:
                                demand += u.sup_use
                        var lvl: float = supply_level(side, p)
                        # kara yolu kesintisi POCKET_GRACE saat surmedikce kusatma sayilmaz (gecici bosluk/yuruyen dusman)
                        var key: int = side * 100000 + p
                        var cut: bool = false
                        if not is_linked(side, p):
                                if not _cut_since.has(key):
                                        _cut_since[key] = hour
                                cut = hour - int(_cut_since[key]) >= int(bal.get("pocket_grace", POCKET_GRACE))
                        else:
                                _cut_since.erase(key)
                        var ratio: float = clamp(lvl * float(bal["supply_capacity"]) / max(demand, 0.001), 0.0, 1.0)
                        # v0.33: tampon "cut" hesabindan bagimsiz (yeni alinan ilde sahte "kusatildi" uyarisi cikiyordu)
                        var grace: int = int(bal.get("capt_supply_hours", 96))
                        var in_grace: bool = hour - int(capt_at.get(side * 100000 + p, -1000000)) < grace
                        if cut:
                                # HOI4: zapt edilen toprakta yerel ikmal tamponu — kirilim takip edilebilir olsun.
                                ratio = 0.0 if not in_grace else max(0.35, ratio)
                        elif in_grace:
                                ratio = max(0.35, ratio)
                        # v0.25: liman cebi -- denizden sinirli ikmal, birlik yigildikca kisi basi duser
                        var port_pocket: bool = _linked[side - 1].size() > p and _linked[side - 1][p] == 2
                        if port_pocket:
                                var dem: float = float(comp_dem.get(side * 100000 + _comp[side - 1][p], demand))
                                ratio = clampf(float(bal.get("port_pocket_supply", 20.0)) / maxf(dem, 0.001), 0.0, 0.75)
                        var pocket: bool = false if in_grace else (ratio < 0.3 if port_pocket else ((ratio <= 0.001) or lvl <= 0.001))
                        var sid: String = provs[p]["state"]
                        var is_center: bool = sid != "" and states.has(sid) and int(states[sid]["center"]) == p
                        if pocket:
                                if is_center:
                                        var stk: float = float(states[sid]["stock"][str(side)])
                                        if stk > 0.0:
                                                ratio = float(bal.get("stock_supply", 0.35))   # v0.25: stok ayakta tutar, toparlamaz
                                                if consume:
                                                        states[sid]["stock"][str(side)] = max(0.0, stk - float(list.size()) * 0.5)
                        elif not cut and lvl > 0.3 and consume and is_center:
                                states[sid]["stock"][str(side)] = min(float(bal["local_stock_days"]), float(states[sid]["stock"][str(side)]) + 2.0)
                        for u2 in list:
                                u2.supply = ratio
                                var was: bool = u2.pocketed
                                u2.pocketed = pocket and ratio < 0.5 and has_real_combat()
                                if u2.pocketed and not was:
                                        if not newly.has(side):
                                                newly[side] = {"n": 0, "prov": p, "name": u2.name}
                                        newly[side]["n"] += 1
        for sd in newly.keys():
                var nn: int = int(newly[sd]["n"])
                say("%d birlik kuşatıldı (%s çevresi), ikmal kesildi." % [nn, provs[int(newly[sd]["prov"])]["name"]], int(sd))
                if hour - int(_pocket_alert_hour.get(sd, -1000)) >= POCKET_ALERT_GAP:
                        _pocket_alert_hour[sd] = hour
                        alert.emit("pocket", "%d birlik kuşatıldı! (%s çevresi)" % [nn, provs[int(newly[sd]["prov"])]["name"]], int(newly[sd]["prov"]), int(sd))

func state_used_slots(sid: String, side: int) -> int:
        var st: Dictionary = states[sid]
        var used: int = int(st["civ_b"]) + int(st["mil_b"])   # slots = yeni fabrika icin bos yer
        for q in sides[side]["queue"]:
                if q["state"] == sid and (q["kind"] == "civ" or q["kind"] == "mil"):
                        used += 1
        return used

func can_build(side: int, sid: String, kind: String) -> String:
        if not states.has(sid):
                return "Geçersiz eyalet"
        var st: Dictionary = states[sid]
        if ctrl[int(st["center"])] != side:
                return "Eyalet merkezi sizin kontrolünüzde değil"
        var queued: int = 0
        for q in sides[side]["queue"]:
                if q["state"] == sid and q["kind"] == kind:
                        queued += 1
        if kind == "civ" or kind == "mil":
                if state_used_slots(sid, side) >= int(st["slots"]):
                        return "Boş slot yok"
        elif kind == "infra":
                if int(st["infra_b"]) + queued >= 3:
                        return "Altyapı üst sınırda"
        elif kind == "fort":
                if int(st["fort"]) + queued >= 3:
                        return "Tahkimat üst sınırda"
        elif kind == "air":
                if int(st["airf"]) + queued >= 3:
                        return "Hava alanı üst sınırda"
        return ""

func cmd_queue_build(side: int, sid: String, kind: String) -> String:
        var err: String = can_build(side, sid, kind)
        if err != "":
                return err
        sides[side]["queue"].append({"state": sid, "kind": kind, "progress": 0.0, "cost": float(bal["build_cost"][kind])})
        return ""

func cmd_cancel_build(side: int, index: int) -> void:
        var q: Array = sides[side]["queue"]
        if index >= 0 and index < q.size():
                q.remove_at(index)

func train_eq_type(tpl: String) -> String:
        return String(templates[tpl].get("eqt", "inf"))

func cmd_queue_train(side: int, tpl: String) -> String:
        if not sides[side]["trainable"].has(tpl):
                return "Bu birlik eğitilebilir değil"
        var limit: int = int(meta.get("train_cap", {}).get(SIDE_KEYS[side], 0))
        if limit > 0 and int(trained_total.get(side, 0)) >= limit:
                return "Bu senaryoda en çok %d yeni birlik eğitilebilir" % limit
        var cost: float = float(templates[tpl]["cost"])
        var eqt: String = train_eq_type(tpl)
        var have: float = float(sides[side]["equipment"]) if eqt == "inf" else float(eq_stock[side].get(eqt, 0.0))
        if have < cost:
                return "Yetersiz teçhizat" if eqt == "inf" else "Yetersiz zırh teçhizatı (Üretim: Zırh hattına fabrika ver)"
        var man_cost: float = float(templates[tpl].get("man", cost * 2.5))
        if float(manpower.get(side, 0.0)) < man_cost:
                return "Yetersiz insan gücü (seferberlik gerekli)"
        if eqt == "inf":
                sides[side]["equipment"] -= cost
        else:
                eq_stock[side][eqt] = float(eq_stock[side][eqt]) - cost
        manpower[side] = float(manpower[side]) - man_cost
        trained_total[side] = int(trained_total.get(side, 0)) + 1
        sides[side]["train"].append({"tpl": tpl, "days": float(templates[tpl].get("days", bal["train_days"]))})
        jcmd(side, "egitim basladi: %s" % String(templates[tpl]["name"]))
        return ""

# v0.50 (fork): siradaki egitimi iptal et — kilitli teçhizat ve insan gücü geri iade edilir
func cmd_cancel_train(side: int, index: int) -> void:
        var trq: Array = sides[side]["train"]
        if index < 0 or index >= trq.size():
                return
        var it: Dictionary = trq[index]
        var tpl: String = String(it["tpl"])
        if templates.has(tpl):
                var cost: float = float(templates[tpl]["cost"])
                var eqt: String = train_eq_type(tpl)
                if eqt == "inf":
                        sides[side]["equipment"] = float(sides[side]["equipment"]) + cost
                else:
                        eq_stock[side][eqt] = float(eq_stock[side].get(eqt, 0.0)) + cost
                var man_cost: float = float(templates[tpl].get("man", cost * 2.5))
                manpower[side] = float(manpower.get(side, 0.0)) + man_cost
                trained_total[side] = max(0, int(trained_total.get(side, 0)) - 1)
        trq.remove_at(index)
        jcmd(side, "egitim iptal: %s (kaynaklar iade)" % String(templates.get(tpl, {}).get("name", tpl)))

# ------------------------------------------------------------------ ana dongu
func step_hour() -> void:
        if game_over:
                return
        if jprev.is_empty():
                jprev = ctrl.duplicate()
                JournalScript.snapshot(self, true)
        hour += 1
        _move_units()
        _process_transits()
        _resolve_battles()
        _update_control()
        if game_over:
                return
        if hour % 4 == 0:
                JournalScript.scan(self)
        if hour % 6 == 1:
                DefenseScript.tick(self)
        if hour % 3 == 2:
                OffenseScript.tick(self)
                OffenseScript.pocket_tick(self)   # v0.25
        if hour % 6 == 3:
                _check_pockets()
        if hour % 24 == 0:
                _daily()
                if game_over:
                        return
        if start_unix + hour * 3600 >= end_unix:
                game_over = true
                if winner == 0:
                        # sure sonu: bolge + sehir puani; fark %12'den azsa beraberlik
                        var sr: float = _score(REP)
                        var sn: float = _score(NAC)
                        if abs(sr - sn) / max(max(sr, sn), 1.0) >= 0.12:
                                winner = REP if sr > sn else NAC
                say("Savaş sona erdi: %s." % meta_str("end_text", "1 Nisan 1939"), 0)
                _emit_ended()

func _enter(u: Division, t: int) -> void:
        if not u.alive:
                return
        prov_units[u.prov].erase(u.id)
        u.prov = t
        prov_units[t].append(u.id)
        if u.path.size() > 0 and int(u.path[0]) == t:
                u.path.pop_front()
        u.progress = 0.0
        u.attack_target = -1
        u.entrench = 0.0

func _move_units() -> void:
        for u in divisions.values():
                if not u.alive or u.embarked:
                        continue
                if u.attack_target != -1 and (u.org <= 0.0 or u.moral <= 0.0):
                        u.attack_target = -1
                if u.path.is_empty():
                        continue
                if u.attack_target != -1:
                        continue
                var nxt: int = int(u.path[0])
                if provs[nxt]["blocked"]:
                        continue   # v0.16: tarafsız toprağa girilmez; savaş açılınca yol kendiliğinden açılır
                var cost: float = move_cost(u, u.prov, nxt)
                u.progress += 1.0
                u.entrench = 0.0
                if u.progress >= cost:
                        if enemy_present(nxt, u.side):
                                u.attack_target = nxt
                        else:
                                _enter(u, nxt)

func _kill(u: Division, reason: String) -> void:
        if not u.alive:
                return
        u.alive = false
        while prov_units[u.prov].has(u.id):
                prov_units[u.prov].erase(u.id)
        divisions.erase(u.id)
        say("%s imha oldu (%s)." % [u.name, reason], u.side)

# v0.29: saldiri altindaki ile cekilmek iki il arasinda saatlik gidip gelmeye yol aciyordu (il hic dusmuyor,
# gunluk "geri cekildi" ile doluyordu)
func _under_attack(p: int, side: int) -> bool:
        for v in divisions.values():
                if v.alive and v.side != side and v.attack_target == p:
                        return true
        return false

func _retreat_dest(u: Division) -> int:
        var best: int = -1
        var bs: float = -1.0
        for nb in provs[u.prov]["neighbors"]:
                if provs[nb]["blocked"]:
                        continue
                if ctrl[nb] != u.side:
                        continue
                if enemy_present(nb, u.side) or _under_attack(nb, u.side):
                        continue
                var s: float = sup[u.side - 1][nb]
                if s > bs:
                        bs = s
                        best = nb
        return best

func _has_main_attack(list: Array, side: int) -> bool:
        for a in list:
                if a.side == side and a.support_target == -1:
                        return true
        return false

func _resolve_battles() -> void:
        battles_now.clear()
        battle_share.clear()
        battle_stats.clear()
        var by_target: Dictionary = {}
        for u in divisions.values():
                if u.alive and u.attack_target != -1:
                        if not by_target.has(u.attack_target):
                                by_target[u.attack_target] = []
                        by_target[u.attack_target].append(u)
        for u in divisions.values():
                if not u.alive or u.support_target == -1:
                        continue
                var st: int = u.support_target
                if u.attack_target != -1 or not u.path.is_empty() or u.org <= 0.0 or u.hp < u.hp_max * 0.10 or ctrl[st] == u.side \
                                or not provs[u.prov]["neighbors"].has(st) or not _has_main_attack(by_target.get(st, []), u.side):
                        u.support_target = -1
                else:
                        by_target[st].append(u)
        for t in by_target.keys():
                var atk_all: Array = by_target[t].filter(func(x): return x.alive and (x.attack_target == t or x.support_target == t))
                if atk_all.is_empty():
                        continue
                var side_a: int = atk_all[0].side
                var atk_list: Array = []
                for a in atk_all:
                        if a.side == side_a:
                                atk_list.append(a)
                        else:
                                a.attack_target = -1
                var defs: Array = []
                for id in prov_units[t]:
                        var d: Division = divisions[id]
                        if d.side != side_a:
                                defs.append(d)
                # v0.16 HOI4: muharebe genisligi savunucuya da uygulanir - en guclu
                # tugmeler savasir, fazlasi yedek kalir (hasar almaz).
                # v0.18 (G): savunucu genisligi denge anahtari def_width_mult
                # (batida 1.6 -> 8 atilgan karsisina en cok 13 savunucu; cok yigin
                # savunma taarruzu imkansizlastiriyor, HOI4'te boyle bir kat yok).
                defs.sort_custom(func(x, y): return x.df * unit_mod(x) > y.df * unit_mod(y))
                # v0.25 (HOI4): her ek saldiri yonu cephe genisligini %50 buyutur (en cok 3 yon)
                var dirs: Dictionary = {}
                for af in atk_list:
                        dirs[af.prov] = true
                var width: int = int(bal["width"]) + int(int(bal["width"]) / 2) * (clampi(dirs.size(), 1, 3) - 1)
                var width_defs: int = int(round(float(width) * float(bal.get("def_width_mult", 1.0))))
                var reserve_defs: Array = defs.slice(width_defs)
                defs = defs.slice(0, width_defs)
                if defs.is_empty():
                        for a in atk_list:
                                if a.support_target == t:
                                        a.support_target = -1
                                        continue
                                a.attack_target = -1
                                if a.prov != t:
                                        _enter(a, t)
                        continue
                battles_now[t] = side_a
                # v0.46.14: muharebe basladiysa savas gercekten baslamistir (YZ taarruzlari
                # cmd_move kullanmadigi icin bu bayrak eskiden hic set edilmiyordu ve
                # oyuncu karsi tarafa saldiramayi surduruyordu).
                war_started = true
                atk_list.sort_custom(func(x, y): return x.org > y.org)
                var active: Array = atk_list.slice(0, width)
                var tp: Dictionary = provs[t]
                var terr: String = tp["terrain"]
                var w: String = weather_at(t)
                var bunk: int = int(tp.get("bunk", 0))
                var A: float = 0.0
                var arm_n: int = 0
                var non_arm_n: int = 0
                for a in active:
                        var tatt: float = float(bal["terrain_att"].get(terr, 1.0))
                        var is_arm: bool = cls_of(a) == "arm"
                        if is_arm:
                                arm_n += 1
                                tatt = float(bal.get("terrain_att_arm", {}).get(terr, tatt))
                        else:
                                non_arm_n += 1
                        var p: float = a.atk * unit_mod(a) * tatt * float(bal["weather_att"].get(w, 1.0)) * (1.0 + gen_att(a) + plan_bonus(a))
                        p *= side_atk_mod(a.side) * air_ground_mod(t, a.side) * support_mult(a.side, true, terr)
                        if is_arm:
                                p *= 1.0 + 0.05 * float(techs[a.side].get("arm", 0))
                        if is_arm and bunk > 0:
                                p *= max(0.4, 1.0 - float(bal.get("arm_vs_bunker", 0.0)) * float(bunk))
                        if a.prov != t and provs[a.prov]["rivers"].has(t):
                                p *= float(bal["river_att"])
                        if a.routed:
                                p *= 0.0
                        A += p
                if arm_n > 0 and non_arm_n > 0:
                        A *= 1.0 + float(bal.get("combined_arms", 0.0))
                var arm_share: float = float(arm_n) / float(max(active.size(), 1))
                var D: float = 0.0
                for d in defs:
                        var pd: float = d.df * unit_mod(d) * (1.0 + gen_def(d))
                        pd *= side_def_mod(d.side) * air_ground_mod(t, d.side) * support_mult(d.side, false, terr)
                        pd *= 1.0 + d.entrench * float(bal.get("entrench_def", 0.5))
                        if cls_of(d) == "fort" and bunk > 0:
                                pd *= 1.0 + float(bal.get("fort_unit_bunker", 0.0)) * float(bunk)
                        if d.routed:
                                pd *= 0.25
                        D += pd
                var def_mult: float = float(bal["terrain_def"].get(terr, 1.0)) * fort_mult(t)
                var to_def: float = A / def_mult
                var to_att: float = D * float(bal["counter"])
                battle_share[t] = to_def / max(to_def + to_att, 0.001)
                # --- muharebe HUD verisi (v0.5)
                var river_on: bool = false
                var gen_a: float = 0.0
                var plan_a: float = 0.0
                var sup_a: float = 0.0
                var org_a: float = 0.0
                for a in active:
                        if a.prov != t and provs[a.prov]["rivers"].has(t):
                                river_on = true
                        gen_a += gen_att(a)
                        plan_a += plan_bonus(a)
                        sup_a += a.supply
                        org_a += a.org / max(a.org_max, 1.0)
                var dside: int = defs[0].side
                var gen_d: float = 0.0
                var sup_d: float = 0.0
                var org_d: float = 0.0
                var ent_d: float = 0.0
                for d in defs:
                        gen_d += gen_def(d)
                        sup_d += d.supply
                        org_d += d.org / max(d.org_max, 1.0)
                        ent_d += d.entrench
                var nn: int = max(active.size(), 1)
                var dn: int = max(defs.size(), 1)
                battle_stats[t] = {"a_side": side_a, "d_side": dside, "a_n": active.size(), "d_n": defs.size(),
                        "A": A, "D": D, "share": battle_share[t],
                        "a_wait": max(0, atk_list.size() - active.size()),
                        "a_org": org_a / nn, "d_org": org_d / dn,
                        "a_sup": sup_a / nn, "d_sup": sup_d / dn,
                        "mods": {"terr_a": float(bal["terrain_att"].get(terr, 1.0)), "terr_d": float(bal["terrain_def"].get(terr, 1.0)),
                                "weather": float(bal["weather_att"].get(w, 1.0)), "fort": fort_mult(t),
                                "river": (float(bal["river_att"]) if river_on else 1.0),
                                "air_a": air_ground_mod(t, side_a), "air_d": air_ground_mod(t, dside),
                                "sup_a": support_mult(side_a, true, terr), "sup_d": support_mult(dside, false, terr),
                                "ent": ent_d / dn * float(bal.get("entrench_def", 0.5)),
                                "gen_a": gen_a / nn, "gen_d": gen_d / dn, "plan": plan_a / nn,
                                "arm": arm_share, "comb": (float(bal.get("combined_arms", 0.0)) if (arm_n > 0 and non_arm_n > 0) else 0.0), "bunk": bunk}}
                battle_stats[t]["width"] = width
                battle_stats[t]["terr"] = terr
                battle_stats[t]["weather"] = w
                battle_stats[t]["a_units"] = _brief_units(active)
                battle_stats[t]["d_units"] = _brief_units(defs)
                var per_d: float = to_def / float(max(defs.size(), 1))
                var per_a: float = to_att / float(active.size())
                var brk: float = 1.0
                if arm_share > 0.0:
                        var open_t: float = 1.0 if (terr == "plains" or terr == "hills" or terr == "desert") else 0.3
                        brk = 1.0 + float(bal.get("overrun_org", 0.0)) * arm_share * open_t / (1.0 + 0.3 * float(bunk))
                for d in defs:
                        var r: float = rng.randf_range(0.75, 1.25)
                        var lo: float = per_d * float(bal["k_org"]) * r * brk
                        d.org = max(0.0, d.org - lo)
                        var hp_loss_d: float = per_d * float(bal["k_hp"]) * r * (1.25 if d.routed else 1.0)
                        d.hp -= hp_loss_d
                        d.moral = max(0.0, d.moral - lo * float(bal["k_moral"]))
                        d.last_fight = hour
                        d.entrench = max(0.0, d.entrench - 0.2)
                        # v0.46.8 gercek kayip sayimi (v0.46.14'le baglandi): 1 hp ~ 250 adam
                        war_casualties[dside] = float(war_casualties.get(dside, 0.0)) + hp_loss_d * 0.25
                for a in active:
                        var r2: float = rng.randf_range(0.75, 1.25)
                        var lo2: float = per_a * float(bal["k_org"]) * r2
                        a.org = max(0.0, a.org - lo2)
                        var hp_loss_a: float = per_a * float(bal["k_hp"]) * r2
                        a.hp -= hp_loss_a
                        a.moral = max(0.0, a.moral - lo2 * float(bal["k_moral"]))
                        a.last_fight = hour
                        a.entrench = 0.0
                        war_casualties[side_a] = float(war_casualties.get(side_a, 0.0)) + hp_loss_a * 0.25
                # sonuclar
                # v0.18 (HOI4): tumenler kuşatma disinda nadiren imha olur — kritik hasarli
                # (%10 hp alti) birlik org'u bitmeden de cekilir (yarali tirmanmaz, geri toparlanir).
                for d in defs:
                        if d.hp <= 0.0:
                                _kill(d, "yok edildi")
                        elif (d.org <= 0.0 or d.hp < d.hp_max * 0.10):
                                var dest: int = _retreat_dest(d)
                                # v0.25: cekilecek yeri ve ikmali olmayan birlik teslim olur (eskiden yalniz hp 0'da
                                # olurdu -> kalabalik cepler aylarca dusmuyordu)
                                if dest == -1:
                                        _kill(d, "teslim oldu" if d.supply < 0.5 else "geri çekilemedi")
                                else:
                                        prov_units[d.prov].erase(d.id)
                                        d.prov = dest
                                        prov_units[dest].append(d.id)
                                        d.path = []
                                        d.attack_target = -1
                                        d.support_target = -1
                                        d.moral = max(0.0, d.moral - 4.0)
                                        say("%s geri çekildi." % d.name, d.side)
                for a in active:
                        if not a.alive:
                                continue
                        if a.hp <= 0.0:
                                _kill(a, "saldırıda")
                        elif a.org <= 0.0 or a.hp < a.hp_max * 0.10:
                                # v0.18: yarali saldirgan da muharebeyi birakir (HOI4 attack breaks off)
                                a.attack_target = -1
                                a.support_target = -1
                                a.path = []
                                a.progress = 0.0
                var remaining: bool = enemy_present(t, side_a)
                if not remaining:
                        for a in active:
                                if a.alive and a.org > 0.0:
                                        if a.support_target == t:
                                                a.support_target = -1
                                                continue
                                        a.attack_target = -1
                                        if a.prov != t:
                                                _enter(a, t)
                        var pc: Variant = tp["city"]
                        if pc != null:
                                say("%s savunma hattı çöktü." % pc["name"], 0)

func _update_control() -> void:
        _fr_cache.clear()
        var changed: bool = false
        var caps: Array = []   # v0.22: [[il, taraf], ...] ele gecirilen iller (hat takibi icin)
        for p in range(1, provs.size()):
                if prov_units[p].is_empty():
                        continue
                var side: int = -1
                var mixed: bool = false
                for id in prov_units[p].duplicate():
                        if not divisions.has(id):
                                prov_units[p].erase(id)
                                continue
                        var u: Division = divisions[id]
                        if not u.alive:
                                prov_units[p].erase(id)
                                continue
                        if side == -1:
                                side = u.side
                        elif side != u.side:
                                mixed = true
                if mixed or side == -1:
                        continue
                if ctrl[p] != side and (ctrl[p] == REP or ctrl[p] == NAC) and not provs[p]["blocked"]:
                        var loser: int = ctrl[p]
                        ctrl[p] = side
                        changed = true
                        _palette_dirty = true   # v0.48: gercek ctrl degisimi -> palet yeniden yapilabilir
                        caps.append([p, side])   # v0.22
                        capt_at[side * 100000 + p] = hour
                        var c: Variant = provs[p]["city"]
                        if c != null:
                                say("%s ele geçirildi: %s" % [c["name"], sides[side]["name"]], 0)
                                var important: bool = int(c["rank"]) >= 1 or int(sides[loser]["capital"]) == p
                                if important:
                                        alert.emit("city", "%s kaybedildi! (%s ele geçirdi)" % [c["name"], sides[side]["name"]], p, loser)
        if changed:
                if not caps.is_empty():
                        DefenseScript.on_captures(self, caps)   # v0.22: hat ilerlemeyi izler
                        OffenseScript.on_captures(self, caps)   # v0.23: taarruz planinin kazanimlari
                colors_changed.emit()
                _check_victory()

# ------------------------------------------------------------------ ikmal
func _terr_supply_cost(p: int) -> float:
        var t: String = provs[p]["terrain"]
        if t == "mountain":
                return 1.6
        elif t == "hills":
                return 1.2
        elif t == "forest":
                return 1.15
        elif t == "marsh":
                return 1.4
        return 1.0

# Ikmal kesme gucu: bolgedeki dusman gucu esikten fazlaysa ikmal hatti kesilir.
# Geri cekilen tek tugme kalintisi koridoru kesmesin (HOI4'te ikmal aglari dayaniklidir).
func enemy_cut_present(p: int, side: int) -> bool:
        var s: float = 0.0
        for id in prov_units[p]:
                if not divisions.has(id):
                        continue
                var d: Division = divisions[id]
                if d.alive and d.side == other(side):
                        s += d.atk * unit_mod(d)
                        if s > 10.0:
                                return true
        return false

# v0.26: "step" = ile girmenin ikmal maliyeti (-1 = gecilemez). Taraf basina BIR kez hesaplanir; eskiden
# her ikmal merkezi ayni illeri yeniden sorguluyordu (gunluk takilmanin buyuk kismi). Sonuc ayni.
func _spread(step: PackedFloat64Array, src: int, power: float, range_: float, out: PackedFloat32Array) -> void:
        var n: int = provs.size()
        var dist := PackedFloat32Array()
        dist.resize(n)
        dist.fill(1.0e9)
        var done := PackedByteArray()
        done.resize(n)
        dist[src] = 0.0
        var open: Array = [[0.0, src]]
        while open.size() > 0:
                var cur: int = _hpop(open)[1]
                if done[cur] == 1:
                        continue
                done[cur] = 1
                var val: float = power * exp(-dist[cur] / range_)
                if val < 0.03:
                        continue
                if val > out[cur]:
                        out[cur] = val
                for nb in provs[cur]["neighbors"]:
                        if done[nb] == 1 or step[nb] < 0.0:
                                continue
                        var nd: float = dist[cur] + step[nb]
                        if nd < dist[nb]:
                                dist[nb] = nd
                                _hpush(open, nd, nb)

func _supply_steps(side: int) -> PackedFloat64Array:
        var n: int = provs.size()
        var step := PackedFloat64Array()
        step.resize(n)
        step.fill(-1.0)
        for p in range(1, n):
                if provs[p]["blocked"] or ctrl[p] != side:
                        continue
                if enemy_cut_present(p, side) and not friendly_present(p, side):
                        continue
                step[p] = _terr_supply_cost(p) / (0.4 + 0.2 * float(infra_eff(p)))
        return step

func _compute_supply() -> void:
        var n: int = provs.size()
        for side in [REP, NAC]:
                var step: PackedFloat64Array = _supply_steps(side)
                var arr: PackedFloat32Array = sup[side - 1]
                arr.fill(0.0)
                var logi: float = 1.15 if hour < int(logi_until.get(side, -1000)) else 1.0
                var cap: int = int(sides[side]["capital"])
                var cap_lvl := PackedFloat32Array()
                cap_lvl.resize(n)
                cap_lvl.fill(0.0)
                if ctrl[cap] == side:
                        _spread(step, cap, float(bal["hub_cap_power"]) * logi, float(bal["hub_cap_range"]), cap_lvl)
                for i in range(n):
                        if cap_lvl[i] > arr[i]:
                                arr[i] = cap_lvl[i]
                for sid in states.keys():
                        var st: Dictionary = states[sid]
                        var c: int = int(st["center"])
                        if ctrl[c] != side or c == cap:
                                continue
                        if provs.size() > 2000 and arr[c] > 0.5:
                                continue   # v0.46: buyuk haritada zaten ikmalli merkezden yayma atlanir
                        var connected: bool = cap_lvl[c] > 0.12
                        var power: float = (float(bal["hub_state_power"]) if connected else float(bal["hub_state_isolated"])) * logi
                        _spread(step, c, power, float(bal["hub_state_range"]), arr)
                sup[side - 1] = arr

func supply_level(side: int, p: int) -> float:
        if side != REP and side != NAC:
                return 0.0
        return sup[side - 1][p]

# ------------------------------------------------------------------ gunluk islemler
func _daily() -> void:
        sea_used.clear()
        _roll_weather()
        _compute_linked()
        _compute_supply()
        _apply_supply_to_units(true)
        _unit_daily()
        _equipment_daily()
        _air_daily()
        _economy_daily()
        _nation_daily()
        _diplo_daily()
        recompute_fog()
        _cleanup_armies()
        _check_events()
        _ai_daily()
        _check_victory()
        colors_changed.emit()
        JournalScript.daily(self)
        if int(hour / 24) % 7 == 0:
                autosave.emit()

func _roll_weather() -> void:
        var m: int = int(date_dict()["month"])
        var winter: bool = m == 12 or m == 1 or m == 2
        var summer: bool = m >= 6 and m <= 9
        for sid in states.keys():
                var cl: String = states[sid]["climate"]
                var prev: String = weather[sid]
                var r: float = rng.randf()
                var w: String = "clear"
                if cl == "atlantic":
                        var pr: float = 0.40 if winter else (0.12 if summer else 0.28)
                        if r < pr:
                                w = "rain"
                        elif winter and r > 0.94:
                                w = "snow"
                elif cl == "continental":
                        var pr2: float = 0.20 if winter else (0.05 if summer else 0.18)
                        if r < pr2:
                                w = "rain"
                        elif winter and r > 0.90:
                                w = "snow"
                        elif summer and r > 0.78:
                                w = "heat"
                else:
                        var pr3: float = 0.22 if winter else (0.03 if summer else 0.14)
                        if r < pr3:
                                w = "rain"
                        elif summer and r > 0.70:
                                w = "heat"
                if prev == "rain" and w == "clear" and rng.randf() < 0.4:
                        w = "mud"
                weather[sid] = w

func _unit_daily() -> void:
        for u in divisions.values():
                if not u.alive:
                        continue
                var resting: bool = (hour - u.last_fight) > 6 and u.path.is_empty() and u.attack_target == -1 and u.support_target == -1
                var s: float = u.supply
                if s <= 0.001:
                        u.org = max(0.0, u.org - float(bal["out_supply_org"]))
                        u.moral = max(0.0, u.moral - float(bal["out_supply_moral"]))
                elif s < 0.3:
                        var f: float = (0.3 - s) / 0.3
                        u.org = max(0.0, u.org - float(bal["low_supply_org"]) * f)
                        u.moral = max(0.0, u.moral - float(bal["low_supply_moral"]) * f)
                elif u.pocketed:
                        pass   # v0.25: kusatilan birlik toparlanmaz (stoktan yese bile)
                elif resting:
                        u.org = min(u.org_max, u.org + u.org_max * float(bal["org_regen_day"]) * s)
                        if s > 0.5:
                                u.moral = min(100.0, u.moral + float(bal["moral_regen_day"]) * s)
                        if s > 0.6 and u.hp < u.hp_max:
                                # v0.50 (fork): takviye bedeli tumenin kurulus maliyetiyle orantili —
                                # eskiden HP basina sabit ~2 adam harcaniyordu; buyuk/pahali tumenler
                                # simdi gercek kurulusuna gore insan gucu cekiyor (stok biterse yavas iyilesir).
                                var heal: float = minf(0.4, u.hp_max - u.hp)
                                var need: float = heal * float(templates.get(u.tpl, {}).get("man", 50.0)) / maxf(u.hp_max, 1.0)
                                var pool: float = minf(float(manpower.get(u.side, 0.0)), need)
                                manpower[u.side] = float(manpower[u.side]) - pool
                                u.hp = minf(u.hp_max, u.hp + (heal * pool / need if need > 0.0 else heal))
                else:
                        # savas/hareket halinde: kismini org toparlanir (HOI4). Surekli baski altindaki
                        # cephe birlikleri org-0 kilidine dusmesin.
                        u.org = min(u.org_max, u.org + u.org_max * float(bal["org_regen_day"]) * 0.3 * s)
                # siper (HOI4 entrenchment): hareketsiz ve savasmayan birlik konumlanir
                if u.attack_target != -1 or u.support_target != -1 or not u.path.is_empty() or (hour - u.last_fight) <= 10:
                        u.entrench = 0.0
                else:
                        u.entrench = min(1.0, u.entrench + 1.0 / max(float(bal.get("entrench_days", 6.0)), 1.0))
                if u.routed and u.org > 12.0:
                        u.routed = false

# ------------------------------------------------------------------ ekonomi
func side_totals(side: int) -> Dictionary:
        var civ: int = 0
        var mil: int = 0
        var steel: int = 0
        for sid in states.keys():
                var st: Dictionary = states[sid]
                if ctrl[int(st["center"])] == side:
                        civ += int(st["civ"]) + int(st["civ_b"])
                        mil += int(st["mil"]) + int(st["mil_b"])
                        steel += int(st["res"].get("steel", 0)) + int(st["res"].get("coal", 0))
        return {"civ": civ, "mil": mil, "steel": steel}

func _update_economy_totals() -> void:
        for side in [REP, NAC]:
                var t: Dictionary = side_totals(side)
                sides[side]["civ"] = t["civ"]
                sides[side]["mil"] = t["mil"]

func _economy_daily() -> void:
        for side in [REP, NAC]:
                var t: Dictionary = side_totals(side)
                sides[side]["civ"] = t["civ"]
                sides[side]["mil"] = t["mil"]
                var pts: float = float(t["civ"]) * 1.0 * (1.0 - 0.6 * ind_damage(side))
                var q: Array = sides[side]["queue"]
                var i: int = 0
                while i < q.size() and pts > 0.0:
                        var item: Dictionary = q[i]
                        var give: float = min(pts, float(bal["build_daily_cap"]), item["cost"] - item["progress"])
                        item["progress"] += give
                        pts -= give
                        if item["progress"] >= item["cost"] - 0.001:
                                _complete_build(side, item)
                                q.remove_at(i)
                        else:
                                i += 1
                var steel_mult: float = 0.6 + 0.4 * min(1.0, float(t["steel"]) / 6.0)
                _production_daily(side, steel_mult)
                var trq: Array = sides[side]["train"]
                var j: int = 0
                while j < trq.size():
                        trq[j]["days"] -= 1.0
                        if trq[j]["days"] <= 0.0:
                                var capital: int = int(sides[side]["capital"])
                                if ctrl[capital] != side:
                                        capital = _any_hub(side)
                                if capital > 0:
                                        var cname: String = "Rezerv"
                                        var cc: Variant = provs[capital]["city"]
                                        if cc != null:
                                                cname = cc["name"]
                                        var nn: int = 1 + count_units(side)
                                        create_division(side, trq[j]["tpl"], capital, -1, [], cname, nn)
                                        say("Yeni birlik eğitildi: %s" % templates[trq[j]["tpl"]]["name"], side)
                                trq.remove_at(j)
                        else:
                                j += 1

# ------------------------------------------------------------------ diplomasi (v0.13)
func _init_neutrals() -> void:
        neutrals = {}
        for nd in meta.get("neutrals", []):
                var tag: String = String(nd["tag"])
                var pl: Array = []
                for i in range(1, provs.size()):
                        if String(provs[i].get("country", "")) == tag:
                                pl.append(i)
                neutrals[tag] = {"name": String(nd["name"]), "state": "neutral", "provs": pl, "units": nd.get("units", []),
                        "ally": SIDE_KEYS.find(String(nd.get("ally", "REP"))), "army_name": String(nd.get("army_name", String(nd["name"]) + " Ordusu")),
                        "desc": String(nd.get("desc", ""))}

# v0.16: p ilinin tarafsız ülke etiketi (yoksa ""). Bloke iller yalnızca tarafsız
# ülke toprakları değildir (İsviçre/İtalya kenarı gibi geçilemez bölgeler de var).
func _neutral_owner(p: int) -> String:
        for tg in neutrals.keys():
                if neutrals[tg]["provs"].has(p):
                        return String(tg)
        return ""

func neutral_state(tag: String) -> String:
        if neutrals.has(tag):
                return String(neutrals[tag]["state"])
        return ""

func neutral_tags() -> Array:
        return neutrals.keys()

func aggressor_side() -> int:
        return SIDE_KEYS.find(String(meta.get("aggressor", "")))

func can_declare_war(side: int, tag: String) -> String:
        if not neutrals.has(tag):
                return "Geçersiz ülke"
        if String(neutrals[tag]["state"]) != "neutral":
                return "Zaten savaşta"
        if side != aggressor_side():
                return "Bu taraf savaş ilan edemez"
        var cost: float = float(meta.get("declare_cost", 15))
        if float(pp[side]) < cost:
                return "Yetersiz siyasi güç (%d SG gerekli)" % int(cost)
        return ""

func cmd_declare_war(side: int, tag: String) -> String:
        var err: String = can_declare_war(side, tag)
        if err != "":
                return err
        pp[side] = float(pp[side]) - float(meta.get("declare_cost", 15))
        jcmd(side, "savas ilan etti: %s" % tag)
        _declare_war(tag, side)
        return ""

# ------------------------------------------------------------------ Savas Paneli & Baris Konferansi (v0.46.8)
func war_overview_data() -> Dictionary:
        var s_provs: Dictionary = {1: 0, 2: 0}
        var s_divs: Dictionary = {1: 0, 2: 0}
        var s_fac: Dictionary = {1: 0, 2: 0}
        var s_start: Dictionary = {1: 0, 2: 0}
        for p in range(1, provs.size()):
                var sck: String = String(start_ctrl[p])
                if sck == "REP":
                        s_start[1] += 1
                elif sck == "NAC":
                        s_start[2] += 1
                var c: int = int(ctrl[p])
                if c == 1 or c == 2:
                        s_provs[c] += 1
        for u in divisions.values():
                if u.alive and (u.side == 1 or u.side == 2):
                        s_divs[u.side] += 1
        for sid in states.keys():
                var st: Dictionary = states[sid]
                var cp: int = int(st.get("center", 0))
                if cp > 0 and cp < ctrl.size():
                        var sd: int = int(ctrl[cp])
                        if sd == 1 or sd == 2:
                                s_fac[sd] += int(st.get("civ", 0)) + int(st.get("civ_b", 0)) + int(st.get("mil", 0)) + int(st.get("mil_b", 0))
        var surr: Dictionary = {1: 0, 2: 0}
        for sd2 in [1, 2]:
                var base: int = maxi(1, int(s_start[sd2]))
                var lost: int = maxi(0, base - int(s_provs[sd2]))
                surr[sd2] = clampi(int(round(float(lost) / float(base) * 100.0)), 0, 100)
        return {
                "active": has_real_combat(),
                "tension": world_tension,
                "provs": s_provs,
                "start_provs": s_start,
                "divs": s_divs,
                "facs": s_fac,
                "surrender": surr,
                "casualties": war_casualties,
                "countries": _war_countries_summary(),
        }

func _war_countries_summary() -> Array:
        var out: Array = []
        for tg in diplo.keys():
                if String(diplo[tg].get("status", "")) == "savaş" or bool(country_capitulated.get(tg, false)):
                        var cap_id: int = int(country_capitals.get(tg, 0))
                        var cap_nm: String = ""
                        if cap_id > 0 and cap_id < provs.size():
                                cap_nm = String(provs[cap_id]["city"]["name"]) if provs[cap_id].get("city") != null else String(provs[cap_id]["name"])
                        out.append({
                                "tag": tg,
                                "name": String(diplo[tg].get("name", tg)),
                                "capital": cap_nm,
                                "surrender": country_surrender_progress(tg),
                                "capitulated": bool(country_capitulated.get(tg, false)),
                                "war_score": int(country_war_score.get(tg, 0)),
                                "vp": int(country_vp_totals.get(tg, 0)),
                        })
        return out

func _city_vp(pid: int) -> int:
        if pid <= 0 or pid >= provs.size():
                return 0
        var c: Variant = provs[pid].get("city", null)
        if c == null:
                return 0
        if c.has("vp"):
                return int(c["vp"])
        var r: int = int(c.get("rank", 0))
        if r >= 3:
                return 20
        if r == 2:
                return 10
        if r == 1:
                return 5
        return 3

func _state_vp(sid: String) -> int:
        if not states.has(sid):
                return 0
        var tot: int = 0
        for pid in states[sid].get("provinces", []):
                tot += _city_vp(int(pid))
        return tot

func _init_country_war_state() -> void:
        country_capitals = {}
        country_cap_moves = {}
        country_vp_totals = {}
        country_capitulated = {}
        country_war_score = {}
        pending_peace_conf = false
        peace_context = {}
        var best_vp: Dictionary = {}
        for p in range(1, provs.size()):
                var cty: String = country_of_prov(p)
                if cty == "":
                        continue
                var vp: int = _city_vp(p)
                if vp > 0:
                        country_vp_totals[cty] = int(country_vp_totals.get(cty, 0)) + vp
                        if vp > int(best_vp.get(cty, -1)):
                                best_vp[cty] = vp
                                country_capitals[cty] = p
                elif not country_capitals.has(cty):
                        country_capitals[cty] = p
                if not country_cap_moves.has(cty):
                        country_cap_moves[cty] = 0
                if not country_capitulated.has(cty):
                        country_capitulated[cty] = false
                if not country_war_score.has(cty):
                        country_war_score[cty] = 0

func get_country_capital(cty: String) -> int:
        return int(country_capitals.get(cty, 0))

func country_surrender_progress(cty: String) -> int:
        # v0.46.15: ulkenin savasa girdigi taraf (diplo war_side) ayirt edilmeden her
        # REP/NAC kontrolu "isgal" sayiliyordu: Turkiye Irak'a savas acar acmaz Irak
        # illeri dusman tarafina geciyor ve ILAN GUNU %100 isgal/kapitulasyon olcuyordu.
        var war_side: int = int(diplo.get(cty, {}).get("war_side", -1))
        var cprovs: Array = country_provs.get(cty, [])   # v0.48: ulke->il indeksi (4946 taramasi yok)
        var tot_vp: int = int(country_vp_totals.get(cty, 0))
        if tot_vp > 0:
                var lost_vp: int = 0
                for p in cprovs:
                        var vp: int = _city_vp(int(p))
                        if vp <= 0:
                                continue
                        var c: int = int(ctrl[int(p)])
                        if c == REP or c == NAC:
                                var is_home: bool = (c == war_side) or (cty == SIDE_KEYS[c]) or (cty == player_country and c == player_side)
                                if not is_home:
                                        lost_vp += vp
                return clampi(int(round(float(lost_vp) / float(tot_vp) * 100.0)), 0, 100)
        var tot_p: int = 0
        var lost_p: int = 0
        for p2 in cprovs:
                tot_p += 1
                var c2: int = int(ctrl[p2])
                if c2 == REP or c2 == NAC:
                        var is_home2: bool = (c2 == war_side) or (cty == SIDE_KEYS[c2]) or (cty == player_country and c2 == player_side)
                        if not is_home2:
                                lost_p += 1
        if tot_p <= 0:
                return 0
        return clampi(int(round(float(lost_p) / float(tot_p) * 100.0)), 0, 100)

func _relocate_country_capital(cty: String) -> bool:
        var old: int = int(country_capitals.get(cty, 0))
        var best: int = -1
        var best_vp: int = -1
        for p in range(1, provs.size()):
                if p == old or country_of_prov(p) != cty or bool(provs[p].get("blocked", false)):
                        continue
                var c: int = int(ctrl[p])
                var is_held: bool = (c == OUT) or (c == POR) or (cty == SIDE_KEYS[c]) or (cty == player_country and c == player_side)
                if not is_held:
                        continue
                var vp: int = _city_vp(p)
                if vp > 0 and vp > best_vp:
                        best_vp = vp
                        best = p
        if best == -1:
                return false
        country_capitals[cty] = best
        var nm: String = String(diplo.get(cty, {}).get("name", cty))
        var city_nm: String = String(provs[best]["city"]["name"]) if provs[best].get("city") != null else String(provs[best]["name"])
        say("%s başkenti düştü! Hükümet %s şehrine taşındı." % [nm, city_nm], 0)
        alert.emit("capital", "%s başkenti düştü! Yeni başkent: %s" % [nm, city_nm], best, 0)
        return true

func peace_open_calc(ctx: Dictionary = {}) -> int:
        if not ctx.is_empty():
                peace_context = ctx.duplicate(true)
        var ov: Dictionary = war_overview_data()
        var my_s: int = maxi(1, int(peace_context.get("winner_side", player_side)))
        var en_s: int = other(my_s)
        var captured_vp: int = 0
        var captured_provs: int = 0
        var loser_tags: Array = peace_context.get("loser_tags", [])
        if not loser_tags.is_empty():
                # v0.46.15: ULKE savasi — puan yalniz bu savasta isgal edilen (maglub ulkenin)
                # illerden ve onlarin teslimiyetinden gelir; yoksa hic savasmayan taraflar
                # haritadaki isgalleri kendi puanina sayiyordu.
                for p in range(1, provs.size()):
                        if loser_tags.has(String(country_of_prov(p))) and int(ctrl[p]) == my_s:
                                captured_provs += 1
                                captured_vp += _city_vp(p)
                var loser_surr: int = 0
                for ltg in loser_tags:
                        loser_surr += country_surrender_progress(String(ltg))
                var score_c: int = 50 + captured_vp * 3 + captured_provs * 2 + loser_surr * 2
                for tg0 in country_capitulated.keys():
                        if loser_tags.has(tg0) and bool(country_capitulated[tg0]):
                                score_c += 100
                peace_score = score_c
                peace_demands = []
                return score_c
        for p in range(1, provs.size()):
                if int(ctrl[p]) == my_s and String(start_ctrl[p]) != SIDE_KEYS[my_s]:
                        captured_provs += 1
                        captured_vp += _city_vp(p)
        var cap_bonus: int = 0
        for tg in country_capitulated.keys():
                if bool(country_capitulated[tg]):
                        cap_bonus += 100
        var cas_bonus: int = int(int(ov["casualties"].get(en_s, 0)) / 2)
        var score: int = 50 + captured_vp * 3 + captured_provs * 2 + int(ov["surrender"][en_s]) * 2 + cap_bonus + cas_bonus
        peace_score = score
        peace_demands = []
        return score

func peace_state_cost(sid: String, dtype: String) -> int:
        if not states.has(sid):
                return 25
        var st: Dictionary = states[sid]
        var svp: int = _state_vp(sid)
        var base: int = 8 + svp + int(st.get("civ", 0)) * 2 + int(st.get("mil", 0)) * 3 + int(st.get("provinces", []).size())
        if dtype == "puppet":
                return maxi(5, int(round(float(base) * 0.75)))
        if dtype == "government":
                return maxi(5, int(round(float(base) * 0.55)))
        if dtype == "liberate":
                return maxi(4, int(round(float(base) * 0.40)))
        return maxi(6, base)

func peace_toggle_demand(sid: String, dtype: String) -> Dictionary:
        for i in range(peace_demands.size()):
                if String(peace_demands[i]["sid"]) == sid:
                        peace_score += int(peace_demands[i]["cost"])
                        peace_demands.remove_at(i)
                        return {"ok": true, "msg": "Talep geri alındı."}
        var cost: int = peace_state_cost(sid, dtype)
        if cost > peace_score:
                return {"ok": false, "msg": "Yetersiz Savaş Puanı (gereken: %d, kalan: %d)." % [cost, peace_score]}
        peace_score -= cost
        peace_demands.append({"sid": sid, "type": dtype, "cost": cost})
        return {"ok": true, "msg": "Talep eklendi (-%d puan)." % cost}

func peace_confirm_all() -> Dictionary:
        # v0.46.14: konferans yalnizca gercekten acilmis bir baris sureci uzerinden
        # imzalanabilir (savasi kaybeden/kazanan yoksa "Bedava ilhak" kapisiydi).
        if not pending_peace_conf:
                return {"ok": false, "applied": 0, "msg": "Aktif bir barış konferansı yok."}
        # v0.46.14: talepler KAZANAN taraf perspektifinden uygulanir (oyuncu kaybettiyse
        # kazanan kendi topraklarini kendine "talep edemez" artik).
        var my_s: int = maxi(1, int(peace_context.get("winner_side", player_side)))
        var player_won: bool = (player_side == 0) or (my_s == maxi(1, player_side))
        var applied: int = 0
        for dm in peace_demands:
                var sid: String = String(dm["sid"])
                var dtype: String = String(dm["type"])
                if not states.has(sid):
                        continue
                var st: Dictionary = states[sid]
                var st_cty: String = String(st.get("country", ""))
                var my_tag: String = player_country if (player_country != "" and player_won) else SIDE_KEYS[my_s]
                var my_ideo: String = String(diplo.get(my_tag, {}).get("ideology", "Tarafsız"))
                if dtype == "take":
                        for pid in st.get("provinces", []):
                                ctrl[int(pid)] = my_s
                                # v0.49: ilhak = egemen toprak — start_ctrl tarafin olur (isgal
                                # taramasi kalkar) VE annex isareti tarafin rengini garantiler.
                                start_ctrl[int(pid)] = SIDE_KEYS[my_s]
                                annex_provs[int(pid)] = my_s
                                _palette_dirty = true   # v0.48: ctrl degisti -> palet tazelensin
                elif dtype == "puppet":
                        for pid in st.get("provinces", []):
                                ctrl[int(pid)] = my_s
                                _palette_dirty = true   # v0.48: ctrl degisti -> palet tazelensin
                        if st_cty != "" and diplo.has(st_cty):
                                diplo[st_cty]["status"] = "kukla"
                                diplo[st_cty]["puppet_of"] = my_tag
                                diplo[st_cty]["mil_access"] = true
                                diplo[st_cty]["opinion"] = 50
                elif dtype == "government":
                        for pid in st.get("provinces", []):
                                ctrl[int(pid)] = OUT
                                start_ctrl[int(pid)] = ""   # v0.49: bagimsiz toprak — tarama kalmaz
                                _palette_dirty = true   # v0.48: ctrl degisti -> palet tazelensin
                        if st_cty != "" and diplo.has(st_cty):
                                diplo[st_cty]["ideology"] = my_ideo
                                diplo[st_cty]["opinion"] = 40
                                diplo[st_cty]["status"] = "barış"
                elif dtype == "liberate":
                        for pid in st.get("provinces", []):
                                ctrl[int(pid)] = OUT
                                start_ctrl[int(pid)] = ""   # v0.49: bagimsiz toprak — tarama kalmaz
                                _palette_dirty = true   # v0.48: ctrl degisti -> palet tazelensin
                        if st_cty != "" and diplo.has(st_cty):
                                diplo[st_cty]["status"] = "barış"
                                diplo[st_cty]["puppet_of"] = ""
                applied += 1
        # v0.46.14: ULKE savasi (loser_tags dolu, oyun devam ediyor) yalniz o ulkeleri
        # barisa cikarir — Irak'la baris imzalarken Almanya'yla ana savasin bitmesi ve
        # tum dunyanin "barış" olmasi yanlis olurdu. Taraf savasi (ana savas sonu) tum
        # diplomasiyi sifirlar.
        var country_war: bool = peace_context.has("loser_tags") and not game_over
        pending_peace_conf = false
        if country_war:
                for ltg in peace_context["loser_tags"]:
                        if diplo.has(ltg):
                                diplo[ltg]["status"] = "barış"
                                diplo[ltg]["war_goal"] = false
                                diplo[ltg]["justify_days"] = 0
                                diplo[ltg]["war_side"] = -1
                        country_capitulated[ltg] = false
        else:
                war_started = false
                for tg in diplo.keys():
                        diplo[tg]["status"] = "barış"
                        diplo[tg]["war_goal"] = false
                        diplo[tg]["justify_days"] = 0
                for ctg in country_capitulated.keys():
                        country_capitulated[ctg] = false
        peace_demands = []
        var main_war_over: bool = game_over
        peace_context = {}
        hard_invalidate_front()   # v0.48: baris ctrl'yu toptan degistirdi
        colors_changed.emit()
        recompute_fog()
        say("Barış antlaşması imzalandı (%d eyalet kararı uygulandı)." % applied, my_s)
        # v0.46.14: ana savas (taraf zaferi) imzayla bitti -> oyun bitisi ekranini da goster.
        # Ulke savaslari (Avrupa otomatik konferansi) sonrasi oyun devam eder.
        if main_war_over:
                _emit_ended()
        return {"ok": true, "applied": applied}

# ------------------------------------------------------------------ Savas Sisi & Ulke Secici (v0.46.5)
# v0.48: il -> ulke etiketi dizisi (yuklemede bir kez kurulur); country_of_prov artik
# sozluk erisimi degil dizi okuma — sinir/teslimiyet/mod-renk taramalarinin hepsi hizlanir.
var prov_country: PackedStringArray = PackedStringArray()
# v0.48: il -> blocked dizisi (cephe/BFS taramalarinda sozluk erisimi yerine)
var blocked_arr: PackedByteArray = PackedByteArray()

func _rebuild_blocked_arr() -> void:
        blocked_arr = PackedByteArray()
        blocked_arr.resize(provs.size())
        for p in range(1, provs.size()):
                blocked_arr[p] = 1 if bool(provs[p].get("blocked", false)) else 0

func country_of_prov(pid: int) -> String:
        if pid <= 0 or pid >= prov_country.size():
                return ""
        return prov_country[pid]

# v0.48: prov_country dizisini kurar (provinces VE states yuklendikten sonra cagrilmali).
# Eski country_of_prov'un eyalet-fallback'i (country="" olan il eyaletin ulkesini alir) korunur.
func _build_prov_country() -> void:
        prov_country = PackedStringArray()
        prov_country.resize(provs.size())
        for p in range(1, provs.size()):
                var c: String = String(provs[p].get("country", ""))
                if c == "":
                        var sid: String = String(provs[p].get("state", ""))
                        if sid != "" and states.has(sid):
                                c = String(states[sid].get("country", ""))
                prov_country[p] = c

# v0.49: ulke bu tarafin MISAFIRI mi (kendi rengiyle gorunur), yoksa taraf bu topragi
## MIsAFIRDEN mi aldi (isgal/ilhak: kontrol eden tarafin rengi + asil sahibin taramasi)?
## Kural: bastan beri tarafin topragi (start_ctrl) VEYA tarafa baglasavas tarafi (neutrals ally
## / diplo war_side) VEYA oyuncunun ulkesi -> ulke kendi renginde gorunur.
func country_on_side(tag: String, side: int) -> bool:
        if tag == "" or side == 0:
                return false
        if tag == SIDE_KEYS[side]:
                return true
        if tag == player_country and side == player_side:
                return true
        if neutrals.has(tag):
                return int(neutrals[tag]["ally"]) == side
        if int(diplo.get(tag, {}).get("war_side", -1)) == side:
                return true
        return false

func main_war_active() -> bool:        # Ana savas (senaryonun iki ana tarafi arasindaki savas) aktif mi? Irak gibi bir
        # ULKE savasi "war_started"i set eder ama ana savasi baslatmaz; oyuncu bu yuzden
        # 1937'de Almanya'ya yuruyebiliyordu. Ana savas, savas tarihi (attack_date) geldiginde
        # YZ'nin saldirisiyla baslar (iberia gibi tarihsiz senaryolarda ilk catismayla).
        if not war_started:
                return false
        if not meta.has("attack_date"):
                return true
        return date_key() >= String(meta["attack_date"])

func _is_peaceful_foreign(side: int, target: int) -> bool:
        if side != player_side or ctrl[target] == side:
                return false
        # v0.46.14: ANA SAVAS aktifken ana taraf topraklari serbesttir: YZ 1939 taarruzu
        # diplo durumunu guncellemedigi icin oyuncu karsi tarafa hic saldiramiyordu.
        # "Serbest" yalniz senaryo basindan beri o tarafa ait ulke topragi icin gecerli;
        # savaşa katılmış bagimsiz ulkeler (Irak gibi) diplomasİ durumuyla denetlenir.
        var c_side: int = int(ctrl[target])
        if main_war_active() and (c_side == REP or c_side == NAC) and String(start_ctrl[target]) == SIDE_KEYS[c_side]:
                return false
        var cty: String = country_of_prov(target)
        if cty == "" or not diplo.has(cty):
                return false
        var d: Dictionary = diplo[cty]
        if String(d.get("status", "barış")) == "savaş":
                return false
        if bool(d.get("mil_access", false)):
                return false
        return true

func recompute_fog() -> void:
        _vis_provs = {}
        if not fog_enabled or player_side == 0:
                return
        var own: Array = []
        for p in range(1, provs.size()):
                if ctrl[p] == player_side:
                        _vis_provs[p] = true
                        own.append(p)
        for u in divisions.values():
                if u.alive and u.side == player_side:
                        if not _vis_provs.has(u.prov):
                                _vis_provs[u.prov] = true
                                own.append(u.prov)
        for op in own:
                for nb in provs[int(op)]["neighbors"]:
                        _vis_provs[int(nb)] = true

func is_prov_visible(pid: int) -> bool:
        if not fog_enabled or player_side == 0:
                return true
        if _vis_provs.is_empty():
                recompute_fog()
        return _vis_provs.has(pid)

func cmd_play_as_country(tag: String) -> Dictionary:
        var tg: String = tag.to_upper()
        if tg == "GER":
                player_country = "GER"
                player_side = NAC
                recompute_fog()
                return {"ok": true, "side": NAC, "msg": "Almanya olarak başlandı."}
        if tg in ["FRA", "GBR", "POL"]:
                player_country = tg
                player_side = REP
                recompute_fog()
                return {"ok": true, "side": REP, "msg": "%s olarak başlandı." % String(DIPLO_NAMES.get(tg, tg))}
        # Bagimsiz / OUT ulkeyi oyuncu tarafi (REP) olarak kur
        var target_provs: Array = []
        for p in range(1, provs.size()):
                if country_of_prov(p) == tg:
                        provs[p]["blocked"] = false
                        target_provs.append(p)
        if target_provs.is_empty():
                return {"ok": false, "msg": "Bu ülke için haritada toprak bulunamadı: %s" % tg}
        # Eski REP topraklarini OUT yap (kendi renklerinde bagimsiz kalsinlar)
        for p2 in range(1, provs.size()):
                if ctrl[p2] == REP:
                        ctrl[p2] = OUT
        # Eski REP birliklerini temizle
        var old_rep: Array = []
        for uid in divisions.keys():
                if int(divisions[uid].side) == REP:
                        old_rep.append(int(uid))
        for ouid in old_rep:
                var du: Division = divisions[ouid]
                du.alive = false
                if prov_units[du.prov].has(ouid):
                        prov_units[du.prov].erase(ouid)
                divisions.erase(ouid)
        for aid in armies.keys():
                if int(armies[aid]["side"]) == REP:
                        armies.erase(aid)
        # Secilen ulkenin topraklarini REP yap ve baskenti bul
        var cap_pid: int = int(target_provs[0])
        var best_rank: int = -1
        var hist_cap: String = String(HISTORICAL_CAPITALS.get(tg, ""))
        var hist_found: bool = false
        for tp in target_provs:
                ctrl[int(tp)] = REP
                _palette_dirty = true   # v0.48: ctrl degisti -> palet tazelensin
                start_ctrl[int(tp)] = "REP"
                var cty: Variant = provs[int(tp)]["city"]
                if cty != null:
                        if hist_cap != "" and String(cty.get("name", "")) == hist_cap:
                                cap_pid = int(tp)
                                hist_found = true
                        elif not hist_found:
                                var rk: int = int(cty.get("rank", 0))
                                if rk > best_rank:
                                        best_rank = rk
                                        cap_pid = int(tp)
        var nm: String = String(DIPLO_NAMES.get(tg, tg))
        sides[REP]["name"] = nm
        sides[REP]["color"] = nation_color(tg)
        sides[REP]["capital"] = cap_pid
        sides[REP]["queue"] = []
        sides[REP]["train"] = []
        # Ulkeye ozel odak agaci varsa yukle (or. TUR)
        if focus_tree.has(tg):
                focus_tree["REP"] = focus_tree[tg]
        # Eski REP generallerini temizle ve secilen ulkenin generallerini yukle
        var old_gens: Array = []
        for gid in generals.keys():
                if int(generals[gid].get("side", 0)) == REP:
                        old_gens.append(int(gid))
        for ogid in old_gens:
                generals.erase(ogid)
        var glist: Array = COUNTRY_GENERALS.get(tg, [["%s Başkomutanı" % String(COUNTRY_ADJ.get(tg, nm)), 3, 3]])
        var next_gid: int = 1
        for k_id in generals.keys():
                if int(k_id) >= next_gid:
                        next_gid = int(k_id) + 1
        for gd in glist:
                generals[next_gid] = {"id": next_gid, "name": String(gd[0]), "side": REP, "atk": int(gd[1]), "df": int(gd[2])}
                next_gid += 1
        # Baslangic ordusu olustur (ulke adina ozel isimlendirme)
        var n_div: int = clampi(int(round(float(target_provs.size()) / 12.0)), 4, 24)
        var tpl_use: String = "fra_inf"
        if not sides[REP].get("trainable", []).is_empty():
                tpl_use = String(sides[REP]["trainable"][0])
        var adj: String = String(COUNTRY_ADJ.get(tg, nm))
        var new_uids: Array = []
        for k in range(n_div):
                var sp_p: int = int(target_provs[k % target_provs.size()])
                if provs[sp_p]["city"] != null or k < 3:
                        sp_p = cap_pid
                var u: Division = create_division(REP, tpl_use, sp_p, -1, [], String(provs[sp_p].get("name", nm)), k + 1)
                if u != null:
                        u.name = "%d. %s Piyade Tümeni" % [k + 1, adj]
                        u.nation = ""
                        new_uids.append(u.id)
        if not new_uids.is_empty():
                cmd_create_army(new_uids, REP)
        player_country = tg
        player_side = REP
        recompute_fog()
        hard_invalidate_front()   # v0.48: taraf/toprak yeniden kurulumu
        colors_changed.emit()
        return {"ok": true, "side": REP, "capital": cap_pid, "msg": "%s olarak başlandı (%d il, %d tümen)." % [nm, target_provs.size(), new_uids.size()]}

const HISTORICAL_CAPITALS := {
        "TUR": "Ankara", "GER": "Berlin", "FRA": "Paris", "GBR": "Londra", "POL": "Varşova",
        "ITA": "Roma", "SOV": "Moskova", "SPA": "Madrid", "POR": "Lizbon", "AUT": "Viyana",
        "CZE": "Prag", "HUN": "Budapeşte", "ROU": "Bükreş", "YUG": "Belgrad", "BUL": "Sofya",
        "GRE": "Atina", "ALB": "Tiran", "IRQ": "Bağdat", "PER": "Tahran", "SYR": "Şam",
        "EGY": "Kahire", "FIN": "Helsinki", "SWE": "Stockholm", "NOR": "Oslo", "DEN": "Kopenhag",
        "NED": "Amsterdam", "BEL": "Brüksel", "LUX": "Lüksemburg", "SUI": "Bern", "IRL": "Dublin",
        "EST": "Tallinn", "LAT": "Riga", "LIT": "Kaunas", "SAU": "Riyad", "AFG": "Kabil",
}
const COUNTRY_ADJ := {
        "TUR": "Türk", "GER": "Alman", "FRA": "Fransız", "GBR": "İngiliz", "POL": "Polonyalı",
        "ITA": "İtalyan", "SOV": "Sovyet", "HUN": "Macar", "ROU": "Romen", "CZE": "Çek",
        "AUT": "Avusturyalı", "SPA": "İspanyol", "POR": "Portekizli", "YUG": "Yugoslav",
        "BUL": "Bulgar", "GRE": "Yunan", "ALB": "Arnavut", "IRQ": "Iraklı", "PER": "İranlı",
        "SYR": "Suriyeli", "EGY": "Mısırlı", "SAU": "Suudi", "AFG": "Afgan", "NED": "Hollandalı",
        "BEL": "Belçikalı", "LUX": "Lüksemburglu", "DEN": "Danimarkalı", "NOR": "Norveçli",
        "SWE": "İsveçli", "FIN": "Fin", "EST": "Estonyalı", "LAT": "Letonyalı", "LIT": "Litvanyalı",
        "SUI": "İsviçreli", "IRL": "İrlandalı",
}
const COUNTRY_GENERALS := {
        "TUR": [["Fevzi Çakmak", 4, 4], ["İsmet İnönü", 3, 4], ["Kazım Karabekir", 3, 3]],
        "ITA": [["Pietro Badoglio", 3, 3], ["Rodolfo Graziani", 3, 2], ["Giovanni Messe", 4, 3]],
        "SOV": [["Georgy Zhukov", 5, 4], ["Mikhail Tukhachevsky", 4, 3], ["Semyon Timoshenko", 3, 3]],
        "HUN": [["Béla Miklós", 3, 3], ["Gusztáv Jány", 2, 3]],
        "ROU": [["Ion Antonescu", 3, 3], ["Petre Dumitrescu", 3, 3]],
        "CZE": [["Jan Syrový", 3, 4], ["Ludvík Krejčí", 3, 3]],
        "AUT": [["Alfred Jansa", 3, 3]],
        "SPA": [["Francisco Franco", 4, 3], ["José Miaja", 2, 3]],
        "YUG": [["Dušan Simović", 3, 3], ["Draža Mihailović", 2, 3]],
        "BUL": [["Nikola Mihov", 3, 3]],
        "GRE": [["Alexandros Papagos", 3, 4]],
        "IRQ": [["Bekir Sıtkı", 2, 2], ["Salah ad-Din", 2, 2]],
        "PER": [["Rıza Şah", 3, 2]],
}

# ------------------------------------------------------------------ Diplomasi Sistemi (v0.46.4)
const DIPLO_NAMES := {
        "GER": "Almanya", "FRA": "Fransa", "GBR": "Birleşik Krallık", "POL": "Polonya",
        "AUT": "Avusturya", "CZE": "Çekoslovakya", "HUN": "Macaristan", "ROU": "Romanya",
        "SOV": "Sovyetler Birliği", "ITA": "İtalya", "YUG": "Yugoslavya", "BUL": "Bulgaristan",
        "GRE": "Yunanistan", "ALB": "Arnavutluk", "TUR": "Türkiye", "SPA": "İspanya",
        "POR": "Portekiz", "BEL": "Belçika", "NED": "Hollanda", "LUX": "Lüksemburg",
        "DEN": "Danimarka", "SWE": "İsveç", "NOR": "Norveç", "FIN": "Finlandiya",
        "EST": "Estonya", "LAT": "Letonya", "LIT": "Litvanya", "SUI": "İsviçre",
        "IRL": "İrlanda", "ISL": "İzlanda", "IRQ": "Irak", "PER": "İran",
        "SAU": "Suudi Arabistan", "EGY": "Mısır", "LBY": "Libya", "SYR": "Suriye",
        "PAL": "Filistin", "JOR": "Ürdün", "YEM": "Yemen", "OMA": "Umman",
        "AFG": "Afganistan", "AFR": "Fransız Afrikası",
}
const DIPLO_IDEOLOGY := {
        "GER": "Faşist", "ITA": "Faşist", "HUN": "Faşist",
        "SOV": "Komünist",
        "FRA": "Demokratik", "GBR": "Demokratik", "CZE": "Demokratik",
        "BEL": "Demokratik", "NED": "Demokratik", "LUX": "Demokratik",
        "DEN": "Demokratik", "NOR": "Demokratik", "SWE": "Demokratik",
        "FIN": "Demokratik", "SUI": "Demokratik", "IRL": "Demokratik",
        "SPA": "Demokratik", "ISL": "Demokratik",
}
const DIPLO_STAB := {
        "GER": 75, "FRA": 50, "GBR": 80, "POL": 60, "AUT": 55, "CZE": 68,
        "HUN": 62, "ROU": 58, "SOV": 65, "ITA": 72, "TUR": 74, "SPA": 42,
}
const DIPLO_WS := {
        "GER": 65, "FRA": 30, "GBR": 35, "POL": 48, "AUT": 25, "CZE": 45,
        "HUN": 42, "ROU": 38, "SOV": 60, "ITA": 62, "TUR": 40, "SPA": 35,
}

func has_real_combat() -> bool:
        if war_started:
                return true
        for tg in neutrals.keys():
                if String(neutrals[tg].get("state", "neutral")) == "war":
                        return true
        for u in divisions.values():
                if u.alive and u.last_fight >= 0:
                        return true
        return false

func _init_diplo() -> void:
        diplo = {}
        world_tension = 0.0
        war_started = false
        var tags: Array = meta.get("neutral_colors", {}).keys()
        if tags.is_empty():
                tags = DIPLO_NAMES.keys()
        for t0 in tags:
                var tg: String = String(t0)
                var fac: String = ""
                if tg == "GER":
                        fac = "Mihver"
                elif tg in ["FRA", "GBR"]:
                        fac = "Müttefikler"
                elif tg == "SOV":
                        fac = "Komintern"
                var op: int = 0
                if tg in ["AUT", "HUN", "ITA"]:
                        op = 15
                elif tg in ["FRA", "GBR", "POL", "CZE", "SOV"]:
                        op = -10
                diplo[tg] = {
                        "tag": tg,
                        "name": String(DIPLO_NAMES.get(tg, tg)),
                        "ideology": String(DIPLO_IDEOLOGY.get(tg, "Tarafsız")),
                        "status": "barış",
                        "opinion": op,
                        "stability": int(DIPLO_STAB.get(tg, 60)),
                        "war_support": int(DIPLO_WS.get(tg, 35)),
                        "faction": fac,
                        "improving": false,
                        "nap": false,
                        "guaranteed": false,
                        "mil_access": false,
                        "offer_mil": false,
                        "dock_rights": false,
                        "lend_lease": false,
                        "attache": false,
                        "license": false,
                        "justify_days": 0,
                        "war_goal": false,
                }

func _diplo_daily() -> void:
        for tg in diplo.keys():
                var d: Dictionary = diplo[tg]
                if bool(d.get("improving", false)):
                        d["opinion"] = mini(100, int(d.get("opinion", 0)) + 1)
                        if int(d["opinion"]) >= 100:
                                d["improving"] = false
                var jd: int = int(d.get("justify_days", 0))
                if jd > 0:
                        jd -= 1
                        d["justify_days"] = jd
                        if jd == 0:
                                d["war_goal"] = true
                                world_tension = minf(100.0, world_tension + 5.0)
                                say("Savaş gerekçesi hazır: %s üzerinde artık savaş ilan edebilirsin." % String(d["name"]), player_side)

func diplo_action(tag: String, act: String) -> Dictionary:
        if not diplo.has(tag):
                return {"ok": false, "msg": "Ülke bulunamadı."}
        var d: Dictionary = diplo[tag]
        var nm: String = String(d["name"])
        var cur_pp: float = float(pp.get(player_side, 0.0))
        if act == "justify":
                if String(d["status"]) == "savaş":
                        return {"ok": false, "msg": "%s ile zaten savaştasın." % nm}
                if bool(d["nap"]):
                        return {"ok": false, "msg": "Saldırmazlık paktı varken gerekçe oluşturulamaz."}
                if bool(d["war_goal"]):
                        return {"ok": false, "msg": "Savaş gerekçesi zaten hazır."}
                if int(d["justify_days"]) > 0:
                        return {"ok": false, "msg": "Gerekçe zaten hazırlanıyor (%d gün kaldı)." % int(d["justify_days"])}
                if cur_pp < 10.0:
                        return {"ok": false, "msg": "En az 10 Politik Güç gerekli."}
                pp[player_side] = cur_pp - 10.0
                d["justify_days"] = 45
                d["opinion"] = maxi(-100, int(d["opinion"]) - 25)
                world_tension = minf(100.0, world_tension + 4.0)
                say("%s üzerinde savaş gerekçesi hazırlanıyor (45 gün)." % nm, player_side)
                return {"ok": true, "msg": "Savaş gerekçesi başlatıldı (45 gün)."}
        elif act == "declare_war":
                if String(d["status"]) == "savaş":
                        return {"ok": false, "msg": "%s ile zaten savaştasın." % nm}
                if bool(d["nap"]):
                        return {"ok": false, "msg": "Önce saldırmazlık paktını iptal etmelisin."}
                if not bool(d["war_goal"]):
                        return {"ok": false, "msg": "Önce Savaş Gerekçesi Oluştur."}
                # v0.46.14: ana savas taraflarinin (Almanya/Fransa/Britanya/Polonya gibi,
                # topraklari REP/NAC tarafinca kontrol edilen ulkeler) uzerinden diplomatik
                # savas ilani yapilamaz: bu yol onlari dusman tarafina yuzusterevir, bedava
                # ordu doguruyor ve teslimiyet hesabi aninda "%100 isgal" sayiyordu.
                # Diplomatik savas yalniz harita uzerinde bagimsiz (OUT) ulkelere acik.
                var tg_main_side: bool = false
                for pid in range(1, provs.size()):
                        if country_of_prov(pid) == tag and (int(ctrl[pid]) == REP or int(ctrl[pid]) == NAC):
                                tg_main_side = true
                                break
                if tg_main_side:
                        return {"ok": false, "msg": "%s zaten bir savaş tarafının başındayken diplomatik savaş ilanı yapılamaz." % nm}
                d["status"] = "savaş"
                d["war_goal"] = false
                d["improving"] = false
                d["mil_access"] = false
                d["opinion"] = -100
                war_started = true
                world_tension = minf(100.0, world_tension + 10.0)
                var foe_side: int = other(maxi(1, player_side))
                d["war_side"] = foe_side   # v0.46.15: ulkenin savasa girdigi taraf — teslimiyet "isgal" olcumu bunu ayirt eder
                var tag_provs: Array = []
                var tag_cities: Array = []
                for pid0 in country_provs.get(tag, []):   # v0.48: ulke->il indeksi
                        provs[int(pid0)]["blocked"] = false
                        if int(ctrl[int(pid0)]) == OUT or int(ctrl[int(pid0)]) == POR:
                                ctrl[int(pid0)] = foe_side
                                _palette_dirty = true   # v0.48: ctrl degisti -> palet tazelensin
                        tag_provs.append(int(pid0))
                        if provs[int(pid0)].get("city") != null:
                                tag_cities.append(int(pid0))
                # Eger hedef ulkenin haritada hic birligi yoksa gercekci savunma ordusu olustur
                var has_tag_units: bool = false
                for du in divisions.values():
                        if du.alive and du.nation == tag:
                                has_tag_units = true
                                break
                var spawned_n: int = 0
                if not has_tag_units and not tag_provs.is_empty():
                        var n_def: int = clampi(int(round(float(tag_provs.size()) / 7.0)), 3, 24)
                        var tpl_e: String = "pol_inf" if templates.has("pol_inf") else "fra_inf"
                        if tag == "GER" and templates.has("ger_inf"):
                                tpl_e = "ger_inf"
                        elif tag == "GBR" and templates.has("uk_inf"):
                                tpl_e = "uk_inf"
                        elif tag == "BEL" and templates.has("bel_inf"):
                                tpl_e = "bel_inf"
                        elif tag == "NED" and templates.has("ned_inf"):
                                tpl_e = "ned_inf"
                        elif tag == "FRA" and templates.has("fra_inf"):
                                tpl_e = "fra_inf"
                        var adj_e: String = String(COUNTRY_ADJ.get(tag, nm))
                        var e_uids: Array = []
                        var cap_e: int = int(country_capitals.get(tag, int(tag_provs[0])))
                        for k_e in range(n_def):
                                var sp_e: int = cap_e
                                if not tag_cities.is_empty():
                                        sp_e = int(tag_cities[k_e % tag_cities.size()])
                                else:
                                        sp_e = int(tag_provs[k_e % tag_provs.size()])
                                var eu: Division = create_division(foe_side, tpl_e, sp_e, -1, [], String(provs[sp_e].get("name", nm)), k_e + 1)
                                if eu != null:
                                        eu.name = "%d. %s Piyade Tümeni" % [k_e + 1, adj_e]
                                        eu.nation = tag
                                        e_uids.append(eu.id)
                                        spawned_n += 1
                        if not e_uids.is_empty():
                                cmd_create_army(e_uids, foe_side)
                if neutrals.has(tag) and String(neutrals[tag]["state"]) == "neutral":
                        _declare_war(tag, player_side)
                _fr_cache.clear()
                hard_invalidate_front()   # v0.48: yapisal ctrl degisimi (oyuncu duraklatmisan da plan cizebilsin)
                _compute_supply()
                recompute_fog()
                colors_changed.emit()
                say("%s ile savaş başladı! (%d %s tümeni savunmada)" % [nm, spawned_n, String(COUNTRY_ADJ.get(tag, nm))], player_side)
                return {"ok": true, "msg": "%s ile savaş ilan edildi! (%d tümen)" % [nm, spawned_n]}
        elif act == "improve":
                var on: bool = not bool(d["improving"])
                if on and cur_pp < 10.0:
                        return {"ok": false, "msg": "İlişkileri iyileştirmek için 10 Politik Güç gerekli."}
                if on:
                        pp[player_side] = cur_pp - 10.0
                d["improving"] = on
                return {"ok": true, "msg": "%s ile ilişkiler %s." % [nm, "iyileştiriliyor" if on else "durduruldu"]}
        elif act == "guarantee":
                if bool(d["guaranteed"]):
                        d["guaranteed"] = false
                        return {"ok": true, "msg": "%s garantisi kaldırıldı." % nm}
                if cur_pp < 25.0:
                        return {"ok": false, "msg": "Garanti için 25 Politik Güç gerekli."}
                pp[player_side] = cur_pp - 25.0
                d["guaranteed"] = true
                d["opinion"] = mini(100, int(d["opinion"]) + 20)
                return {"ok": true, "msg": "%s bağımsızlığı garanti altına alındı." % nm}
        elif act == "nap":
                if bool(d["nap"]):
                        d["nap"] = false
                        return {"ok": true, "msg": "%s saldırmazlık paktı iptal edildi." % nm}
                if String(d["status"]) == "savaş":
                        return {"ok": false, "msg": "Savaştayken pakt imzalanamaz."}
                if int(d["opinion"]) < -30:
                        return {"ok": false, "msg": "Görüş çok düşük (en az -30 gerekli)."}
                d["nap"] = true
                d["opinion"] = mini(100, int(d["opinion"]) + 10)
                return {"ok": true, "msg": "%s ile saldırmazlık paktı imzalandı." % nm}
        elif act == "ask_mil":
                d["mil_access"] = not bool(d["mil_access"])
                return {"ok": true, "msg": "%s askeri geçiş %s." % [nm, "alındı" if d["mil_access"] else "iptal edildi"]}
        elif act == "offer_mil":
                d["offer_mil"] = not bool(d["offer_mil"])
                return {"ok": true, "msg": "%s için askeri geçiş %s." % [nm, "verildi" if d["offer_mil"] else "iptal edildi"]}
        elif act == "ask_dock":
                d["dock_rights"] = not bool(d["dock_rights"])
                return {"ok": true, "msg": "%s liman erişimi %s." % [nm, "alındı" if d["dock_rights"] else "iptal edildi"]}
        elif act == "invite_faction":
                if String(d["faction"]) != "":
                        return {"ok": false, "msg": "%s zaten bir ittifakta (%s)." % [nm, String(d["faction"])]}
                if int(d["opinion"]) < 20:
                        return {"ok": false, "msg": "İttifaka davet için görüş en az +20 olmalı."}
                var my_fac: String = (String(sides[REP]["name"]) + " Paktı") if (player_side == REP and player_country != "" and not (player_country in ["FRA", "GBR", "POL"])) else ("Müttefikler" if player_side == REP else "Mihver")
                d["faction"] = my_fac
                return {"ok": true, "msg": "%s ittifaka katıldı (%s)." % [nm, my_fac]}
        elif act == "attache":
                if bool(d["attache"]):
                        d["attache"] = false
                        return {"ok": true, "msg": "%s ataşesi geri çağrıldı." % nm}
                if cur_pp < 50.0:
                        return {"ok": false, "msg": "Ataşe göndermek için 50 Politik Güç gerekli."}
                pp[player_side] = cur_pp - 50.0
                d["attache"] = true
                d["opinion"] = mini(100, int(d["opinion"]) + 10)
                return {"ok": true, "msg": "%s ülkesine askeri ataşe gönderildi." % nm}
        elif act == "license":
                d["license"] = not bool(d["license"])
                return {"ok": true, "msg": "%s üretim lisansı %s." % [nm, "alındı" if d["license"] else "iptal edildi"]}
        elif act == "lend_lease":
                d["lend_lease"] = not bool(d["lend_lease"])
                return {"ok": true, "msg": "%s için Lend-Lease yardımı %s." % [nm, "başlatıldı" if d["lend_lease"] else "durduruldu"]}
        return {"ok": false, "msg": "Bilinmeyen eylem."}

# Garip Savas: ilk savas ilani ya da saldiri tarihi gelene dek yapay zeka sadece savunur
func ai_hold_fire() -> bool:
        if not meta.has("attack_date"):
                return false
        for tg in neutrals.keys():
                if String(neutrals[tg]["state"]) != "neutral":
                        return false
        return date_key() < String(meta["attack_date"])

func _ai_diplomacy(side: int) -> void:
        if side != aggressor_side() or not meta.has("attack_date"):
                return
        if date_key() < String(meta["attack_date"]):
                return
        for tg in neutrals.keys():
                if String(neutrals[tg]["state"]) == "neutral":
                        _declare_war(String(tg), side)

# v0.46.14: Array.shuffle() GLOBAL rastgele sayi uretecini kullanir (her calistirmada
# degisir) -> senaryo "seed"i anlamsizlasir ve testler kararsiz (flaky) olur.
# Simulasyondaki tum rastgelelik rng uzerinden akmalidir: seed'li Fisher-Yates.
func _shuffled(a: Array) -> Array:
        var out: Array = a.duplicate()
        for i in range(out.size() - 1, 0, -1):
                var j: int = rng.randi_range(0, i)
                var t = out[i]
                out[i] = out[j]
                out[j] = t
        return out

func _declare_war(tag: String, by: int) -> void:
        if not neutrals.has(tag):
                return
        var nn: Dictionary = neutrals[tag]
        if String(nn["state"]) != "neutral":
                return
        nn["state"] = "war"
        war_started = true   # v0.46.14: tarafsiz savaşa katildi — ana savas fiilen basladi
        var ally: int = int(nn["ally"])
        for p in nn["provs"]:
                provs[int(p)]["blocked"] = false
                ctrl[int(p)] = ally
                _palette_dirty = true   # v0.48: ctrl degisti -> palet tazelensin
        var aid: int = next_army_id
        next_army_id += 1
        armies[aid] = _new_army(aid, String(nn["army_name"]), ally, -1)
        armies[aid]["nation"] = tag
        armies[aid]["color"] = "#" + nation_color(tag).to_html(false)
        var counter: int = 0
        var first_prov: int = 0
        for ud in nn["units"]:
                var pv: int = int(city_index.get(String(ud["city"]), 0))
                if pv <= 0:
                        continue
                if first_prov == 0:
                        first_prov = pv
                for i in range(int(ud["n"])):
                        counter += 1
                        create_division(ally, String(ud["tpl"]), pv, aid, [tag], String(ud["city"]), counter).nation = tag
        _fr_cache.clear()
        hard_invalidate_front()   # v0.48: yapisal ctrl degisimi — cephe onbellegi aninda dususun
        _compute_supply()
        _update_economy_totals()
        DefenseScript.ai_plan(self, ally, tag)
        say("%s savaşa girdi! %s tarafında %d tümen savaşa katıldı." % [String(nn["name"]), String(sides[ally]["name"]), counter], 0)
        alert.emit("war", "%s savaşa girdi (%s tarafında, %d tümen)." % [String(nn["name"]), String(sides[ally]["name"]), counter], first_prov, player_side)
        var evid: String = "dow_" + tag
        for ev in events:
                if String(ev["id"]) == evid and not fired.has(evid):
                        fired[evid] = true
                        if player_side > 0 and (String(ev["side"]) == "ALL" or String(ev["side"]) == SIDE_KEYS[player_side]):
                                if pending_event.is_empty():
                                        pending_event = ev
                                        event_fired.emit(ev)
                        else:
                                for ef in ev["options"][0]["effects"]:
                                        _apply_effect(ef)
        neutral_changed.emit()
        colors_changed.emit()

func _apply_neutral_blocking() -> void:
        for tg in neutrals.keys():
                var neutral_now: bool = String(neutrals[tg]["state"]) == "neutral"
                for p in neutrals[tg]["provs"]:
                        provs[int(p)]["blocked"] = neutral_now

func side_label(c: int) -> String:
        if c == player_side and player_country != "" and not (player_country in ["FRA", "GER"]):
                return String(sides[c]["name"])
        var lst: Array = meta.get("side_tr", ["-", "Cumhuriyetçi", "Milliyetçi", "Portekiz", "Dış"])
        return String(lst[clampi(c, 0, lst.size() - 1)])

func _any_hub(side: int) -> int:
        for sid in states.keys():
                var c: int = int(states[sid]["center"])
                if ctrl[c] == side:
                        return c
        return -1

func _complete_build(side: int, item: Dictionary) -> void:
        var st: Dictionary = states[item["state"]]
        var k: String = item["kind"]
        if k == "civ":
                st["civ_b"] += 1
        elif k == "mil":
                st["mil_b"] += 1
        elif k == "infra":
                st["infra_b"] += 1
        elif k == "fort":
                st["fort"] += 1
        elif k == "air":
                st["airf"] += 1
        say("İnşaat tamamlandı: %s (%s)" % [st["name"], _kind_name(k)], side)

func _kind_name(k: String) -> String:
        if k == "civ":
                return "Sivil fabrika"
        elif k == "mil":
                return "Askeri fabrika"
        elif k == "infra":
                return "Altyapı"
        elif k == "air":
                return "Hava alanı"
        return "Tahkimat"

func kind_name(k: String) -> String:
        return _kind_name(k)

# ------------------------------------------------------------------ ulus sistemleri (v0.4)
func _emit_ended() -> void:
        if not _ended_emitted:
                _ended_emitted = true
                game_ended.emit()

func _nation_daily() -> void:
        for side in [REP, NAC]:
                var t: Dictionary = side_totals(side)
                pp[side] = min(500.0, float(pp[side]) + 2.0 + 0.05 * float(t["civ"]))
                var mg: Array = bal.get("manpower_gain", {}).get(SIDE_KEYS[side], [0.8, 0.05, 0.8])
                var gain: float = float(mg[0]) + float(mg[1]) * float(t["civ"]) + float(mg[2]) * float(conscription[side])
                manpower[side] = min(9999.0, float(manpower[side]) + gain)
                var r: Dictionary = research.get(side, {})
                if not r.is_empty() and tech_defs.has(String(r["branch"])):
                        r["done"] = float(r["done"]) + 1.0
                        var br: String = String(r["branch"])
                        var need: float = float(tech_defs[br]["days"]) + 10.0 * float(techs[side].get(br, 0))
                        if float(r["done"]) >= need:
                                techs[side][br] = min(int(tech_defs[br]["max"]), int(techs[side].get(br, 0)) + 1)
                                say("Araştırma tamamlandı: %s (Seviye %d)" % [tech_defs[br]["name"], int(techs[side][br])], side)
                                if br == "doc":
                                        _refresh_org(side)
                                research[side] = {}
                var f: Dictionary = focus_active.get(side, {})
                if not f.is_empty() and focus_tree.has(SIDE_KEYS[side]):
                        var fd: Dictionary = _find_focus(SIDE_KEYS[side], String(f["id"]))
                        if fd.is_empty():
                                focus_active[side] = {}
                        else:
                                f["done"] = float(f["done"]) + 1.0
                                if float(f["done"]) >= float(fd["days"]):
                                        focus_done[side][String(fd["id"])] = true
                                        for ef in fd.get("effects", []):
                                                var e2: Dictionary = ef.duplicate(true)
                                                if String(e2.get("side", "")) == "SELF":
                                                        e2["side"] = SIDE_KEYS[side]
                                                _apply_effect(e2)
                                        say("Milli Hedef tamamlandı: %s" % String(fd["name"]), side)
                                        focus_active[side] = {}

func _find_focus(side_key: String, fid: String) -> Dictionary:
        var list: Array = focus_tree.get(side_key, [])
        for f in list:
                if String(f["id"]) == fid:
                        return f
        return {}

func focus_available(side: int, fid: String) -> String:
        var fd: Dictionary = _find_focus(SIDE_KEYS[side], fid)
        if fd.is_empty():
                return "Hedef bulunamadı"
        if focus_done[side].has(fid):
                return "Zaten tamamlandı"
        if not focus_active[side].is_empty():
                return "Devam eden hedef var"
        for rq in fd.get("req", []):
                if not focus_done[side].has(String(rq)):
                        return "Ön koşul eksik: %s" % String(_find_focus(SIDE_KEYS[side], String(rq)).get("name", rq))
        return ""

func cmd_start_focus(side: int, fid: String) -> String:
        var err: String = focus_available(side, fid)
        if err != "":
                return err
        focus_active[side] = {"id": fid, "done": 0.0}
        return ""

func cmd_start_research(side: int, branch: String) -> String:
        if not tech_defs.has(branch):
                return "Geçersiz dal"
        if int(techs[side].get(branch, 0)) >= int(tech_defs[branch]["max"]):
                return "Bu dal tamamlandı"
        if not research[side].is_empty():
                return "Zaten bir araştırma sürüyor"
        research[side] = {"branch": branch, "done": 0.0}
        return ""

func research_progress(side: int, branch: String) -> float:
        var r: Dictionary = research.get(side, {})
        if r.is_empty() or String(r["branch"]) != branch:
                return -1.0
        var need: float = float(tech_defs[branch]["days"]) + 10.0 * float(techs[side].get(branch, 0))
        return clamp(float(r["done"]) / max(need, 1.0), 0.0, 1.0)

func focus_progress(side: int) -> float:
        var f: Dictionary = focus_active.get(side, {})
        if f.is_empty():
                return -1.0
        var fd: Dictionary = _find_focus(SIDE_KEYS[side], String(f["id"]))
        if fd.is_empty():
                return -1.0
        return clamp(float(f["done"]) / max(float(fd["days"]), 1.0), 0.0, 1.0)

func _gen_count(side: int) -> int:
        var n: int = 0
        for g in generals.values():
                if int(g["side"]) == side:
                        n += 1
        return n

func _next_general_id() -> int:
        var mx: int = 0
        for gid in generals.keys():
                mx = max(mx, int(gid))
        return mx + 1

func decision_defs(side: int) -> Array:
        var defs: Array = []
        defs.append({"id": "mob1", "name": "Kısmi Seferberlik", "desc": "+80 bin insan gücü (seferberlik 1)", "pp": 60})
        if int(conscription[side]) >= 1:
                defs.append({"id": "mob2", "name": "Genel Seferberlik", "desc": "+150 bin insan gücü (seferberlik 2)", "pp": 120})
        defs.append({"id": "prop", "name": "Propaganda Kampanyası", "desc": "Tüm birliklere +6 moral", "pp": 30})
        if _gen_count(side) < 12:
                defs.append({"id": "officer", "name": "Subay Kursu", "desc": "Yeni bir general yetiştirir", "pp": 50})
        defs.append({"id": "buyeq", "name": "Teçhizat Satın Alımı", "desc": "+30 teçhizat", "pp": 40})
        defs.append({"id": "logi", "name": "Lojistik Düzenlemesi", "desc": "30 gün boyunca +%15 ikmal", "pp": 45})
        for md in meta.get("decisions", []):
                if String(md["side"]) != SIDE_KEYS[side]:
                        continue
                var used: Dictionary = _dec_used.get(String(md["id"]), {})
                var nmax: int = int(md.get("max", 0))
                if nmax > 0 and int(used.get("n", 0)) >= nmax:
                        continue
                var req: String = String(md.get("req", ""))
                if req != "" and not _dec_req_ok(req):
                        continue
                var hold: String = String(md.get("hold", ""))
                if hold != "" and (not city_index.has(hold) or ctrl[int(city_index[hold])] != side):
                        continue
                var dd: Dictionary = {"id": String(md["id"]), "name": String(md["name"]), "desc": String(md["desc"]), "pp": int(md["pp"]), "meta": true}
                var until: int = int(used.get("until", 0))
                if hour < until:
                        dd["desc"] = "%s (hazır: %d gün sonra)" % [String(md["desc"]), int(ceil(float(until - hour) / 24.0))]
                        dd["locked"] = true
                elif bool(md.get("no_threat", false)) and hold != "" and city_index.has(hold):
                        var hp_id: int = int(city_index[hold])
                        for nb in provs[hp_id]["neighbors"]:
                                if ctrl[int(nb)] != side and ctrl[int(nb)] != 0:
                                        dd["desc"] = "%s (liman cephe hattında)" % String(md["desc"])
                                        dd["locked"] = true
                                        break
                defs.append(dd)
        return defs

func _dec_req_ok(req: String) -> bool:
        if req.begins_with("war:"):
                return neutral_state(req.substr(4)) == "war"
        if req.begins_with("date:"):
                return date_key() >= req.substr(5)
        return true

func _run_meta_decision(side: int, d: Dictionary) -> String:
        if bool(d.get("locked", false)):
                return "Henüz hazır değil"
        if float(pp[side]) < float(d["pp"]):
                return "Yetersiz siyasi güç"
        var md: Dictionary = {}
        for x in meta.get("decisions", []):
                if String(x["id"]) == String(d["id"]):
                        md = x
        pp[side] = float(pp[side]) - float(d["pp"])
        for ef in md.get("effects", []):
                _apply_effect(ef)
        var used: Dictionary = _dec_used.get(String(d["id"]), {"n": 0, "until": 0})
        used["n"] = int(used.get("n", 0)) + 1
        used["until"] = hour + int(md.get("cd", 0)) * 24
        _dec_used[String(d["id"])] = used
        if md.has("msg"):
                say(String(md["msg"]), side)
        _fr_cache.clear()
        _compute_supply()
        _update_economy_totals()
        colors_changed.emit()
        return ""

func cmd_decision(side: int, did: String) -> String:
        var d: Dictionary = {}
        for x in decision_defs(side):
                if String(x["id"]) == did:
                        d = x
                        break
        if d.is_empty():
                return "Karar bulunamadı"
        if bool(d.get("meta", false)):
                return _run_meta_decision(side, d)
        if did == "mob1" and int(conscription[side]) >= 1:
                return "Zaten uygulandı"
        if did == "mob2" and int(conscription[side]) >= 2:
                return "Zaten uygulandı"
        if float(pp[side]) < float(d["pp"]):
                return "Yetersiz siyasi güç"
        if did == "airwing" and float(sides[side]["equipment"]) < 25.0:
                return "Hava kanadı için 25 teçhizat gerekli"
        pp[side] = float(pp[side]) - float(d["pp"])
        if did == "mob1":
                manpower[side] = float(manpower[side]) + 80.0
                conscription[side] = 1
        elif did == "mob2":
                manpower[side] = float(manpower[side]) + 150.0
                conscription[side] = 2
        elif did == "prop":
                for u in divisions.values():
                        if u.side == side:
                                u.moral = min(100.0, u.moral + 6.0)
        elif did == "officer":
                var nid: int = _next_general_id()
                var names: Array = ["R. Delgado", "A. Salgado", "M. Nuñez", "J. Pradera", "L. Barcena", "E. Vigon", "F. Marquez", "C. Bernal", "P. Martin", "T. Aranda", "S. Ibarra", "V. Munoz"]
                var nm: String = names[rng.randi() % names.size()]
                var atkv: int = 1 + rng.randi() % 4
                var dfv: int = 1 + rng.randi() % 4
                generals[nid] = {"id": nid, "name": nm, "side": side, "atk": atkv, "df": dfv}
                say("Yeni general hazır: %s (S%d M%d)" % [nm, atkv, dfv], side)
        elif did == "airwing":
                sides[side]["equipment"] = float(sides[side]["equipment"]) - 25.0
                air[side] = int(air[side]) + 1
                say("Yeni hava kanadı kuruldu (toplam %d)." % int(air[side]), side)
        elif did == "buyeq":
                sides[side]["equipment"] = float(sides[side]["equipment"]) + 30.0
        elif did == "logi":
                logi_until[side] = hour + 30 * 24
                _compute_supply()
        return ""

func _score(side: int) -> float:
        var sc: float = 0.0
        for p in range(1, provs.size()):
                if ctrl[p] != side or provs[p]["blocked"]:
                        continue
                sc += 1.0
                var c: Variant = provs[p]["city"]
                if c != null:
                        sc += 3.0 * float(c["rank"])
        sc += 20.0
        return sc

# Baskent kaybedilince hukumet en iyi/en guvenli kendi sehrine tasinir (puan ve moral kaybi ile).
func _relocate_capital(side: int) -> bool:
        var fr: Dictionary = frontier_dict(side)
        var dist: Dictionary = _front_dist(side, fr)
        var old: int = int(sides[side]["capital"])
        var best: int = -1
        var bs: float = -1.0e18
        _compute_linked()
        # v0.29: once yalniz ana karadaki sehirler; cepheden uzaklik sehir buyuklugunden agir basar
        for pass_i in range(2):
                for p in range(1, provs.size()):
                        if p == old or ctrl[p] != side or provs[p]["blocked"]:
                                continue
                        var c: Variant = provs[p]["city"]
                        if c == null or not dist.has(p):
                                continue
                        if pass_i == 0 and _comp[side - 1][p] != int(_home_comp[side - 1]):
                                continue
                        var sc: float = float(c["rank"]) * 60.0 + float(dist[p]) * 40.0 - (provs[p]["label"] - provs[old]["label"]).length() * 0.02
                        if sc > bs:
                                bs = sc
                                best = p
                if best != -1:
                        break
        if best == -1:
                return false
        sides[side]["capital"] = best
        pp[side] = max(0.0, float(pp.get(side, 0.0)) * 0.6)
        for u in divisions.values():
                if u.side == side and u.alive:
                        u.moral = max(10.0, u.moral - 8.0)
        _compute_supply()
        say("Başkent düştü! Hükümet %s şehrine taşındı (siyasi güç -%%40, moral düştü)." % String(provs[best]["city"]["name"]), side)
        alert.emit("capital", "Başkent düştü! Hükümet %s şehrine taşındı." % String(provs[best]["city"]["name"]), best, side)
        return true

# Kapitulasyon icin baslangic VP havuzu: sehir rank toplami (start sahipligi).
# v0.15: yalnizca KENDI (start tarafina ait) sehirler sayilir; savasa giren tarafsizin
# sehirleri (Belcika/Hollanda) ne havuza ne isgal oranina girer — aksi halde Fransa,
# Paris elindeyken Beneluks'un dusmesiyle kapitule ediyordu (HOI4: teslimiyet kendi topragindadir).
func _vp_pools() -> Dictionary:
        var out: Dictionary = {SIDE_KEYS[REP]: 0.0, SIDE_KEYS[NAC]: 0.0}
        for p in range(1, provs.size()):
                var c = provs[p]["city"]
                if c == null:
                        continue
                var sk: String = String(start_ctrl[p])
                if sk == "POR":
                        continue
                if out.has(sk):
                        var w: float = float(_city_vp(p))
                        if p == int(_cap0.get(REP, -1)) or p == int(_cap0.get(NAC, -1)):
                                w += 10.0
                        out[sk] += w
        return out

# v0.15: tarafin kendi (baslangicta kendine ait) illerinin sayisi.
func _count_own_provinces(side: int) -> int:
        var sk: String = SIDE_KEYS[side]
        var c: int = 0
        for i in range(1, provs.size()):
                if ctrl[i] == side and String(start_ctrl[i]) == sk:
                        c += 1
        return c

func _check_neutral_capitulation() -> void:
        for tg in ["NED", "BEL"]:
                if not neutrals.has(tg):
                        continue
                var nn: Dictionary = neutrals[tg]
                if String(nn["state"]) != "war":
                        continue
                var ally: int = int(nn["ally"])
                var foe: int = other(ally)
                var n_tot: int = nn["provs"].size()
                if n_tot <= 0:
                        continue
                var n_occ: int = 0
                for np in nn["provs"]:
                        if ctrl[int(np)] == foe:
                                n_occ += 1
                var ratio: float = float(n_occ) / float(n_tot)
                var fell: bool = ratio >= (0.6 if tg == "NED" else 0.7)
                if not fell:
                        continue
                nn["state"] = "capitulated"
                var kill_list: Array = []
                for u in divisions.values():
                        if u.alive and u.nation == tg:
                                kill_list.append(u)
                for ku in kill_list:
                        _kill(ku, "%s teslim oldu" % String(nn["name"]))
                say("%s teslim oldu: %d birliği silah bıraktı. Kalan toprakları müttefikler savunuyor." % [String(nn["name"]), kill_list.size()], 0)
                _fr_cache.clear()
                _compute_supply()
                colors_changed.emit()

func _check_victory() -> void:
        if game_over:
                return
        _check_neutral_capitulation()
        _check_all_countries_capitulation()
        # HOI4 teslimiyet limiti: isgal edilen VP orani esigi asilirsa kapitulasyon.
        var capm: Dictionary = meta.get("capitulation", {})
        if not capm.is_empty():
                var pools: Dictionary = _vp_pools()
                for sdc in [REP, NAC]:
                        var tot: float = float(pools.get(SIDE_KEYS[sdc], 0.0))
                        if tot <= 0.0:
                                continue
                        var occ: float = 0.0
                        for p2 in range(1, provs.size()):
                                if ctrl[p2] != other(sdc):
                                        continue
                                var c2 = provs[p2]["city"]
                                if c2 == null:
                                        continue
                                var sk2: String = String(start_ctrl[p2])
                                if sk2 == "POR":
                                        continue   # v0.15: savasa giren tarafsizin sehirleri kapitulasyonu hizlandirmaz
                                if sk2 != SIDE_KEYS[sdc]:
                                        continue
                                var w2: float = float(_city_vp(p2))
                                if p2 == int(_cap0.get(sdc, -1)):
                                        w2 += 10.0
                                occ += w2
                        var thr: float = float(capm.get(SIDE_KEYS[sdc], 0.0))
                        if thr > 0.0 and occ / tot >= thr:
                                winner = other(sdc)
                                say("%s kapitule etti! Isgal edilen zafer noktalari direnisi kirdi (%%%d)." % [String(sides[sdc]["name"]), int(100.0 * occ / tot)], 0)
        for side in [REP, NAC]:
                var cap: int = int(sides[side]["capital"])
                if ctrl[cap] == other(side):
                        var moves: int = int(_cap_moves.get(side, 0))
                        if moves < CAPITAL_MAX_MOVES and _relocate_capital(side):
                                _cap_moves[side] = moves + 1
                        else:
                                winner = other(side)
        if winner == 0:
                var nu: int = count_units(NAC)
                var ru: int = count_units(REP)
                var minp: int = int(meta.get("min_prov", 12))
                if nu == 0 and count_provinces(NAC) < minp:
                        winner = REP
                elif ru == 0 and count_provinces(REP) < minp:
                        winner = NAC
        if winner == 0 and meta.has("collapse"):
                var cf: Dictionary = meta["collapse"]
                for sdc in [REP, NAC]:
                        # v0.15: cokus esigi yalnizca KENDI (start) illeri uzerinden — müttefik tarafsizin
                        # katilimi tepe degeri sisirip erken cokus tetiklemesin.
                        var cnt: int = _count_own_provinces(sdc)
                        _peak[sdc] = max(int(_peak.get(sdc, 0)), cnt)
                        if cf.has(SIDE_KEYS[sdc]) and hour > 24 * 20:
                                if float(cnt) < float(cf[SIDE_KEYS[sdc]]) * float(_peak[sdc]):
                                        winner = other(sdc)
                                        say("%s çöktü: direniş sona erdi (ateşkes)." % String(sides[sdc]["name"]), 0)
        if winner != 0:
                game_over = true
                say("%s savaşı kazandı!" % String(sides[winner]["name"]), 0)
                if not pending_peace_conf:
                        pending_peace_conf = true
                        var pctx: Dictionary = {
                                "winner_side": winner,
                                "winner_name": String(sides[winner]["name"]),
                                "loser_side": other(winner),
                                "loser_name": String(sides[other(winner)]["name"]),
                                "reason": "Taraflardan biri tamamen kapitüle oldu — Barış Görüşmeleri başlıyor.",
                        }
                        peace_open_calc(pctx)
                        peace_conference_ready.emit(pctx)

func _check_all_countries_capitulation() -> void:
        var war_tags: Array = []
        var cap_tags: Array = []
        for tg in diplo.keys():
                if String(diplo[tg].get("status", "")) != "savaş":
                        continue
                war_tags.append(tg)
                if bool(country_capitulated.get(tg, false)):
                        cap_tags.append(tg)
                        continue
                var cap_id: int = int(country_capitals.get(tg, 0))
                if cap_id > 0 and cap_id < ctrl.size():
                        var c_own: int = int(ctrl[cap_id])
                        var held_by_enemy: bool = (c_own == REP or c_own == NAC) and (tg != SIDE_KEYS[c_own]) and not (tg == player_country and c_own == player_side)
                        if held_by_enemy:
                                var mv: int = int(country_cap_moves.get(tg, 0))
                                if mv < CAPITAL_MAX_MOVES and _relocate_country_capital(tg):
                                        country_cap_moves[tg] = mv + 1
                var surr: int = country_surrender_progress(tg)
                if surr >= 75:
                        country_capitulated[tg] = true
                        cap_tags.append(tg)
                        var nm: String = String(diplo[tg].get("name", tg))
                        var w_key: String = player_country if player_country != "" else SIDE_KEYS[maxi(1, player_side)]
                        country_war_score[w_key] = int(country_war_score.get(w_key, 0)) + 100 + int(country_vp_totals.get(tg, 0)) * 2
                        # v0.50 (fork): kapitulasyon ganimeti — galip tarafin isgal ettigi sehirlerin
                        # stoklari ele gecer: kalan sehir rutbesi basina 10 teçhizat
                        var vic: int = 0
                        var wsid: int = int(diplo[tg].get("war_side", 0))
                        if wsid == REP:
                                vic = NAC
                        elif wsid == NAC:
                                vic = REP
                        if vic != 0:
                                var loot: float = 0.0
                                for lp in country_provs.get(tg, []):
                                        var lcty: Variant = provs[int(lp)]["city"]
                                        if lcty != null and int(ctrl[int(lp)]) == vic:
                                                loot += 10.0 * float(int(lcty["rank"]))
                                if loot > 0.0:
                                        sides[vic]["equipment"] = float(sides[vic]["equipment"]) + loot
                                        jcmd(vic, "%s'den ganimet: +%d teçhizat" % [nm, int(loot)])
                        say("%s kapitüle oldu! Zafer puanı kaybı direnişi kırdı (%%%d)." % [nm, surr], 0)
                        alert.emit("capital", "%s kapitüle oldu!" % nm, int(country_capitals.get(tg, 0)), 0)
        # Savastaki tum dusman ulkeler kapitule olduysa otomatik baris konferansina gec
        if not pending_peace_conf and war_tags.size() > 0 and cap_tags.size() == war_tags.size():
                pending_peace_conf = true
                var l_names: Array = []
                for ltg in cap_tags:
                        l_names.append(String(diplo.get(ltg, {}).get("name", ltg)))
                # v0.46.14: kazanan taraf OYUNCU degil, bu ulkeleri fiilen isgal eden taraftir
                # (kapitule ulkelerin baskentlerini kim tutuyorsa). Eskiden her zaman oyuncu
                # "kazanmis" sayiliyordu.
                var w_votes: Dictionary = {REP: 0, NAC: 0}
                for ctg2 in cap_tags:
                        var ccap: int = int(country_capitals.get(ctg2, 0))
                        if ccap > 0 and ccap < ctrl.size() and (int(ctrl[ccap]) == REP or int(ctrl[ccap]) == NAC):
                                w_votes[int(ctrl[ccap])] = int(w_votes[int(ctrl[ccap])]) + 1
                var real_winner: int = NAC if int(w_votes[NAC]) > int(w_votes[REP]) else REP
                var pctx2: Dictionary = {
                        "winner_side": real_winner,
                        "winner_name": String(sides[real_winner]["name"]),
                        "loser_tags": cap_tags,
                        "loser_name": ", ".join(l_names),
                        "reason": "Savaştaki tüm karşı ülkeler kapitüle oldu — Otomatik Barış Konferansı açılıyor.",
                }
                peace_open_calc(pctx2)
                say("Otomatik Barış Konferansı başlatıldı (%s kapitüle oldu)." % ", ".join(l_names), 0)
                peace_conference_ready.emit(pctx2)
                _emit_ended()

# ------------------------------------------------------------------ eventler
func _check_events() -> void:
        if not pending_event.is_empty():
                return
        var today: String = date_key()
        for ev in events:
                var e: Dictionary = ev
                if fired.has(e["id"]):
                        continue
                if String(e["date"]) > today:
                        continue
                if e.get("silent", false):
                        fired[e["id"]] = true
                        var opts0: Array = e["options"]
                        for ef0 in opts0[0]["effects"]:
                                _apply_effect(ef0)
                        if player_side > 0 and (e["side"] == "ALL" or e["side"] == SIDE_KEYS[player_side]):
                                say("%s" % e["title"], player_side)
                        continue
                if player_side > 0 and (e["side"] == "ALL" or e["side"] == SIDE_KEYS[player_side]):
                        fired[e["id"]] = true
                        pending_event = e
                        event_fired.emit(e)
                        return
                else:
                        fired[e["id"]] = true
                        var opts: Array = e["options"]
                        for ef in opts[0]["effects"]:
                                _apply_effect(ef)
                        say("[%s] %s" % [e["side"], e["title"]], 0)

func resolve_event(option_index: int) -> void:
        if pending_event.is_empty():
                return
        var opts: Array = pending_event["options"]
        var idx: int = clamp(option_index, 0, opts.size() - 1)
        for ef in opts[idx]["effects"]:
                _apply_effect(ef)
        pending_event = {}
        colors_changed.emit()

func _apply_effect(e: Dictionary) -> void:
        var t: String = e["t"]
        if t == "equipment":
                sides[SIDE_KEYS.find(e["side"])]["equipment"] += float(e["v"])
        elif t == "pp":
                var sdpp: int = SIDE_KEYS.find(e["side"])
                if sdpp >= 1:
                        pp[sdpp] = min(500.0, float(pp[sdpp]) + float(e["v"]))
        elif t == "manpower":
                var sdmp: int = SIDE_KEYS.find(e["side"])
                if sdmp >= 1:
                        manpower[sdmp] = min(9999.0, float(manpower[sdmp]) + float(e["v"]))
        elif t == "air":
                var sdai: int = SIDE_KEYS.find(e["side"])
                if sdai >= 1:
                        air[sdai] = min(6, int(air[sdai]) + int(e["v"]))
        elif t == "eq":
                var sdeq: int = SIDE_KEYS.find(e["side"])
                if sdeq >= 1:
                        var item: String = String(e["item"])
                        if item == "inf":
                                sides[sdeq]["equipment"] = float(sides[sdeq]["equipment"]) + float(e["v"])
                        elif eq_stock[sdeq].has(item):
                                eq_stock[sdeq][item] = float(eq_stock[sdeq][item]) + float(e["v"])
                                _refresh_air_count()
        elif t == "tech":
                var sdtc: int = SIDE_KEYS.find(e["side"])
                var br: String = String(e["branch"])
                if sdtc >= 1 and techs[sdtc].has(br) and tech_defs.has(br):
                        techs[sdtc][br] = min(int(tech_defs[br]["max"]), int(techs[sdtc][br]) + int(e["v"]))
                        if br == "doc":
                                _refresh_org(sdtc)
        elif t == "conscription":
                var sdcs: int = SIDE_KEYS.find(e["side"])
                if sdcs >= 1:
                        conscription[sdcs] = max(int(conscription[sdcs]), int(e["v"]))
        elif t == "state_build":
                var sidb: String = String(e["state"])
                if states.has(sidb):
                        var stb: Dictionary = states[sidb]
                        var kb: String = String(e["k"])
                        if kb == "civ":
                                stb["civ_b"] += int(e["v"])
                        elif kb == "mil":
                                stb["mil_b"] += int(e["v"])
                        elif kb == "infra":
                                stb["infra_b"] = min(3, int(stb["infra_b"]) + int(e["v"]))
                        elif kb == "fort":
                                stb["fort"] = min(3, int(stb["fort"]) + int(e["v"]))
                        _update_economy_totals()
        elif t == "moral":
                var sd: int = SIDE_KEYS.find(e["side"])
                for u in divisions.values():
                        if u.side == sd:
                                u.moral = clamp(u.moral + float(e["v"]), 0.0, 100.0)
        elif t == "unlock":
                var sd2: int = SIDE_KEYS.find(e["side"])
                if not sides[sd2]["trainable"].has(e["tpl"]):
                        sides[sd2]["trainable"].append(e["tpl"])
        elif t == "spawn":
                var sd3: int = SIDE_KEYS.find(e["side"])
                var pv: int = int(city_index.get(e["city"], 0))
                if pv > 0:
                        for i in range(int(e["n"])):
                                create_division(sd3, e["tpl"], pv, -1, e.get("tags", []), e["city"], 100 + i + next_div_id)
        elif t == "teleport_tag":
                var pv2: int = int(city_index.get(e["city"], 0))
                if pv2 > 0:
                        for u in divisions.values():
                                if u.tags.has(e["tag"]):
                                        prov_units[u.prov].erase(u.id)
                                        u.prov = pv2
                                        prov_units[pv2].append(u.id)
                                        u.path = []
                                        u.attack_target = -1
        elif t == "convert":
                var sd4: int = SIDE_KEYS.find(e["side"])
                var dst: Dictionary = templates[e["dst"]]
                for u in divisions.values():
                        if u.side == sd4 and u.tpl == e["src"]:
                                u.tpl = e["dst"]
                                u.org_max = float(dst["org"])
                                u.hp_max = float(dst["hp"])
                                u.atk = float(dst["atk"])
                                u.df = float(dst["df"])
                                u.org = min(u.org, u.org_max)
        elif t == "capital":
                var sdc: int = SIDE_KEYS.find(String(e["side"]))
                var pcap: int = int(city_index.get(e["city"], 0))
                if sdc >= 1 and pcap > 0:
                        sides[sdc]["capital"] = pcap
                        _compute_supply()
                        say("Başkent taşındı: %s" % String(e["city"]), sdc)
        elif t == "sea":
                var rid: String = String(e["region"])
                if sea_regions.has(rid):
                        var cvv: int = max(0, SIDE_KEYS.find(String(e["side"])))
                        sea_regions[rid]["control"] = cvv
                        if cvv >= 1:
                                say("%s: deniz kontrolü %s'de." % [sea_region_name(rid), sides[cvv]["name"]], 0)
        elif t == "declare_war":
                if neutrals.has(String(e["tag"])):
                        _declare_war(String(e["tag"]), SIDE_KEYS.find(String(e.get("by", "NAC"))))
        elif t == "log":
                say(String(e["text"]), 0)

# ------------------------------------------------------------------ deniz nakliyesi (v0.6)
func sea_control_of(rid: String) -> int:
        if sea_regions.has(rid):
                return int(sea_regions[rid]["control"])
        return 0

func sea_region_name(rid: String) -> String:
        if sea_regions.has(rid):
                return String(sea_regions[rid]["name"])
        return rid

func transport_targets(prov: int, side: int) -> Array:
        var out: Array = []
        for l in sea_links:
                var dest: int = -1
                if int(l["a"]) == prov:
                        dest = int(l["b"])
                elif int(l["b"]) == prov:
                        dest = int(l["a"])
                else:
                        continue
                var ctl: int = sea_control_of(String(l["region"]))
                var ok: bool = true
                var why: String = ""
                var hrs: float = float(l["hours"])
                if ctl != 0 and ctl != side:
                        ok = false
                        why = "%s düşman kontrolünde" % sea_region_name(String(l["region"]))
                elif ctl == 0:
                        hrs *= float(bal.get("sea_contested_mult", 1.8))
                if provs[dest]["blocked"]:
                        ok = false
                        why = "Liman erişilemez"
                out.append({"dest": dest, "region": String(l["region"]), "hours": int(ceil(hrs)), "ok": ok, "why": why,
                        "landing": ctrl[dest] != side or enemy_present(dest, side)})
        return out

func _sea_key(a: int, b: int) -> String:
        return "%d_%d_%d" % [min(a, b), max(a, b), int(hour / 24)]

func cmd_transport(unit_ids: Array, dest: int) -> Dictionary:
        var n: int = 0
        var reasons: Dictionary = {}
        var cap: int = int(bal.get("sea_cap", 3))
        for id in unit_ids:
                if not divisions.has(id):
                        continue
                var u: Division = divisions[id]
                if u.embarked or not u.alive:
                        continue
                var found: Dictionary = {}
                for t in transport_targets(u.prov, u.side):
                        if int(t["dest"]) == dest:
                                found = t
                                break
                if found.is_empty():
                        reasons["Oradan o limana deniz yolu yok"] = true
                        continue
                if not found["ok"]:
                        reasons[String(found["why"])] = true
                        continue
                if ctrl[u.prov] != u.side:
                        reasons["Kalkış limanı sizin kontrolünüzde değil"] = true
                        continue
                var key: String = _sea_key(u.prov, dest)
                if int(sea_used.get(key, 0)) >= cap:
                        reasons["Gemi kapasitesi doldu (günde %d birlik)" % cap] = true
                        continue
                sea_used[key] = int(sea_used.get(key, 0)) + 1
                _embark(u, dest, int(found["hours"]))
                n += 1
        var msg: String = ""
        if n == 0:
                msg = "Nakliye yapılamadı: " + ", ".join(reasons.keys())
        elif not reasons.is_empty():
                msg = "%d birlik denize açıldı; kalanlar: %s" % [n, ", ".join(reasons.keys())]
        else:
                msg = "%d birlik denize açıldı: %s" % [n, provs[dest]["name"]]
        return {"n": n, "msg": msg}

func _embark(u: Division, dest: int, hrs: int) -> void:
        u.support_target = -1
        prov_units[u.prov].erase(u.id)
        u.embarked = true
        u.path = []
        u.attack_target = -1
        u.progress = 0.0
        u.hold = false   # v0.50: denize acilan birlik nobetten cikar
        transits.append({"id": u.id, "from": u.prov, "dest": dest, "depart": hour, "arrive": hour + max(1, hrs)})

func _process_transits() -> void:
        var i: int = 0
        while i < transits.size():
                var t: Dictionary = transits[i]
                if int(t["arrive"]) > hour:
                        i += 1
                        continue
                transits.remove_at(i)
                var id: int = int(t["id"])
                if not divisions.has(id):
                        continue
                var u: Division = divisions[id]
                u.embarked = false
                var dest: int = int(t["dest"])
                u.prov = dest
                prov_units[dest].append(u.id)
                u.entrench = 0.0
                var hostile: bool = ctrl[dest] != u.side or enemy_present(dest, u.side)
                if hostile:
                        u.org = max(0.0, u.org - u.org_max * float(bal.get("landing_org_loss", 0.25)))
                if enemy_present(dest, u.side):
                        u.attack_target = dest
                say("%s karaya çıktı: %s" % [String(u.name).split(" (")[0], provs[dest]["name"]], u.side)


func _ai_protect_capital(side: int) -> void:
        for gid in cap_guard.keys():
                if not divisions.has(gid) or divisions[gid].side == side:
                        cap_guard.erase(gid)
        var cap: int = int(sides[side]["capital"])
        if cap <= 0 or cap >= provs.size() or ctrl[cap] != side or provs[cap]["blocked"]:
                return
        var foe: int = other(side)
        # Baskente 2 il yakininda dusman var mi?
        var threat: bool = false
        var seen: Dictionary = {cap: 0}
        var q: Array = [cap]
        var h: int = 0
        while h < q.size():
                var cur: int = int(q[h])
                h += 1
                var d: int = int(seen[cur])
                if d > 0 and (ctrl[cur] == foe or enemy_present(cur, side)):
                        threat = true
                        break
                if d >= 2:
                        continue
                for nb in provs[cur]["neighbors"]:
                        var nbi: int = int(nb)
                        if not seen.has(nbi) and not provs[nbi]["blocked"]:
                                seen[nbi] = d + 1
                                q.append(nbi)
        if not threat:
                return
        var target_gar: int = 3
        var have: int = 0
        for uid in prov_units[cap]:
                if divisions.has(int(uid)):
                        var u0 = divisions[int(uid)]
                        if u0.alive and u0.side == side and not u0.embarked:
                                have += 1
                                var gu = u0
                                if have <= 3:
                                        cap_guard[gu.id] = true
                                        line_manual[gu.id] = true
        for u in divisions.values():
                if u.alive and u.side == side and not u.embarked and not u.path.is_empty() and int(u.path[u.path.size() - 1]) == cap:
                        have += 1
                        var gu = u
                        if have <= 3:
                                cap_guard[gu.id] = true
                                line_manual[gu.id] = true
        if have >= target_gar:
                return
        var need: int = target_gar - have
        var cands: Array = []
        for u2 in divisions.values():
                if not u2.alive or u2.side != side or u2.embarked or u2.routed or u2.prov == cap:
                        continue
                if u2.attack_target != -1 or u2.support_target != -1 or u2.pocketed or u2.nation != "" or off_units.has(u2.id):
                        continue
                if u2.org < u2.org_max * 0.35:
                        continue
                # Bulundugu ili tamamen bosaltma (baskent yakini haric tek birlik kalmasin)
                var same: int = 0
                for fid in prov_units[u2.prov]:
                        if divisions.has(int(fid)):
                                var fd = divisions[int(fid)]
                                if fd.alive and fd.side == side:
                                        same += 1
                if same < 2:
                        continue
                var path: Array = find_path(u2.prov, cap, side, true)
                if path.is_empty() or path.size() > 5:
                        continue
                cands.append([path.size(), u2, path])
        cands.sort_custom(func(a, b): return int(a[0]) < int(b[0]))
        for i in range(mini(need, cands.size())):
                var uc = cands[i][1]
                uc.path = cands[i][2]
                uc.progress = 0.0
                uc.attack_target = -1
                uc.support_target = -1
                line_manual[uc.id] = true
                cap_guard[uc.id] = true

func _ai_exploit(side: int) -> void:
        if ai_hold_fire():
                return
        var sent: int = 0
        for p in range(1, provs.size()):
                if sent >= 6:
                        break
                if ctrl[p] != other(side) or provs[p]["blocked"]:
                        continue
                var foes: int = 0
                for fid in prov_units[p]:
                        if divisions.has(fid) and divisions[fid].side != side:
                                foes += 1
                if foes > 1:
                        continue
                var free: Array = []
                for nb in provs[p]["neighbors"]:
                        if ctrl[int(nb)] != side:
                                continue
                        var here: Array = []
                        for uid in prov_units[int(nb)]:
                                if not divisions.has(uid):
                                        continue
                                var u: Division = divisions[uid]
                                if u.side == side and u.alive and u.path.is_empty() and u.attack_target == -1 and u.support_target == -1 and not off_units.has(uid):
                                        here.append(uid)
                        free.append_array(here.slice(maxi(1, int(provs[int(nb)]["bunk"]))))
                if free.size() >= 1 + 3 * foes:
                        var go: Array = free.slice(0, 2 + 3 * foes)
                        cmd_move(go, p)
                        for gid in go:
                                line_manual[gid] = true
                        sent += 1

# v0.50 (fork): YZ insan gucunu takviyeye kalsin; bosta >= 8 tumeni varken yenisini egitmesin.
func _ai_may_train(side: int) -> bool:
        if game_over:
                return false
        var cap: int = int(meta.get("ai_train_cap", {}).get(SIDE_KEYS[side], 0))
        if cap > 0 and int(trained_total.get(side, 0)) >= cap:
                return false
        var start: float = float(meta.get("manpower", {}).get(SIDE_KEYS[side], 180.0 if side == REP else 150.0))
        if float(manpower.get(side, 0.0)) < start * 0.25:
                return false   # insan gucu tabana dusmus: takviye oncelikli
        var in_line: Dictionary = DefenseScript.unit_lines(self)
        var idle: int = 0
        for u in divisions.values():
                if u.side != side or u.nation != "" or not u.alive or u.embarked or in_line.has(u.id) or off_units.has(u.id) or u.hold:
                        continue
                var near_foe: bool = false
                for nb in provs[u.prov]["neighbors"]:
                        if int(ctrl[int(nb)]) == other(side):
                                near_foe = true
                                break
                if not near_foe:
                        idle += 1
        return idle < 8

# v0.50 (fork): YZ'nin ordusuz tumenleri (yeni egitilenler her zaman army=-1 dogar) en kucuk
# orduya katilir. Eskiden bu tumenler savunma havuzuna dusuyor ama HICBIR taarruz planina
# giremiyordu — ordu anahtarli plan sistemi onlari goruyordu. Yarma asamasinda (faz <= 1)
# mızrak koluna -8 agirlik ile oncelik verilir.
func _ai_assign_armies(side: int) -> void:
        var sizes: Dictionary = {}
        for aid in armies.keys():
                if int(armies[aid]["side"]) == side and army_nation(int(aid)) == "":
                        sizes[int(aid)] = 0
        if sizes.is_empty():
                return
        var loose: Array = []
        for u in divisions.values():
                if u.side != side or u.nation != "" or not u.alive or u.embarked:
                        continue
                if sizes.has(u.army):
                        sizes[u.army] += 1
                else:
                        loose.append(u)
        var spear: Array = meta.get("ai_strategy", {}).get("spear", []) if side == aggressor_side() else []
        for u2 in loose:
                var best: int = -1
                var low: float = 1.0e9
                for a in sizes.keys():
                        var score: float = float(sizes[a])
                        if int(ai_strat.get("phase", 0)) <= 1 and spear.has(String(armies[a].get("key", ""))):
                                score -= 8.0   # yarma kolu once dolar
                        if score < low:
                                low = score
                                best = int(a)
                if best != -1:
                        u2.army = best
                        sizes[best] += 1

func _ai_daily() -> void:
        if game_over:
                return
        for side in [REP, NAC]:
                if side == player_side:
                        continue
                var cheapest: String = ""
                var cc: float = 1.0e9
                for tpl in sides[side]["trainable"]:
                        if train_eq_type(tpl) != "inf":
                                continue
                        var c: float = float(templates[tpl]["cost"])
                        if c < cc:
                                cc = c
                                cheapest = tpl
                # v0.50 (fork): YZ egitim disiplini — insan gucu tabani, senaryo esigi ve bostaki
                # birlik sayisi dolmadan yeni tumen egitmez (eskiden kosulsuz egiyordu)
                if _ai_may_train(side):
                        if cheapest != "" and float(sides[side]["equipment"]) >= cc + 12.0 and sides[side]["train"].size() < 3:
                                cmd_queue_train(side, cheapest)
                        for tpl2 in sides[side]["trainable"]:
                                var eq2: String = train_eq_type(tpl2)
                                if eq2 == "inf":
                                        continue
                                if float(eq_stock[side].get(eq2, 0.0)) >= float(templates[tpl2]["cost"]) + 2.0 and sides[side]["train"].size() < 4 and rng.randf() < 0.4:
                                        cmd_queue_train(side, tpl2)
                                        break
                _ai_diplomacy(side)
                if sides[side]["queue"].size() < 3:
                        var fsid: String = _ai_fort_state(side)
                        if fsid != "" and rng.randf() < 0.5:
                                cmd_queue_build(side, fsid, "fort")
                        var keys: Array = _shuffled(states.keys())
                        for sid in keys:
                                if ctrl[int(states[sid]["center"])] != side:
                                        continue
                                var kinds: Array = _shuffled(["mil", "civ", "infra", "fort", "air"])
                                var ok: bool = false
                                for k in kinds:
                                        if cmd_queue_build(side, sid, k) == "":
                                                ok = true
                                                break
                                if ok:
                                        break
                _ai_assign_armies(side)   # v0.50: ordusuz (yeni egitilen) tumenler bir orduya katilir — yoksa taarruza hic alinmiyordu
                DefenseScript.ai_plan(self, side)
                _ai_protect_capital(side)
                _ai_exploit(side)
                OffenseScript.ai_plan(self, side)   # v0.24: rakip de taarruz eder
                _ai_fill_gaps(side)
                _ai_production(side)
                _ai_air(side)
                _ai_nation(side)
        # v0.33: Benelüks ordulari oyuncu hangi taraf olursa olsun kendi komutanliginda
        for tg in neutrals.keys():
                if String(neutrals[tg]["state"]) == "war":
                        var ally: int = int(neutrals[tg]["ally"])
                        DefenseScript.ai_plan(self, ally, String(tg))
                        OffenseScript.ai_plan(self, ally, String(tg))


func _ai_fill_gaps(side: int) -> void:
        # Fırsatçı ilerleme: savunmasız (0 birlikli) komşu düşman iline 1 birlikle sark
        var sent: int = 0
        var foe: int = other(side)
        var picked_targets: Dictionary = {}
        for u in divisions.values():
                if sent >= 4:
                        break
                if u.side != side or u.nation != "" or not u.alive or u.embarked or u.routed:
                        continue
                if off_units.has(u.id) or line_manual.has(u.id) or ai_hold_fire() or garrison_hold(u):
                        continue
                if not u.path.is_empty() or u.attack_target != -1 or u.support_target != -1:
                        continue
                if u.org < u.org_max * 0.50:
                        continue
                # Bulunduğu ili tamamen boş bırakmasın
                var stay_n: int = 0
                for fid in prov_units[u.prov]:
                        var fd = divisions[int(fid)]
                        if fd.alive and fd.side == side and fd.path.is_empty() and fd.attack_target == -1:
                                stay_n += 1
                # v0.43: dusman komsulu dar kiyi/koridor bogazlarinda (orn. Lahey) en az 2 birlik kalsin
                var threatened: bool = false
                for nb0 in provs[u.prov]["neighbors"]:
                        var nbi: int = int(nb0)
                        if ctrl[nbi] == foe and enemy_present(nbi, side):
                                threatened = true
                                break
                if stay_n < (3 if threatened else 2):
                        continue
                for nb in provs[u.prov]["neighbors"]:
                        var t: int = int(nb)
                        if picked_targets.has(t):
                                continue
                        if ctrl[t] != foe or provs[t]["blocked"]:
                                continue
                        # savunan YZ yalniz kaybettigi yeri geri alir (v0.24 kurali)
                        if aggressor_side() > 0 and side != aggressor_side() and not originally_owned(t, side):
                                continue
                        if enemy_present(t, side):
                                continue
                        u.path = [t]
                        u.progress = 0.0
                        u.attack_target = -1
                        picked_targets[t] = true
                        sent += 1
                        break

func _ai_nation(side: int) -> void:
        var sk: String = SIDE_KEYS[side]
        var f: Dictionary = focus_active[side]
        if f.is_empty():
                var list: Array = focus_tree.get(sk, [])
                for fd in list:
                        var fid: String = String(fd["id"])
                        if not focus_done[side].has(fid) and focus_available(side, fid) == "":
                                cmd_start_focus(side, fid)
                                break
        if research[side].is_empty():
                var order: Array = ["ind", "inf", "doc", "art", "arm"]
                for br in order:
                        if int(techs[side][br]) < int(tech_defs[br]["max"]):
                                cmd_start_research(side, String(br))
                                break
        var mp: float = float(manpower[side])
        for d in decision_defs(side):
                var did: String = String(d["id"])
                if did == "mob1" and mp > 100.0:
                        continue
                if did == "mob2" and mp > 150.0:
                        continue
                if did == "officer" and rng.randf() > 0.2:
                        continue
                if did == "buyeq" and rng.randf() > 0.25:
                        continue
                if did == "prop" and rng.randf() > 0.35:
                        continue
                if did == "logi" and rng.randf() > 0.3:
                        continue
                if did == "airwing" and int(air[side]) >= 3:
                        continue
                if bool(d.get("locked", false)):
                        continue
                if bool(d.get("meta", false)) and rng.randf() > 0.5:
                        continue
                var err: String = cmd_decision(side, did)
                if err == "" and float(pp[side]) < 50.0:
                        break

# ------------------------------------------------------------------ kaydet / yukle
func has_save() -> bool:
        return FileAccess.file_exists(save_path())

func save_game() -> bool:
        if player_side == 0:
                return false   # v0.44: izleyici modu oyuncunun kaydini ezmez
        if not pending_event.is_empty():
                return false
        var ca: Array = []
        for v in ctrl:
                ca.append(v)
        var us: Array = []
        for u in divisions.values():
                if not u.alive:
                        continue
                us.append({"id": u.id, "name": u.name, "side": u.side, "tpl": u.tpl, "org": u.org, "org_max": u.org_max, "hp": u.hp,
                        "hp_max": u.hp_max, "moral": u.moral, "atk": u.atk, "df": u.df, "speed": u.speed, "sup_use": u.sup_use, "prov": u.prov,
                        "path": u.path.duplicate(), "progress": u.progress, "attack_target": u.attack_target, "support_target": u.support_target, "nation": u.nation, "army": u.army, "tags": u.tags.duplicate(),
                        "routed": u.routed, "supply": u.supply, "pocketed": u.pocketed, "last_fight": u.last_fight,
                        "entrench": u.entrench, "embarked": u.embarked, "hold": u.hold})
        var ar: Array = []
        for a in armies.values():
                ar.append(a)
        var sd: Dictionary = {}
        for s in [REP, NAC]:
                # v0.46.14: taraf adi/renk de kayda gitsin ("ülkeyle başla" sonrasi yuklemede geri gelsin)
                var scol: Color = sides[s]["color"]
                sd[str(s)] = {"equipment": sides[s]["equipment"], "trainable": sides[s]["trainable"].duplicate(), "queue": sides[s]["queue"].duplicate(true), "train": sides[s]["train"].duplicate(true),
                        "name": String(sides[s]["name"]), "color": [scol.r, scol.g, scol.b]}
        var stt: Dictionary = {}
        for sid in states.keys():
                var st: Dictionary = states[sid]
                stt[sid] = {"civ_b": st["civ_b"], "mil_b": st["mil_b"], "infra_b": st["infra_b"], "fort": st["fort"], "stock": st["stock"].duplicate(), "airf": st["airf"], "bomb_ind": st["bomb_ind"], "bomb_inf": st["bomb_inf"]}
        var gs: Array = []
        for g in generals.values():
                gs.append({"id": int(g["id"]), "name": String(g["name"]), "side": SIDE_KEYS[int(g["side"])], "atk": int(g["atk"]), "df": int(g["df"])})
        var nat: Dictionary = {"pp": pp, "manpower": manpower, "air": air, "conscription": conscription, "techs": techs,
                "research": research, "focus_active": focus_active, "focus_done": focus_done, "logi_until": logi_until, "winner": winner}
        var sea_ctl: Dictionary = {}
        for rid in sea_regions.keys():
                sea_ctl[rid] = int(sea_regions[rid]["control"])
        var sea_state: Dictionary = {"control": sea_ctl, "transits": transits.duplicate(true), "capitals": {"1": int(sides[REP]["capital"]), "2": int(sides[NAC]["capital"])}, "cap_moves": {"1": int(_cap_moves.get(REP, 0)), "2": int(_cap_moves.get(NAC, 0))}}
        var prod_s: Dictionary = {}
        for ps in prod.keys():
                prod_s[str(ps)] = prod[ps]
        var eq_s: Dictionary = {}
        for es in eq_stock.keys():
                eq_s[str(es)] = eq_stock[es]
        var d: Dictionary = {"v": 4, "hour": hour, "player": player_side, "next_div": next_div_id, "next_army": next_army_id, "ctrl": ca,
                "divisions": us, "armies": ar, "sides": sd, "states": stt, "weather": weather, "fired": fired, "generals": gs, "nation": nat, "sea": sea_state,
                "prod": prod_s, "eq": eq_s, "wings": air_wings.values(), "next_wing": next_wing_id,
                "lines": DefenseScript.serialize(self), "next_line": next_line_id, "line_free": line_free.keys(),
"line_manual": line_manual.keys(), "offenses": OffenseScript.serialize(self), "diplo": diplo, "world_tension": world_tension, "war_started": war_started, "player_country": player_country, "journal": journal, "country_capitals": country_capitals, "country_cap_moves": country_cap_moves, "country_capitulated": country_capitulated, "country_war_score": country_war_score, "pending_peace_conf": pending_peace_conf,
                "ai_strat": ai_strat, "trained": trained_total}
        var neu: Dictionary = {}
        for tg in neutrals.keys():
                neu[tg] = String(neutrals[tg]["state"])
        d["neutrals"] = neu
        d["dec"] = _dec_used
        # v0.46.14: kayitta kaybolan durumlar — isgal dusus saati (96 s ikmal grasi), baskent
        # muhafizlari, baris konferansi puani/talepleri ve ulkeye ozel odak agaci.
        d["capt_at"] = capt_at
        d["annex"] = annex_provs   # v0.49: ilhak edilen iller
        d["cap_guard"] = cap_guard.keys()
        d["peace"] = {"score": peace_score, "demands": peace_demands, "ctx": peace_context}
        if player_country != "" and focus_tree.has(player_country):
                d["focus_tree_player"] = focus_tree[player_country]
        var pk: Dictionary = {}
        for sk in _peak.keys():
                pk[str(sk)] = int(_peak[sk])
        d["peak"] = pk
        var f := FileAccess.open(save_path(), FileAccess.WRITE)
        if f == null:
                return false
        f.store_string(JSON.stringify(d))
        f.close()
        return true

func load_game() -> bool:
        if not has_save():
                return false
        var parsed = JSON.parse_string(FileAccess.get_file_as_string(save_path()))
        if typeof(parsed) != TYPE_DICTIONARY:
                return false
        var d: Dictionary = parsed
        hour = int(d["hour"])
        player_side = int(d["player"])
        next_div_id = int(d["next_div"])
        next_army_id = int(d["next_army"])
        var ca: Array = d["ctrl"]
        for i in range(min(ca.size(), ctrl.size())):
                ctrl[i] = int(ca[i])
        for tg0 in neutrals.keys():
                neutrals[tg0]["state"] = "neutral"
        if d.has("neutrals"):
                for tg in d["neutrals"].keys():
                        if neutrals.has(tg):
                                neutrals[tg]["state"] = String(d["neutrals"][tg])
        _apply_neutral_blocking()
        _dec_used = d.get("dec", {})
        _peak = {}
        for pk in d.get("peak", {}).keys():
                _peak[int(pk)] = int(d["peak"][pk])
        for lst in prov_units:
                lst.clear()
        divisions.clear()
        for ud in d["divisions"]:
                var u := Division.new()
                u.id = int(ud["id"])
                u.name = ud["name"]
                u.side = int(ud["side"])
                u.tpl = ud["tpl"]
                u.org = float(ud["org"])
                u.org_max = float(ud["org_max"])
                u.hp = float(ud["hp"])
                u.hp_max = float(ud["hp_max"])
                u.moral = float(ud["moral"])
                u.atk = float(ud["atk"])
                u.df = float(ud["df"])
                u.speed = float(ud["speed"])
                u.sup_use = float(ud["sup_use"])
                u.prov = int(ud["prov"])
                for x in ud["path"]:
                        u.path.append(int(x))
                u.progress = float(ud["progress"])
                u.attack_target = int(ud["attack_target"])
                u.support_target = int(ud.get("support_target", -1))
                u.nation = String(ud.get("nation", ""))
                if u.nation == "":   # eski kayit: etiketten anla
                        for tg in ud["tags"]:
                                if neutrals.has(String(tg)):
                                        u.nation = String(tg)
                u.army = int(ud["army"])
                for x in ud["tags"]:
                        u.tags.append(x)
                u.routed = bool(ud["routed"])
                u.supply = float(ud["supply"])
                u.pocketed = bool(ud["pocketed"])
                u.last_fight = int(ud["last_fight"])
                u.entrench = float(ud.get("entrench", 0.0))
                u.embarked = bool(ud.get("embarked", false))
                u.hold = bool(ud.get("hold", false))
                divisions[u.id] = u
                if not u.embarked:
                        prov_units[u.prov].append(u.id)
        armies = {}
        for a in d["armies"]:
                var ad: Dictionary = a
                var aside: int = int(ad["side"])
                armies[int(ad["id"])] = {"id": int(ad["id"]), "name": ad["name"], "side": aside, "general": int(ad["general"]),
                        "color": ad.get("color", next_color(aside)), "atk_on": bool(ad.get("atk_on", false)),
                        "verdict": int(ad.get("verdict", VERDICT_NONE)), "stance": clampi(int(ad.get("stance", 1)), 0, 2), "pockets": bool(ad.get("pockets", false)), "sich_cd": int(ad.get("sich_cd", 0)), "key": String(ad.get("key", ""))}
                var nat_tag: String = String(ad.get("nation", ad.get("owner_country", "")))
                if nat_tag == "":
                        for du in divisions.values():
                                if du.army == int(ad["id"]) and du.nation != "":
                                        nat_tag = du.nation
                                        break
                armies[int(ad["id"])]["nation"] = nat_tag
        next_line_id = int(d.get("next_line", 1))
        DefenseScript.deserialize(self, d.get("lines", []))
        line_free = {}
        for lf in d.get("line_free", []):
                line_free[int(lf)] = true
        line_manual = {}
        for lm in d.get("line_manual", []):
                line_manual[int(lm)] = true
        OffenseScript.deserialize(self, d.get("offenses", []))
        # v0.50: stratejik faz + egitim sayaci geri yukle (korridor anahtarlari JSON'ta string'e duser -> int)
        ai_strat = {}
        var astr: Dictionary = d.get("ai_strat", {})
        for k2 in astr.keys():
                var v2: Variant = astr[k2]
                if k2 == "corridor" and typeof(v2) == TYPE_DICTIONARY:
                        var corr: Dictionary = {}
                        for ck in v2.keys():
                                corr[int(ck)] = bool(v2[ck])
                        ai_strat["corridor"] = corr
                else:
                        ai_strat[k2] = v2
        trained_total = {}
        for tk in d.get("trained", {}).keys():
                trained_total[int(tk)] = int(d["trained"][tk])
        journal = d.get("journal", [])
        jbat = {}
        jprev = ctrl.duplicate()
        _fr_cache.clear()
        for k in d["sides"].keys():
                var s: int = int(k)
                var sv: Dictionary = d["sides"][k]
                sides[s]["equipment"] = float(sv["equipment"])
                sides[s]["trainable"] = sv["trainable"]
                sides[s]["queue"] = sv["queue"]
                sides[s]["train"] = sv["train"]
                if sv.has("name"):
                        sides[s]["name"] = String(sv["name"])
                if sv.has("color"):
                        var cl: Array = sv["color"]
                        sides[s]["color"] = Color(float(cl[0]), float(cl[1]), float(cl[2]))
        for sid in d["states"].keys():
                if states.has(sid):
                        var sv2: Dictionary = d["states"][sid]
                        states[sid]["civ_b"] = int(sv2["civ_b"])
                        states[sid]["mil_b"] = int(sv2["mil_b"])
                        states[sid]["infra_b"] = int(sv2["infra_b"])
                        states[sid]["fort"] = int(sv2["fort"])
                        states[sid]["stock"] = sv2["stock"]
                        states[sid]["airf"] = int(sv2.get("airf", states[sid].get("airf", 0)))
                        states[sid]["bomb_ind"] = float(sv2.get("bomb_ind", 0.0))
                        states[sid]["bomb_inf"] = float(sv2.get("bomb_inf", 0.0))
        weather = d["weather"]
        world_tension = float(d.get("world_tension", 0.0))
        war_started = bool(d.get("war_started", false))
        if d.has("country_capitals"):
                country_capitals = d["country_capitals"]
        if d.has("country_cap_moves"):
                country_cap_moves = d["country_cap_moves"]
        if d.has("country_capitulated"):
                country_capitulated = d["country_capitulated"]
        if d.has("country_war_score"):
                country_war_score = d["country_war_score"]
        pending_peace_conf = bool(d.get("pending_peace_conf", false))
        player_country = String(d.get("player_country", ""))
        # v0.46.14: kayitta kaybolan durumlarin geri yuklenmesi
        capt_at = {}
        if d.has("capt_at"):
                for ck in d["capt_at"].keys():
                        capt_at[int(ck)] = int(d["capt_at"][ck])
        annex_provs = {}
        if d.has("annex"):
                for ak2 in d["annex"].keys():
                        annex_provs[int(ak2)] = int(d["annex"][ak2])
        cap_guard = {}
        if d.has("cap_guard"):
                for gk in d["cap_guard"]:
                        cap_guard[int(gk)] = true
        if d.has("peace"):
                peace_score = int(d["peace"].get("score", 0))
                peace_demands = d["peace"].get("demands", [])
                peace_context = d["peace"].get("ctx", {})
        if d.has("focus_tree_player"):
                focus_tree["REP"] = d["focus_tree_player"]
        if d.has("diplo"):
                diplo = d["diplo"]
        else:
                _init_diplo()
        if d.has("prod"):
                prod = {}
                for pk in d["prod"].keys():
                        var prl: Dictionary = {}
                        for tt in EQ_TYPES:
                                prl[tt] = {"f": int(d["prod"][pk][tt]["f"]), "eff": float(d["prod"][pk][tt]["eff"])}
                        prod[int(pk)] = prl
                eq_stock = {}
                for ek in d["eq"].keys():
                        var eqd: Dictionary = {}
                        for tt2 in d["eq"][ek].keys():
                                eqd[tt2] = float(d["eq"][ek][tt2])
                        eq_stock[int(ek)] = eqd
                air_wings = {}
                for wv in d.get("wings", []):
                        var wid2: int = int(wv["id"])
                        air_wings[wid2] = {"id": wid2, "side": int(wv["side"]), "type": String(wv["type"]), "planes": int(wv["planes"]), "base": String(wv["base"]), "region": String(wv["region"]), "mission": String(wv["mission"]), "exp": float(wv["exp"]), "lost": int(wv.get("lost", 0))}
                next_wing_id = int(d.get("next_wing", 1))
                _refresh_air_count()
        else:
                _init_production()
        fired = d["fired"]
        transits = []
        if d.has("sea"):
                var sv3: Dictionary = d["sea"]
                for rid2 in sv3["control"].keys():
                        if sea_regions.has(rid2):
                                sea_regions[rid2]["control"] = int(sv3["control"][rid2])
                for trn_ in sv3["transits"]:
                        transits.append({"id": int(trn_["id"]), "from": int(trn_["from"]), "dest": int(trn_["dest"]), "depart": int(trn_["depart"]), "arrive": int(trn_["arrive"])})
                if sv3.has("capitals"):
                        for ck in sv3["capitals"].keys():
                                sides[int(ck)]["capital"] = int(sv3["capitals"][ck])
                        _cap_moves = {}
                        for mk in sv3.get("cap_moves", {}).keys():
                                _cap_moves[int(mk)] = int(sv3["cap_moves"][mk])
        pending_event = {}
        battles_now.clear()
        if d.has("generals"):
                generals.clear()
                for g in d["generals"]:
                        var sdn: int = SIDE_KEYS.find(String(g["side"]))
                        if sdn < 1:
                                continue
                        generals[int(g["id"])] = {"id": int(g["id"]), "name": String(g["name"]), "side": sdn, "atk": int(g["atk"]), "df": int(g["df"])}
        if d.has("nation"):
                var nt: Dictionary = d["nation"]
                for key in ["pp", "manpower", "air", "conscription", "techs", "research", "focus_active", "focus_done", "logi_until"]:
                        if nt.has(key):
                                var src: Dictionary = nt[key]
                                var dst: Dictionary = {}
                                for k in src.keys():
                                        dst[int(k)] = src[k]
                                if key == "pp":
                                        pp = dst
                                elif key == "manpower":
                                        manpower = dst
                                elif key == "air":
                                        air = dst
                                elif key == "conscription":
                                        conscription = dst
                                elif key == "techs":
                                        techs = dst
                                elif key == "research":
                                        research = dst
                                elif key == "focus_active":
                                        focus_active = dst
                                elif key == "focus_done":
                                        focus_done = dst
                                elif key == "logi_until":
                                        logi_until = dst
                winner = int(nt.get("winner", 0))
        for side in [REP, NAC]:
                if not pp.has(side):
                        pp[side] = 0.0
                if not manpower.has(side):
                        manpower[side] = 100.0
                if not air.has(side):
                        air[side] = 0
                if not conscription.has(side):
                        conscription[side] = 0
                if not techs.has(side):
                        techs[side] = {"inf": 0, "art": 0, "arm": 0, "ind": 0, "doc": 0}
                if not research.has(side):
                        research[side] = {}
                if not focus_active.has(side):
                        focus_active[side] = {}
                if not focus_done.has(side):
                        focus_done[side] = {}
                if not logi_until.has(side):
                        logi_until[side] = -1000
        _compute_linked()
        _compute_supply()
        _apply_supply_to_units(true)
        colors_changed.emit()
        _palette_dirty = true   # v0.48: kayit yuklemesi ctrl'yu toptan degistirdi
        hard_invalidate_front()   # v0.48: + cephe onbellegi aninda dususun
        _fr_epoch += 1
        return true
