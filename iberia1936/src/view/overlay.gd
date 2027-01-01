extends Node2D
## Harita ustu cizim (HOI4 tarzi savas gorselleri):
## - Gercek il sinirini izleyen ulusal cephe hatti: REP-NAC cephesi kesikli kirmizi.
## - Hareket yollari: il merkezlerinden kivrilmis, ok uclu, uzerinde kayan kiris animasyonu olan cizgiler.
## - v0.20: savas plani cizimleri (ordu hatlari, taarruz oklari, kanat isaretleri) kaldirildi; yeni savas sistemiyle gelecek.
## - Yuzdelik muharebe HUD'i: kilic isareti + saldiri/savunma renkli cubuk + yuzde.
## - Birlik sayaclari: tunc cerceve, org cubugu, siper (entrenchment) pimleri.

var world
var view
var font: Font
var inv: float = 1.0
var tsec: float = 0.0

# --- cephe hatti onbellek (harita uzayinda cizgi ciftleri)
var _front_dirty: bool = true
var _counter_hits: Array = []   # v0.33: [[Rect2 (harita), il]] -- ordu dokunusu yalniz sayac ustunde
var _front_last_ms: int = 0
var _dash_segs := PackedVector2Array()
# savunma hatlari (v0.21)
const MOVE_ARROW := Color(1.0, 0.88, 0.25)
const ATK_ARROW := Color(0.95, 0.22, 0.18)
const SUPPORT_ARROW := Color(0.25, 0.62, 1.0)
const LINE_NEUTRAL := Color(0.92, 0.92, 0.95)
const DRAFT_COL := Color(1.0, 0.86, 0.30)
const LINE_GAP := 5.0   # v0.22: ayni sinir kenarini kaplayan ardisik hatlar arasi paralak kayma (piksel)
var _line_data: Dictionary = {}     # hat id -> {"segs", "col", "n", "m", "pos", "layer"}
var _line_sig: String = ""
var _line_ms: int = 0
var _cand_segs := PackedVector2Array()
var _draft_segs := PackedVector2Array()
var _draft_pts := PackedVector2Array()
var _line_rev: int = -1
# ofansif (taarruz) hatlari (v0.23)
const TARGET_TINT := Color(0.52, 0.60, 0.60, 0.85)
const ARROW_COL := Color(0.62, 0.72, 0.72)
const ATTACK_COL := Color(1.0, 0.55, 0.22)
const WAIT_COL := Color(0.55, 0.72, 1.0)    # v0.24: savas ilanini bekleyen taarruz
var _off_list: Array = []           # [{"arrow", "active", "n", "need", "col"}]
var _off_sig: String = ""
var _off_ms: int = 0
var _off_rev: int = -1
var _last_draw_ms: int = 0
var _last_hour: int = -1
var _last_zoom: float = -1.0
var _last_cam: Vector2 = Vector2(-1.0, -1.0)

const FRONT_COL := Color(0.80, 0.22, 0.14)
const FRONT_DARK := Color(0.07, 0.05, 0.04, 0.9)
const BRONZE := Color(0.68, 0.56, 0.30, 0.96)
const BRONZE_DARK := Color(0.28, 0.22, 0.12, 0.96)
const STEEL_BG := Color(0.11, 0.12, 0.14, 0.95)
var _ico_inf: Texture2D
var _ico_arm: Texture2D
var _ico_mot: Texture2D
var _ico_fort: Texture2D
var _ico_swords: Texture2D

func _load_ico(p: String) -> Texture2D:
	if not ResourceLoader.exists(p):
		return null
	var img: Image = (load(p) as Texture2D).get_image()
	if img == null:
		return load(p)
	if img.is_compressed():
		img.decompress()
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _ready() -> void:
	font = ThemeDB.fallback_font
	_ico_inf = _load_ico("res://assets/icons/unit_inf.png")
	_ico_arm = _load_ico("res://assets/icons/unit_arm.png")
	_ico_mot = _load_ico("res://assets/icons/unit_mot.png")
	_ico_fort = _load_ico("res://assets/icons/unit_fort.png")
	_ico_swords = _load_ico("res://assets/icons/battle_swords.png")
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # 128 px ikonlar kucuk cizilirken titremesin

func mark_front_dirty() -> void:
	_front_dirty = true

func _process(_d: float) -> void:
	if world == null or view == null:
		return
	tsec = Time.get_ticks_msec() / 1000.0
	if _front_dirty and Time.get_ticks_msec() - _front_last_ms > 300:
		_rebuild_front()
		_rebuild_lines()
		_front_dirty = false
		_front_last_ms = Time.get_ticks_msec()
	if Time.get_ticks_msec() - _line_ms > 350:
		_line_ms = Time.get_ticks_msec()
		var lsg: String = _lines_signature()
		if lsg != _line_sig:
			_line_sig = lsg
			_rebuild_lines()
	if view.line_rev != _line_rev:
		_line_rev = view.line_rev
		_rebuild_line_draft()
	if view.off_rev != _off_rev:
		_off_rev = view.off_rev
		_rebuild_off()
	elif Time.get_ticks_msec() - _off_ms > 350:
		_off_ms = Time.get_ticks_msec()
		var osg: String = _off_signature()
		if osg != _off_sig:
			_off_sig = osg
			_rebuild_off()
	# mobil isinma/pil: kamera ~30, muharebe/secim ~20, oyun akarken/oklar ~15, bos duraklamada ~5 FPS
	var now: int = Time.get_ticks_msec()
	var zz: float = view.cam.zoom.x
	var moved: bool = zz != _last_zoom or view.cam.position != _last_cam or view.pressing
	var interval: int = 200
	if moved:
		interval = 30
	elif not world.battles_now.is_empty() or not view.sel_units.is_empty() or _front_dirty:
		interval = 50
	elif world.hour != _last_hour or not _off_list.is_empty():
		interval = 66   # birlik hareketi oyun saatiyle degisir: 5 FPS'de takilarak gorunurdu
	if view.box_active or now - _last_draw_ms >= interval:
		_last_hour = world.hour
		_last_zoom = zz
		_last_cam = view.cam.position
		_last_draw_ms = now
		queue_redraw()

# ------------------------------------------------------------------ cephe onbellek
func _bake_dashed(poly, out: PackedVector2Array) -> void:
	var pts := PackedVector2Array()
	for v in poly:
		pts.append(Vector2(float(v[0]), float(v[1])))
	if pts.size() < 2:
		return
	var on: float = 14.0
	var off: float = 8.0
	var mode: bool = true
	var left: float = on
	var a: Vector2 = pts[0]
	for i in range(1, pts.size()):
		var b: Vector2 = pts[i]
		var dirv: Vector2 = b - a
		var d: float = dirv.length()
		if d < 0.001:
			continue
		dirv = dirv / d
		while d > 0.0:
			var step: float = min(left, d)
			var npt: Vector2 = a + dirv * step
			if mode:
				out.append(a)
				out.append(npt)
			left -= step
			if left <= 0.001:
				mode = not mode
				left = on if mode else off
			a = npt
			dirv = b - a
			d = dirv.length()
			if d < 0.001:
				break
			dirv = dirv / d


func _rebuild_front() -> void:
	_dash_segs = PackedVector2Array()
	if world == null or world.borders.is_empty() or world.provs.is_empty():
		return
	var n: int = world.provs.size()
	# 1) ulusal cephe: REP vs NAC kontrolunden geçen her gercek sinir (kesikli)
	for p in range(1, n):
		var cp: int = int(world.ctrl[p])
		if cp != 1 and cp != 2:
			continue
		for nb in world.provs[p]["neighbors"]:
			var nbv: int = int(nb)
			if nbv <= p:
				continue
			var cn: int = int(world.ctrl[nbv])
			if not ((cp == 1 and cn == 2) or (cp == 2 and cn == 1)):
				continue
			var key: String = "%d|%d" % [p, nbv]
			if not world.borders.has(key):
				continue
			for poly in world.borders[key]:
				_bake_dashed(poly, _dash_segs)


func _draw_front(vis: Rect2) -> void:
	if _dash_segs.size() < 2:
		return
	# v0.26: cizgi basina ayri cagri yerine gorunenler toplanip tek seferde cizilir
	var seen := PackedVector2Array()
	var i: int = 0
	while i + 1 < _dash_segs.size():
		var a: Vector2 = _dash_segs[i]
		var b: Vector2 = _dash_segs[i + 1]
		i += 2
		if vis.has_point(a) or vis.has_point(b):
			seen.append(a)
			seen.append(b)
	if seen.size() < 2:
		return
	var cw: float = 3.6 * inv
	draw_multiline(seen, FRONT_DARK, cw + 3.0 * inv)
	var col: Color = FRONT_COL
	col.a = 0.62 + 0.38 * sin(tsec * 2.6)
	draw_multiline(seen, col, cw)

# ------------------------------------------------------------------ yardimcilar
func _text(pos: Vector2, text: String, size: int, col: Color) -> void:
	draw_set_transform(pos, 0.0, Vector2(inv, inv))
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string_outline(font, Vector2(-w / 2.0, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0, 0, 0, col.a * 0.85))
	draw_string(font, Vector2(-w / 2.0, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _path_pts_for(u) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.append(world.provs[u.prov]["label"])
	for pp in u.path:
		pts.append(world.provs[int(pp)]["label"])
	if u.attack_target != -1 and u.path.is_empty():
		pts.append(world.provs[u.attack_target]["label"])
	return pts

func _smooth(pts: PackedVector2Array) -> PackedVector2Array:
	if pts.size() < 3:
		return pts
	var out := PackedVector2Array()
	out.append(pts[0])
	for i in range(1, pts.size() - 1):
		var m0: Vector2 = (pts[i - 1] + pts[i]) * 0.5
		var m1: Vector2 = (pts[i] + pts[i + 1]) * 0.5
		var steps: int = 6
		for s in range(steps):
			var t: float = float(s) / float(steps)
			var ab: Vector2 = m0.lerp(pts[i], t)
			var bc: Vector2 = pts[i].lerp(m1, t)
			out.append(ab.lerp(bc, t))
		out.append(m1)
	out.append(pts[pts.size() - 1])
	return out

func _poly_len(pts: PackedVector2Array) -> float:
	var total: float = 0.0
	for i in range(1, pts.size()):
		total += pts[i - 1].distance_to(pts[i])
	return total

func _point_at(pts: PackedVector2Array, d: float) -> Vector2:
	var left: float = d
	for i in range(1, pts.size()):
		var seg: float = pts[i - 1].distance_to(pts[i])
		if left <= seg:
			return pts[i - 1].lerp(pts[i], left / max(seg, 0.001))
		left -= seg
	return pts[pts.size() - 1]

func _dir_at(pts: PackedVector2Array, d: float) -> Vector2:
	var left: float = d
	for i in range(1, pts.size()):
		var seg: float = pts[i - 1].distance_to(pts[i])
		if left <= seg and seg > 0.001:
			return (pts[i] - pts[i - 1]).normalized()
		left -= seg
	var n: int = pts.size()
	if n >= 2:
		var dv: Vector2 = pts[n - 1] - pts[n - 2]
		if dv.length() > 0.001:
			return dv.normalized()
	return Vector2.RIGHT

func _arrow_head(pts: PackedVector2Array, col: Color, size: float) -> void:
	var n: int = pts.size()
	if n < 2:
		return
	var tip: Vector2 = pts[n - 1]
	var dirv: Vector2 = Vector2.RIGHT
	var k: int = n - 1
	while k > 0:
		dirv = tip - pts[k - 1]
		if dirv.length() > 0.5:
			dirv = dirv.normalized()
			break
		k -= 1
	var perp: Vector2 = Vector2(-dirv.y, dirv.x)
	var p1: Vector2 = tip + dirv * size * 1.7
	var p2: Vector2 = tip - dirv * size * 0.4 + perp * size
	var p3: Vector2 = tip - dirv * size * 0.4 - perp * size
	draw_colored_polygon(PackedVector2Array([p1, p2, p3]), Color(0, 0, 0, 0.85))
	var s2: float = size * 0.8
	var q1: Vector2 = tip + dirv * s2 * 1.7
	var q2: Vector2 = tip - dirv * s2 * 0.4 + perp * s2
	var q3: Vector2 = tip - dirv * s2 * 0.4 - perp * s2
	draw_colored_polygon(PackedVector2Array([q1, q2, q3]), col)

func _chevrons(pts: PackedVector2Array, col: Color, k: float = 1.0) -> void:
	var total: float = _poly_len(pts)
	if total < 10.0:
		return
	var spacing: float = 46.0 * inv * k
	var speed: float = 26.0 * inv * k
	var phase: float = fmod(tsec * speed, spacing)
	var d: float = phase
	var ccol: Color = Color(1, 1, 1, 0.8)
	while d < total:
		var p: Vector2 = _point_at(pts, d)
		var dirv: Vector2 = _dir_at(pts, d)
		var perp: Vector2 = Vector2(-dirv.y, dirv.x)
		var w: float = 4.6 * inv * k
		draw_line(p - dirv * w * 1.2 + perp * w, p + dirv * w * 0.9, ccol, 2.0 * inv * k)
		draw_line(p - dirv * w * 1.2 - perp * w, p + dirv * w * 0.9, ccol, 2.0 * inv * k)
		d += spacing

func _draw_order_arrow(raw_pts: PackedVector2Array, col: Color, wmap: float, animate: bool, chev_k: float = 1.0) -> void:
	if raw_pts.size() < 2:
		return
	var pts := _smooth(raw_pts)
	var w: float = wmap * inv
	draw_polyline(pts, Color(0, 0, 0, 0.8 * col.a), w + 3.0 * inv)
	var c2: Color = col
	c2.a = 0.92 * col.a
	draw_polyline(pts, c2, w)
	_arrow_head(pts, c2, (wmap * 1.5 + 3.0) * inv)
	if animate:
		_chevrons(pts, col, chev_k)

# Hava: oyuncunun kanatlari (gorev bolgesinde ucak simgesi + sayi) ve hava ustunlugu halkasi
func _draw_air(vis: Rect2) -> void:
	var ps: int = int(world.player_side)
	if ps != 1 and ps != 2:
		return
	var slots: Dictionary = {}
	var mcol: Dictionary = {"sup": Color(0.4, 0.7, 1.0), "cas": Color(1.0, 0.65, 0.25), "bomb_ind": Color(1.0, 0.35, 0.3), "bomb_inf": Color(1.0, 0.35, 0.3), "rest": Color(0.65, 0.65, 0.7)}
	var plane := PackedVector2Array([Vector2(0, -9), Vector2(2, -3), Vector2(9, 2), Vector2(9, 4), Vector2(2, 2), Vector2(1, 7), Vector2(4, 9), Vector2(4, 10), Vector2(0, 9), Vector2(-4, 10), Vector2(-4, 9), Vector2(-1, 7), Vector2(-2, 2), Vector2(-9, 4), Vector2(-9, 2), Vector2(-2, -3)])
	var tot: Dictionary = {}
	for w in world.air_wings.values():
		if int(w["side"]) != ps:
			continue
		var key: String = String(w["region"]) + "|" + String(w["mission"])
		tot[key] = int(tot.get(key, 0)) + int(w["planes"])
	for key2 in tot.keys():
		var parts: PackedStringArray = String(key2).split("|")
		var sid: String = parts[0]
		if not world.states.has(sid):
			continue
		var pos: Vector2 = world.provs[int(world.states[sid]["center"])]["label"]
		if not vis.has_point(pos):
			continue
		var idx: int = int(slots.get(sid, 0))
		slots[sid] = idx + 1
		var at: Vector2 = pos + Vector2((34.0 + 28.0 * float(idx)) * inv, -30.0 * inv)
		var col: Color = mcol.get(parts[1], Color(0.7, 0.7, 0.75))
		draw_set_transform(at, 0.0, Vector2(inv, inv))
		draw_circle(Vector2.ZERO, 14.0, Color(0.03, 0.03, 0.05, 0.85))
		draw_colored_polygon(plane, col)
		draw_arc(Vector2.ZERO, 14.0, 0.0, TAU, 20, col, 1.6)
		draw_string_outline(font, Vector2(-6.0, 28.0), str(int(tot[key2])), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.95))
		draw_string(font, Vector2(-6.0, 28.0), str(int(tot[key2])), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for sid2 in world.air_sup.keys():
		if not world.states.has(sid2):
			continue
		var c2: Vector2 = world.provs[int(world.states[sid2]["center"])]["label"]
		if not vis.has_point(c2):
			continue
		var sh: float = world.air_share(String(sid2), ps)
		var rc: Color = Color(0.9, 0.3, 0.25).lerp(Color(0.3, 0.75, 0.4), clampf((sh - 0.25) / 0.5, 0.0, 1.0))
		draw_arc(c2, 30.0 * inv, 0.0, TAU, 32, Color(rc.r, rc.g, rc.b, 0.8), 2.4 * inv)

func _bubble_center(t: int) -> Vector2:
	return world.provs[t]["label"] + Vector2(0, -58.0 * inv)

# Haritada dokunulan nokta bir muharebe balonuna denk geliyorsa o ilin id'sini dondurur (yoksa 0)
func counter_at(mp: Vector2) -> int:
	for i in range(_counter_hits.size() - 1, -1, -1):
		var r: Rect2 = _counter_hits[i][0]
		if r.has_point(mp):
			return int(_counter_hits[i][1])
	return 0

# 0 = duruyor, 1 = hareket, 2 = saldiri, 3 = destek saldirisi
func _unit_state(u) -> int:
	if u.support_target != -1:
		return 3
	if u.attack_target != -1:
		return 2
	if u.path.is_empty():
		return 4 if u.hold else 0   # v0.50 (fork): "yerinde kal" emri
	var dest: int = int(u.path[u.path.size() - 1])
	if int(world.ctrl[dest]) != u.side or world.enemy_present(dest, u.side):
		return 2
	return 1

func bubble_at(mp: Vector2) -> int:
	for t in world.battles_now.keys():
		if (mp - _bubble_center(int(t))).length() <= 26.0 * inv:
			return int(t)
	return 0

# Gercekci HOI4 tarzi muharebe balonu: bronz cerceve, cift renkli ilerleme halkasi,
# ortada gercekci capraz kilic ikonu, altta metalik yuzde plakasi ve yanlarda birlik sayilari.
func _draw_battle_hud(t: int, _share: float, _side_a: int, mine: float) -> void:
	# Minimal koyu taktik muharebe halkasi: yuksek kontrast yuzde + ilerleme yayi
	var pct: int = clampi(int(round(mine * 100.0)), 1, 99)
	var rcol: Color = Color(0.22, 0.88, 0.56) if pct >= 58 else (Color(0.96, 0.78, 0.28) if pct >= 42 else Color(0.94, 0.34, 0.34))
	var pulse: float = 0.88 + 0.12 * sin(tsec * 4.0)
	draw_set_transform(_bubble_center(t), 0.0, Vector2(inv, inv))
	var R: float = 18.0
	# Golge ve koyu mat govde (saldiri butonu rengiyle karismasin)
	draw_circle(Vector2(0.0, 2.0), R + 2.0, Color(0.0, 0.0, 0.0, 0.45))
	draw_circle(Vector2.ZERO, R + 1.0, Color(0.06, 0.08, 0.11, 0.92))
	# Arka iz halkasi + doluluk yayi
	draw_arc(Vector2.ZERO, R - 2.2, 0.0, TAU, 32, Color(1.0, 1.0, 1.0, 0.14), 2.8, true)
	var sweep: float = TAU * clampf(float(pct) / 100.0, 0.03, 0.99)
	draw_arc(Vector2.ZERO, R - 2.2, -PI * 0.5, -PI * 0.5 + sweep, 32, rcol.lerp(Color(1, 1, 1), 0.10 * pulse), 3.2, true)
	# Net beyaz yuzde
	var ptxt: String = str(pct)
	var pw: float = font.get_string_size(ptxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	draw_string(font, Vector2(-pw * 0.5, 5.0), ptxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.97, 0.98, 0.99, 1.0))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

# ------------------------------------------------------------------ ana cizim
func _draw() -> void:
	if world == null or view == null or font == null or view.cam == null:
		return
	var z: float = view.cam.zoom.x
	inv = 1.0 / z
	var vp: Vector2 = get_viewport_rect().size
	var tl: Vector2 = view.screen_to_map(Vector2.ZERO)
	var br: Vector2 = view.screen_to_map(vp)
	var vis: Rect2 = Rect2(tl, br - tl).grow(90.0 * inv)
	_draw_front(vis)
	_draw_lines(vis)
	_draw_line_draft(vis)
	_draw_offense(vis)
	_draw_air(vis)
	# --- ulke ve eyalet isimleri (zoom kademeli, cakismasiz)
	var lod: bool = world.meta.has("countries")
	if lod and z < 0.65:
		var cna: float = clampf((0.65 - z) / 0.16, 0.0, 1.0) * 0.62
		for c in world.meta["countries"]:
			var cpos := Vector2(float(c[1]), float(c[2]))
			if vis.has_point(cpos):
				_text(cpos, String(c[0]), 16, Color(0.96, 0.95, 0.90, cna))
	if (not lod and z < 0.8) or (lod and z >= 0.72 and z < 1.35):
		var a: float = (clampf((1.35 - z) / 0.25, 0.0, 1.0) * clampf((z - 0.72) / 0.14, 0.0, 1.0) * 0.78) if lod else (clamp((0.8 - z) / 0.25, 0.0, 1.0) * 0.95)
		var placed_st: Array = []
		var min_d2: float = (135.0 * inv) * (135.0 * inv)
		for sid in world.states.keys():
			var st: Dictionary = world.states[sid]
			var c: int = int(st["center"])
			if world.provs[c]["blocked"] and z > 0.5:
				continue
			var pos: Vector2 = world.provs[c]["label"]
			if not vis.has_point(pos):
				continue
			if lod:
				var skip: bool = false
				for prev_p in placed_st:
					if (pos - prev_p).length_squared() < min_d2:
						skip = true
						break
				if skip:
					continue
				placed_st.append(pos)
			_text(pos + Vector2(0, -16.0 * inv), String(st["name"]), 13 if lod else 15, Color(1, 1, 1, a))
	# --- sehir noktalari ve isimleri (yakinlastirinca belirir)
	if z >= (0.56 if lod else 0.34):
		var ca: float = clampf((z - (0.56 if lod else 0.34)) / 0.18, 0.0, 1.0)
		for p in range(1, world.provs.size()):
			var pd: Dictionary = world.provs[p]
			var cty: Variant = pd["city"]
			if cty == null:
				continue
			var rk: int = int(cty["rank"])
			var rk0_min: float = 0.85 if lod else 0.58
			if rk == 0 and z < rk0_min:
				continue
			var la: float = clampf((z - rk0_min) / 0.16, 0.0, 1.0) if rk == 0 else ca
			var pos2: Vector2 = pd["label"]
			if not vis.has_point(pos2):
				continue
			# Sehir sembolu
			draw_set_transform(pos2 + Vector2(0, 19.0 * inv), 0.0, Vector2(inv, inv))
			if rk >= 2:
				draw_rect(Rect2(-5.5, -5.5, 11.0, 11.0), Color(0.06, 0.06, 0.07, 0.92 * la))
				draw_rect(Rect2(-4.0, -4.0, 8.0, 8.0), Color(0.92, 0.85, 0.62, la))
				draw_rect(Rect2(-2.0, -2.0, 4.0, 4.0), Color(0.18, 0.16, 0.14, la))
			elif rk == 1:
				draw_circle(Vector2.ZERO, 4.8, Color(0.06, 0.06, 0.07, 0.90 * la))
				draw_circle(Vector2.ZERO, 3.0, Color(0.95, 0.92, 0.82, la))
			else:
				draw_circle(Vector2.ZERO, 3.2, Color(0.06, 0.06, 0.07, 0.82 * la))
				draw_circle(Vector2.ZERO, 1.8, Color(0.90, 0.88, 0.80, la))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			var sz: int = 15 if rk >= 2 else (13 if rk == 1 else 11)
			var nm_col: Color = Color(0.98, 0.94, 0.80, la) if rk >= 2 else Color(0.94, 0.92, 0.86, la * 0.95)
			_text(pos2 + Vector2(0, 36.0 * inv), String(cty["name"]), sz, nm_col)
	# --- tahkimat (bunker) rozetleri
	if z >= 0.4:
		for pb in range(1, world.provs.size()):
			var bk: int = int(world.provs[pb].get("bunk", 0))
			if bk < 2:
				continue
			var bpos: Vector2 = world.provs[pb]["label"]
			if not vis.has_point(bpos):
				continue
			var bcol: Color = Color(1.0, 0.62, 0.35, 1) if bk >= 4 else Color(1.0, 0.85, 0.5, 1)
			_text(bpos + Vector2(0, 46.0 * inv), "▣ %d" % bk, 13, bcol)
	# --- merkezler (baskent / eyalet merkezi)
	if z >= 0.3:
		for side in [1, 2]:
			var cap: int = int(world.sides[side]["capital"])
			var cp: Vector2 = world.provs[cap]["label"]
			if vis.has_point(cp):
				draw_set_transform(cp + Vector2(0, -26.0 * inv), 0.0, Vector2(inv, inv))
				var star_o := PackedVector2Array()
				var star_i := PackedVector2Array()
				for si in range(10):
					var ang: float = -PI * 0.5 + float(si) * PI / 5.0
					var r_o: float = 11.5 if si % 2 == 0 else 5.0
					var r_i: float = 9.0 if si % 2 == 0 else 3.8
					star_o.append(Vector2(cos(ang), sin(ang)) * r_o)
					star_i.append(Vector2(cos(ang), sin(ang)) * r_i)
				draw_colored_polygon(star_o, Color(0.06, 0.05, 0.04, 0.95))
				draw_colored_polygon(star_i, Color(0.95, 0.80, 0.34, 1.0))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# --- secili birlik yollari (animasyonlu ok)
	for id in view.sel_units.keys():
		if not world.divisions.has(id):
			continue
		var u = world.divisions[id]
		var ppts := _path_pts_for(u)
		if ppts.size() < 2 or u.support_target != -1:
			continue
		_draw_order_arrow(ppts, ATK_ARROW if _unit_state(u) == 2 else MOVE_ARROW, 3.0, true)
	# destek saldirilari (mavi) secili olmasa da gorunur; ayni il-hedef icin tek ok
	var sup_done: Dictionary = {}
	for u2 in world.divisions.values():
		if (world.player_side != 0 and u2.side != world.player_side) or u2.support_target == -1:
			continue
		var key: int = u2.prov * 10000 + u2.support_target
		if not sup_done.has(key):
			sup_done[key] = true
			_draw_order_arrow(PackedVector2Array([world.provs[u2.prov]["label"], world.provs[u2.support_target]["label"]]), SUPPORT_ARROW, 3.0, true)
	# --- muharebe HUD'lari (yuzdelik)
	for t in world.battles_now.keys():
		var bp: Vector2 = world.provs[int(t)]["label"]
		if not vis.has_point(bp):
			continue
		var side_a: int = int(world.battles_now[t])
		var sh: float = float(world.battle_share.get(t, 0.5))
		var mine: float = sh if (world.player_side == 0 or side_a == world.player_side) else 1.0 - sh
		_draw_battle_hud(int(t), sh, side_a, mine)
	_draw_sea(vis)
	_draw_build_badges(vis)
	# --- kutu secim / uzun basis halkasi
	if view.box_active:
		var ba: Vector2 = view.screen_to_map(view.box_a)
		var bb: Vector2 = view.screen_to_map(view.box_b)
		var br2: Rect2 = Rect2(ba, bb - ba).abs()
		draw_rect(br2, Color(0.3, 0.8, 1.0, 0.15), true)
		draw_rect(br2, Color(0.3, 0.8, 1.0, 0.95), false, 2.0 * inv)
	elif view.long_armed and view.pressing:
		draw_arc(view.screen_to_map(view.press_pos), 34.0 * inv, 0.0, TAU, 32, Color(1, 1, 1, 0.9), 3.0 * inv)
	# --- birlik sayaclari (yalniz buyuk Avrupa haritasinda uzak gorunumde gizlenir; Iber/Bati 0.34 zumla acilir)
	_counter_hits.clear()
	if world.meta.has("countries") and view.cam.zoom.x < 0.42:
		return
	for p in range(1, world.provs.size()):
		if world.prov_units[p].is_empty():
			continue
		var pos3: Vector2 = world.provs[p]["label"]
		if not vis.has_point(pos3):
			continue
		var pvis: bool = world.is_prov_visible(p)
		var groups: Dictionary = {}
		for id in world.prov_units[p]:
			var d = world.divisions[id]
			if not pvis and d.side != world.player_side:
				continue
			var gk: String = "%d:%s" % [d.side, d.nation]
			if not groups.has(gk):
				groups[gk] = []
			groups[gk].append(d)
		var keys: Array = groups.keys()
		keys.sort()
		var n: int = keys.size()
		var k: int = 0
		for s in keys:
			var list: Array = groups[s]
			var off: float = (float(k) - float(n - 1) / 2.0) * 56.0
			k += 1
			var cpos: Vector2 = pos3 + Vector2(off * inv, 0.0)
			_counter_hits.append([Rect2(cpos + Vector2(-28, -24) * inv, Vector2(56, 41) * inv), p])
			_draw_counter(cpos, list[0].side, list)

func _draw_counter(pos: Vector2, side: int, list: Array) -> void:
	draw_set_transform(pos, 0.0, Vector2(inv, inv))
	var nation: String = String(list[0].nation)
	var col: Color = world.sides[side]["color"] if nation == "" else world.nation_color(nation)
	var org_sum: float = 0.0
	var sel: int = 0
	var pock: bool = false
	var ent: float = 0.0
	var has_arm: bool = false
	var has_mot: bool = false
	var has_fort: bool = false
	for d in list:
		org_sum += d.org / max(d.org_max, 1.0)
		if view.sel_units.has(d.id):
			sel += 1
		if d.pocketed:
			pock = true
		ent = max(ent, d.entrench)
		var kc: String = world.cls_of(d)
		if kc == "arm" or String(d.tpl) == "tank":
			has_arm = true
		elif kc == "mot":
			has_mot = true
		elif kc == "fort":
			has_fort = true
	var ratio: float = clampf(org_sum / float(list.size()), 0.0, 1.0)
	var ent_r: float = clampf(ent, 0.0, 1.0)
	if pock:
		var pr: Color = Color(0.95, 0.25, 0.15, 0.55 + 0.4 * sin(tsec * 5.0)) if side == world.player_side else Color(1.0, 0.85, 0.2, 0.55 + 0.4 * sin(tsec * 5.0))
		draw_arc(Vector2.ZERO, 33.0, 0.0, TAU, 28, pr, 2.8)
	var rect: Rect2 = Rect2(-25, -13, 50, 26)
	# Yumusak dusen golge
	draw_rect(Rect2(-23, -10, 50, 28), Color(0.0, 0.0, 0.0, 0.48))
	# Secim parlamasi / dis koyu cerceve
	draw_rect(rect.grow(2.2), Color(1.0, 0.90, 0.45, 0.98) if sel > 0 else Color(0.04, 0.04, 0.05, 0.90))
	# Metalik koyu govde + ust hafif parlaklik
	var bg_col: Color = STEEL_BG if side != world.player_side else Color(0.14, 0.16, 0.18, 0.97)
	if nation != "":
		bg_col = col.darkened(0.68)
	draw_rect(rect, bg_col)
	draw_rect(Rect2(-25, -13, 50, 12), Color(1, 1, 1, 0.05))
	# Sol taraf ulke renk seridi
	draw_rect(Rect2(-25, -13, 7, 26), col.lerp(Color(0.2, 0.2, 0.2), 0.18))
	draw_rect(Rect2(-18, -13, 1, 26), Color(0, 0, 0, 0.65))
	# Birlik sinifi gercekci ikonu
	var ico: Texture2D = _ico_inf
	if has_arm and _ico_arm != null:
		ico = _ico_arm
	elif has_mot and _ico_mot != null:
		ico = _ico_mot
	elif has_fort and _ico_fort != null:
		ico = _ico_fort
	if ico != null:
		draw_texture_rect(ico, Rect2(-16, -12, 24, 24), false, Color(0.98, 0.96, 0.92, 0.98))
	# Bronz / gumus dis kenarlik
	var rim: Color = Color(0.96, 0.85, 0.42, 1.0) if sel > 0 else BRONZE
	draw_rect(rect, rim, false, 1.4)
	# Alt cift cubuk: ORG (yesil->kirmizi) + Siper (sari/bronz)
	draw_rect(Rect2(-25, 13, 50, 6), Color(0.03, 0.03, 0.04, 0.92))
	var org_col: Color = Color(0.26, 0.86, 0.34).lerp(Color(0.92, 0.24, 0.20), 1.0 - ratio)
	draw_rect(Rect2(-24, 14, 48.0 * ratio, 2.5), org_col)
	draw_rect(Rect2(-24, 17, 48.0 * ent_r, 1.5), Color(0.90, 0.78, 0.36))
	# Ordu renk noktalari + (yakinlasinca) ad
	if side == world.player_side:
		var seen_a: Dictionary = {}
		var states_: Dictionary = {}
		var first_army: int = -1
		for d in list:
			seen_a[d.army] = true
			if first_army == -1 and d.army != -1:
				first_army = d.army
			states_[_unit_state(d)] = true
		var dx: float = -19.0
		for aid in seen_a.keys():
			var dc: Color = world.army_color(int(aid))
			draw_circle(Vector2(dx, -20.0), 5.6, Color(0, 0, 0, 0.95))
			draw_circle(Vector2(dx, -20.0), 4.2, dc)
			dx += 11.5
			if dx > 25.0:
				break
		if first_army != -1 and inv < 1.7 and world.armies.has(first_army):
			var an: String = String(world.armies[first_army]["name"])
			if an.length() > 16:
				an = an.substr(0, 15) + "."
			draw_string_outline(font, Vector2(dx + 2.0, -16.0), an, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 3, Color(0, 0, 0, 0.9))
			draw_string(font, Vector2(dx + 2.0, -16.0), an, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.97, 0.95, 0.88, 0.95))
		var bx: float = -25.0
		for badge in [[2, ATK_ARROW, ">>"], [3, SUPPORT_ARROW, "+"], [1, MOVE_ARROW, ">"], [4, Color(0.42, 0.45, 0.50), "II"]]:
			if not states_.has(badge[0]):
				continue
			draw_rect(Rect2(bx, 20, 15, 12), badge[1])
			draw_string(font, Vector2(bx + (2.0 if badge[0] == 2 else 4.5), 30.0), badge[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.BLACK if badge[0] == 1 else Color.WHITE)
			bx += 17.0
	# Sagda birlik sayisi
	var txt: String = str(list.size())
	if sel > 0 and sel < list.size():
		txt = "%d/%d" % [sel, list.size()]
	var w: float = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	draw_string_outline(font, Vector2(16.0 - w * 0.5, 5.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 3, Color(0, 0, 0, 0.95))
	draw_string(font, Vector2(16.0 - w * 0.5, 5.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.98, 0.97, 0.93))
	if pock:
		draw_rect(Rect2(-26, -24, 15, 13), Color(0.90, 0.16, 0.14))
		draw_string(font, Vector2(-21.5, -13), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _dashed_line(a: Vector2, b: Vector2, col: Color, w: float) -> void:
	var d: Vector2 = b - a
	var dist_len: float = d.length()
	if dist_len < 1.0:
		return
	var dir: Vector2 = d / dist_len
	var step: float = 16.0 * inv
	var i: float = 0.0
	while i < dist_len:
		draw_line(a + dir * i, a + dir * min(i + 9.0 * inv, dist_len), col, w)
		i += step

func _draw_sea(vis: Rect2) -> void:
	for m in view.transport_marks:
		var a: Vector2 = world.provs[int(m["from"])]["label"]
		var b: Vector2 = world.provs[int(m["dest"])]["label"]
		var ok: bool = bool(m["ok"])
		var col: Color = Color(0.35, 0.9, 0.5, 0.95) if ok else Color(0.72, 0.72, 0.72, 0.65)
		_dashed_line(a, b, Color(0, 0, 0, 0.6), 5.0 * inv)
		_dashed_line(a, b, col, 3.0 * inv)
		draw_circle(b, 13.0 * inv, Color(0, 0, 0, 0.85))
		draw_circle(b, 10.0 * inv, col)
		var tx: String = "%d sa" % int(m["hours"])
		if bool(m["landing"]):
			tx += " (çıkarma)"
		_text(b + Vector2(0, -20.0 * inv), tx, 12, Color.WHITE)
	for t in world.transits:
		var a2: Vector2 = world.provs[int(t["from"])]["label"]
		var b2: Vector2 = world.provs[int(t["dest"])]["label"]
		var span: float = max(1.0, float(int(t["arrive"]) - int(t["depart"])))
		var f: float = clamp(float(world.hour - int(t["depart"])) / span, 0.0, 1.0)
		var pos: Vector2 = a2.lerp(b2, f)
		if not vis.has_point(pos):
			continue
		_dashed_line(a2, b2, Color(0.85, 0.9, 1.0, 0.35), 2.0 * inv)
		var sc: Color = Color(0.9, 0.9, 0.9)
		if world.divisions.has(int(t["id"])):
			sc = world.sides[world.divisions[int(t["id"])].side]["color"]
		draw_set_transform(pos, 0.0, Vector2(inv, inv))
		draw_colored_polygon(PackedVector2Array([Vector2(-12, -2), Vector2(12, -2), Vector2(7, 7), Vector2(-7, 7)]), Color(0, 0, 0, 0.9))
		draw_colored_polygon(PackedVector2Array([Vector2(-10, -1), Vector2(10, -1), Vector2(6, 5), Vector2(-6, 5)]), Color(0.92, 0.92, 0.88))
		draw_rect(Rect2(-2, -11, 4, 10), sc)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_build_badges(vis: Rect2) -> void:
	if not view.build_mode:
		return
	var side: int = world.player_side
	for sid in world.states.keys():
		var st: Dictionary = world.states[sid]
		var c: int = int(st["center"])
		if world.ctrl[c] != side:
			continue
		var pos: Vector2 = world.provs[c]["label"]
		if not vis.has_point(pos):
			continue
		var queued: int = 0
		for it in world.sides[side]["queue"]:
			if it["state"] == sid:
				queued += 1
		var used: int = world.state_used_slots(sid, side)
		var sel: bool = view.sel_build_state == sid
		draw_set_transform(pos + Vector2(0, -50.0 * inv), 0.0, Vector2(inv, inv))
		draw_rect(Rect2(-40, -13, 80, 26), Color(0.05, 0.06, 0.08, 0.92))
		draw_rect(Rect2(-40, -13, 80, 26), Color(1, 1, 1, 0.95) if sel else Color(0.75, 0.6, 0.3, 0.95), false, 2.0)
		var tx: String = "Slot %d/%d" % [used, int(st["slots"])]
		var tw: float = font.get_string_size(tx, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string(font, Vector2(-tw / 2.0, 4.0), tx, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.95, 0.92, 0.8))
		if queued > 0:
			draw_circle(Vector2(40, -13), 9.0, Color(0.9, 0.6, 0.1))
			draw_string(font, Vector2(36, -9), str(queued), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.BLACK)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

# ------------------------------------------------------------------ savunma hatlari (v0.21)
# il cifti arasindaki gercek sinir cizgisini ardisik nokta ciftleri olarak ekler
func _bake_solid(poly, out: PackedVector2Array) -> void:
	var prev := Vector2.ZERO
	var have: bool = false
	for v in poly:
		var pt := Vector2(float(v[0]), float(v[1]))
		if have:
			out.append(prev)
			out.append(pt)
		prev = pt
		have = true

# pi ilinin yabanciya (dusman/tarafsiz) bakan sinirlari
func _edge_segs(pi: int, side: int, out: PackedVector2Array) -> void:
	for f in world.line_facing(pi, side):
		var nb: int = int(f["nb"])
		var key: String = "%d|%d" % [mini(pi, nb), maxi(pi, nb)]
		if world.borders.has(key):
			for poly in world.borders[key]:
				_bake_solid(poly, out)

# v0.22: birden fazla hat ayni sinir kenarini kapliyorsa (orn. ardardina kurulan oto hatlar cakisiyorsa)
# sonraki hatlar kenardan disariya dogru paralak kaydirilir; aksi halde son cizilen hat oncekilerin
# ustunu kapatip onleri gorunmez yapiyordu. claims sozlugunu TUM hatlar paylasir (sira = hat id).
func _offset_shared(segs: PackedVector2Array, label: Vector2, claims: Dictionary) -> PackedVector2Array:
	if segs.size() < 2:
		return segs
	var out := PackedVector2Array()
	out.resize(segs.size())
	var i: int = 0
	while i + 1 < segs.size():
		var a: Vector2 = segs[i]
		var b: Vector2 = segs[i + 1]
		var key: String = "%.2f|%.2f|%.2f|%.2f" % [a.x, a.y, b.x, b.y]
		var n: int = int(claims.get(key, 0))
		if n > 0:
			var dv: Vector2 = b - a
			var ln: float = dv.length()
			if ln > 0.001:
				var perp := Vector2(-dv.y, dv.x) / ln
				var mid: Vector2 = (a + b) * 0.5
				if perp.dot(mid - label) < 0.0:
					perp = -perp
				var off: Vector2 = perp * (LINE_GAP * inv * float(n))
				a += off
				b += off
		claims[key] = n + 1
		out[i] = a
		out[i + 1] = b
		i += 2
	return out

# hat rengi: birliklerinin cogunlugunun ordu rengi (ordusuzsa acik gri)
func _line_color(L: Dictionary) -> Color:
	var cnt: Dictionary = {}
	for uid in L["units"]:
		if world.divisions.has(int(uid)):
			var a: int = int(world.divisions[int(uid)].army)
			if a != -1 and world.armies.has(a):
				cnt[a] = int(cnt.get(a, 0)) + 1
	var best: int = -1
	var bn: int = 0
	for a2 in cnt.keys():
		if int(cnt[a2]) > bn:
			bn = int(cnt[a2])
			best = int(a2)
	if best == -1:
		return LINE_NEUTRAL
	return world.army_color(best)

func _lines_signature() -> String:
	var sg: String = ""
	var side: int = world.player_side
	for lid in world.def_lines.keys():
		var L: Dictionary = world.def_lines[lid]
		if side != 0 and int(L["side"]) != side:
			continue
		sg += "%d:%d:%d:%d:%s;" % [int(lid), L["provs"].size(), L["units"].size(), hash(L["provs"]), _line_color(L).to_html(false)]
	return sg

func _rebuild_lines() -> void:
	_line_data = {}
	if world == null or world.borders.is_empty():
		return
	var viewer: int = world.player_side
	var ids: Array = world.def_lines.keys()
	ids.sort()
	var claims: Dictionary = {}   # v0.22: kenar -> kaplayan hat sayisi (ust uste binen hatlar paralak kayar)
	var layer: int = 0
	for lid in ids:
		var L: Dictionary = world.def_lines[lid]
		var side: int = int(L["side"])
		if viewer != 0 and side != viewer:
			continue
		var segs := PackedVector2Array()
		for p in L["provs"]:
			var pi: int = int(p)
			if int(world.ctrl[pi]) == side:
				var tmp := PackedVector2Array()
				_edge_segs(pi, side, tmp)
				segs.append_array(_offset_shared(tmp, world.provs[pi]["label"], claims))
		# etiket konumu: capa ili ile karsisindaki komsularin ortasi (cizgi uzerinde)
		var anchor: int = int(L.get("anchor", 0))
		var pos := Vector2.ZERO
		if anchor > 0 and anchor < world.provs.size():
			var apos: Vector2 = world.provs[anchor]["label"]
			var tsum := Vector2.ZERO
			var tn: int = 0
			for f in world.line_facing(anchor, side):
				tsum += world.provs[int(f["nb"])]["label"]
				tn += 1
			pos = apos
			if tn > 0:
				pos = (apos + tsum / float(tn)) * 0.5
		_line_data[int(lid)] = {"segs": segs, "col": _line_color(L), "n": L["units"].size(), "m": L["provs"].size(),
			"anchor": anchor, "pos": pos, "layer": layer}
		layer += 1

func _rebuild_line_draft() -> void:
	_cand_segs = PackedVector2Array()
	_draft_segs = PackedVector2Array()
	_draft_pts = PackedVector2Array()
	if world == null or view.line_cand.is_empty():
		return
	var side: int = world.player_side
	for p in view.line_cand.keys():
		_edge_segs(int(p), side, _cand_segs)
	for q in view.line_draft:
		_edge_segs(int(q), side, _draft_segs)
		_draft_pts.append(world.provs[int(q)]["label"])

# Tirtikli hat (HOI4 cephe cizgisi gibi): koyu kenarli renkli cizgi + duzenli capraz isaretler.
# layer: ust uste binen hatlar icin; alttaki kalin, ustteki ince (hepsi gorunur)
func _draw_serrated(segs: PackedVector2Array, col: Color, layer: int, alpha: float) -> void:
	if segs.size() < 2:
		return
	var wl: float = maxf(2.0, 5.0 - 1.1 * float(layer)) * inv
	var dark := Color(0.04, 0.04, 0.05, 0.85 * alpha)
	var c := Color(col.r, col.g, col.b, alpha)
	var tick_c := Color(minf(col.r + 0.35, 1.0), minf(col.g + 0.35, 1.0), minf(col.b + 0.35, 1.0), alpha)
	draw_multiline(segs, dark, wl + 2.2 * inv)   # v0.26: toplu cizim
	draw_multiline(segs, c, wl)
	var i: int = 0
	var step: float = 15.0 * inv
	var half: float = wl * 0.5 + 3.4 * inv
	var ticks := PackedVector2Array()
	var acc: float = 0.0
	var prev := Vector2(1.0e9, 1.0e9)
	i = 0
	while i + 1 < segs.size():
		var a: Vector2 = segs[i]
		var b: Vector2 = segs[i + 1]
		i += 2
		if a.distance_squared_to(prev) > 0.25:
			acc = 0.0
		prev = b
		var dv: Vector2 = b - a
		var seglen: float = dv.length()
		if seglen < 0.001:
			continue
		var dir: Vector2 = dv / seglen
		var perp := Vector2(-dir.y, dir.x)
		var t: float = step - acc
		while t <= seglen:
			var pt: Vector2 = a + dir * t
			ticks.append(pt - perp * half)
			ticks.append(pt + perp * half)
			t += step
		acc = seglen - (t - step)
	if ticks.size() >= 2:
		draw_multiline(ticks, tick_c, maxf(1.6, 2.4 - 0.4 * float(layer)) * inv)

func _draw_lines(vis: Rect2) -> void:
	for lid in _line_data.keys():
		var d: Dictionary = _line_data[lid]
		_draw_serrated(d["segs"], d["col"], int(d["layer"]), 1.0)
	for lid2 in _line_data.keys():
		_draw_line_chip(_line_data[lid2], vis)

# Hatta bagli birlik sayisi (az birlik varsa "8/14": birlik/bolge)
func _draw_line_chip(d: Dictionary, vis: Rect2) -> void:
	if int(d["anchor"]) <= 0:
		return
	var pos: Vector2 = d["pos"]
	if not vis.has_point(pos):
		return
	var n: int = int(d["n"])
	var m: int = int(d["m"])
	var warn: bool = n < m
	var txt: String = "%d/%d" % [n, m] if warn else str(n)
	var col: Color = d["col"]
	draw_set_transform(pos + Vector2(0.0, float(int(d["layer"])) * 19.0 * inv), 0.0, Vector2(inv, inv))
	var wtxt: float = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var cw: float = wtxt + 24.0
	var x0: float = -cw / 2.0
	draw_rect(Rect2(x0, -9.0, cw, 18.0), Color(0.04, 0.05, 0.07, 0.9))
	draw_rect(Rect2(x0, -9.0, cw, 18.0), col, false, 1.6)
	draw_colored_polygon(PackedVector2Array([Vector2(x0 + 4.0, -5.0), Vector2(x0 + 12.0, -5.0), Vector2(x0 + 12.0, 1.0), Vector2(x0 + 8.0, 5.0), Vector2(x0 + 4.0, 1.0)]), col)
	draw_string(font, Vector2(x0 + 16.0, 5.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.85, 0.35) if warn else Color(0.95, 0.95, 0.90))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

# Cizim modu: cizilebilir sinirlar (ince, nabiz atan) + taslak hat (sari tirtikli) + secili bolge halkalari
func _draw_line_draft(vis: Rect2) -> void:
	if view.line_cand.is_empty():
		return
	var pulse: float = 0.45 + 0.25 * sin(tsec * 3.2)
	var cc := Color(0.85, 0.95, 1.0, pulse)
	var i: int = 0
	while i + 1 < _cand_segs.size():
		var a: Vector2 = _cand_segs[i]
		var b: Vector2 = _cand_segs[i + 1]
		i += 2
		if vis.has_point(a) or vis.has_point(b):
			draw_line(a, b, cc, 2.4 * inv)
	_draw_serrated(_draft_segs, DRAFT_COL, 0, 0.95)
	for pt in _draft_pts:
		draw_arc(pt, 13.0 * inv, 0.0, TAU, 24, Color(DRAFT_COL.r, DRAFT_COL.g, DRAFT_COL.b, 0.95), 2.4 * inv, true)

# ------------------------------------------------------------------ ofansif (taarruz) hatlari (v0.23)
func _off_signature() -> String:
	var sg: String = ""
	var side: int = world.player_side
	for aid in world.offenses.keys():
		var P: Dictionary = world.offenses[aid]
		if side != 0 and int(P["side"]) != side:
			continue
		sg += "s%d:%d;" % [int(P.get("stage", 1)), P.get("next", []).size()]
		sg += "%d:%d%d:%d:%d:%d:%d;" % [int(aid), 1 if bool(P["active"]) else 0, 1 if bool(P.get("waiting", false)) else 0, P["rem"].size(), P["units"].size(), P["gained"].size(), hash(P["arrow"])]
	return sg

# Planlari (ok + etiket) ve il boyamasini (hedef hatti gri, kazanilan iller ordu renginin acik tonu, taslak koridor soluk sari) kurar
func _rebuild_off() -> void:
	_off_list = []
	var tint: Dictionary = {}
	if world == null:
		return
	var side: int = world.player_side
	for aid in world.offenses.keys():
		var P: Dictionary = world.offenses[aid]
		if side != 0 and int(P["side"]) != side:
			continue
		var col: Color = world.army_color(int(aid))
		_off_list.append({"arrow": P["arrow"], "active": bool(P["active"]), "n": P["units"].size(), "need": int(P["need"]), "col": col, "waiting": bool(P.get("waiting", false)),
			"stage": int(P.get("stage", 1)), "stages": P.get("stage_geo", [])})
		for geo in P.get("stage_geo", []):
			for t3 in geo["targets"]:
				if not tint.has(int(t3)):
					tint[int(t3)] = Color(TARGET_TINT.r, TARGET_TINT.g, TARGET_TINT.b, 0.40)
		for t in P["rem"]:
			tint[int(t)] = TARGET_TINT
		var gl: Color = col.lerp(Color(1.0, 1.0, 1.0, 1.0), 0.5)
		gl.a = 0.55
		for g in P["gained"]:
			if int(world.ctrl[int(g)]) == int(P["side"]):
				tint[int(g)] = gl
	var dr: Dictionary = view.off_draft
	if not dr.is_empty():
		for c in dr.get("corridor", []):
			if not tint.has(int(c)):
				tint[int(c)] = Color(1.0, 0.92, 0.50, 0.30)
		for t2 in dr.get("targets", []):
			tint[int(t2)] = TARGET_TINT
	view.set_tint(tint)

# Dis cizgisi bos, icinde iki sari serit olan genis ok (HOI4 taarruz oku). Genislik = hedef hattinin genisligi.
func _draw_offense_arrow(spec: Dictionary, col: Color, active: bool, alpha: float) -> void:
	if spec.is_empty():
		return
	var s: Vector2 = spec["s"]
	var t: Vector2 = spec["t"]
	var half: float = float(spec["half"])
	var dv: Vector2 = t - s
	var ln: float = dv.length()
	if ln < 8.0:
		return
	var dir: Vector2 = dv / ln
	var perp := Vector2(-dir.y, dir.x)
	var bh: float = half * 0.60
	var hl: float = clampf(ln * 0.30, 28.0, 72.0)
	var neck: Vector2 = t - dir * hl
	var pts := PackedVector2Array([s + perp * bh, neck + perp * bh, neck + perp * half, t, neck - perp * half, neck - perp * bh, s - perp * bh, s + perp * bh])
	draw_polyline(pts, Color(0.04, 0.05, 0.06, 0.8 * alpha), 6.5 * inv, true)
	draw_polyline(pts, Color(col.r, col.g, col.b, 0.9 * alpha), 3.6 * inv, true)
	var yc := Color(1.0, 0.88, 0.42, 0.9 * alpha)
	var off: float = bh * 0.55
	draw_line(s + perp * off, neck + perp * off, yc, 2.6 * inv, true)
	draw_line(s - perp * off, neck - perp * off, yc, 2.6 * inv, true)
	if active:
		# kosan ok isaretleri: saldiri surerken ilerleme hissi
		var spacing: float = 34.0 * inv
		var run: float = ln - hl
		var x: float = fmod(tsec * 46.0 * inv, spacing)
		while x < run:
			var cp: Vector2 = s + dir * x
			draw_polyline(PackedVector2Array([cp - dir * 7.0 * inv + perp * 8.0 * inv, cp, cp - dir * 7.0 * inv - perp * 8.0 * inv]), yc, 2.4 * inv, true)
			x += spacing

func _draw_offense_chip(spec: Dictionary, txt: String, col: Color, vis: Rect2) -> void:
	if spec.is_empty():
		return
	var s: Vector2 = spec["s"]
	var t: Vector2 = spec["t"]
	var pos: Vector2 = (s + t) * 0.5
	if not vis.has_point(pos):
		return
	draw_set_transform(pos, 0.0, Vector2(inv, inv))
	var wtxt: float = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var cw: float = wtxt + 26.0
	var x0: float = -cw / 2.0
	draw_rect(Rect2(x0, -9.0, cw, 18.0), Color(0.04, 0.05, 0.07, 0.9))
	draw_rect(Rect2(x0, -9.0, cw, 18.0), col, false, 1.6)
	draw_colored_polygon(PackedVector2Array([Vector2(x0 + 4.0, -5.0), Vector2(x0 + 11.0, 0.0), Vector2(x0 + 4.0, 5.0)]), col)
	draw_string(font, Vector2(x0 + 16.0, 5.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.95, 0.95, 0.90))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_offense(vis: Rect2) -> void:
	for d in _off_list:
		var active: bool = bool(d["active"])
		var waiting: bool = bool(d.get("waiting", false))
		var col: Color = WAIT_COL if waiting else (ATTACK_COL if active else ARROW_COL)
		_draw_offense_arrow(d["arrow"], col, active and not waiting, 1.0)
		var txt: String = str(int(d["n"])) if active else "~%d" % int(d["need"])
		if waiting:
			txt += " · savaş bekliyor"
		_draw_offense_chip(d["arrow"], txt, col, vis)
		# v0.27: siradaki asamalar soluk ok + numara
		var no: int = int(d.get("stage", 1))
		for geo in d.get("stages", []):
			no += 1
			_draw_offense_arrow(geo["arrow"], ARROW_COL, false, 0.55)
			_draw_offense_chip(geo["arrow"], "%d. aşama" % no, ARROW_COL, vis)
	var dr: Dictionary = view.off_draft
	if not dr.is_empty():
		_draw_offense_arrow(dr.get("arrow", {}), DRAFT_COL, false, 0.95)
		_draw_offense_chip(dr.get("arrow", {}), String(dr.get("label", "~%d" % int(dr.get("need", 0)))), DRAFT_COL, vis)
