extends Node2D
## Harita: ID dokusu + palet + shader. Kamera (surukle/pinch/tekerlek), secim ve uzun basis.

signal province_tapped(pid: int)
signal province_double_tapped(pid: int)
signal army_tapped(pid: int)
signal province_long_pressed(pid: int)
signal box_selected(rect: Rect2)

const PAL_W := 2048
## HOI4 tarzi harita modlari: ilk dort ana mod (Siyasi, Arazi, Ikmal, Hava Durumu), gerisi ek modlar.
const MODE_POLITICAL := 0
const MODE_TERRAIN := 1
const MODE_SUPPLY := 2
const MODE_WEATHER := 3
const MODE_RESOURCE := 4
const MODE_RIVER := 5
const MODE_MOUNTAIN := 6
const MODE_INFRA := 7
const MODE_AIR := 8
const MODES := ["Siyasi", "Arazi", "İkmal", "Hava Durumu", "Kaynak", "Nehir", "Dağ", "Altyapı", "Hava"]

var world
var id_img: Image
var cam: Camera2D
var sprite: Sprite2D
var river_sprite: Sprite2D
var mat: ShaderMaterial
var pal_img: Image
var pal_tex: ImageTexture
var state_img: Image
var state_tex: ImageTexture
var terr_img: Image
var terr_tex: ImageTexture
var occ_img: Image
var occ_tex: ImageTexture
var relief_tex: Texture2D
var overlay: Node2D
var mode: int = 0
var sel_prov: int = 0
var min_zoom: float = 0.2
var max_zoom: float = 3.0
var colors_dirty: bool = true
var sel_units: Dictionary = {}
var sel_army: int = -1
var transport_marks: Array = []
# savunma hatti cizim modu (ui.gd doldurur): cizilebilir bolgeler ve taslak hat; line_rev her degisimde artar
var line_cand: Dictionary = {}
var line_draft: Array = []
var line_rev: int = 0
# ofansif hat (v0.23): il boyama (hedef hatti gri, kazanilan acik ton) ve cizim modu taslagi (ui.gd doldurur)
var tint: Dictionary = {}          # il -> Color (alfa = karisim orani)
var off_draft: Dictionary = {}     # {"targets", "corridor", "arrow", "need"} (bos = cizim modu kapali)
var off_rev: int = 0
var build_mode: bool = false
var sel_build_state: String = ""

var touches: Dictionary = {}
var pinch_last: float = 0.0
var gesture_active: bool = false
var pressing: bool = false
var press_pos: Vector2 = Vector2.ZERO
var press_time: float = 0.0
var dragging: bool = false
var long_fired: bool = false
var long_armed: bool = false
var box_active: bool = false
var box_a: Vector2 = Vector2.ZERO
var box_b: Vector2 = Vector2.ZERO
var rpressing: bool = false
var rpress_pos: Vector2 = Vector2.ZERO
var _last_tap_ms: int = 0
var _last_tap_pid: int = 0

const TERR_COL := {
	"plains": Color(0.62, 0.63, 0.46), "hills": Color(0.58, 0.50, 0.38), "mountain": Color(0.44, 0.43, 0.44),
	"forest": Color(0.32, 0.45, 0.31), "desert": Color(0.72, 0.62, 0.44), "urban": Color(0.44, 0.42, 0.41),
	"marsh": Color(0.36, 0.46, 0.40)}
const WEATHER_COL := {
	"clear": Color(0.95, 0.90, 0.55), "rain": Color(0.45, 0.60, 0.85), "snow": Color(0.95, 0.97, 1.0),
	"heat": Color(0.95, 0.55, 0.30), "mud": Color(0.55, 0.42, 0.30)}
const RES_COL := {
	"steel": Color(0.45, 0.50, 0.60), "coal": Color(0.20, 0.20, 0.22), "tungsten": Color(0.62, 0.35, 0.75),
	"copper": Color(0.90, 0.50, 0.20), "mercury": Color(0.30, 0.78, 0.78)}

func setup(w) -> void:
	world = w
	var tex: Texture2D = load("res://assets/maps/%s/province_id.png" % world.scn_id)
	id_img = tex.get_image()
	sprite = Sprite2D.new()
	sprite.centered = false
	sprite.texture = tex
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)
	var shader: Shader = load("res://shaders/map.gdshader")
	mat = ShaderMaterial.new()
	mat.shader = shader
	sprite.material = mat
	river_sprite = Sprite2D.new()
	river_sprite.centered = false
	river_sprite.texture = load("res://assets/maps/%s/rivers.png" % world.scn_id)
	river_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # v0.26: uzaktan bakista daha hafif
	add_child(river_sprite)
	overlay = Node2D.new()
	overlay.set_script(load("res://src/view/overlay.gd"))
	add_child(overlay)
	overlay.world = world
	overlay.view = self
	world.colors_changed.connect(refresh_front)
	world.neutral_changed.connect(on_neutral_changed)
	cam = Camera2D.new()
	add_child(cam)
	cam.enabled = true
	cam.make_current()
	# paletler
	pal_img = Image.create(1024, 8, false, Image.FORMAT_RGBA8)
	pal_tex = ImageTexture.create_from_image(pal_img)
	state_img = Image.create(1024, 8, false, Image.FORMAT_RGBA8)
	terr_img = Image.create(1024, 8, false, Image.FORMAT_RGBA8)
	var state_ids: Dictionary = {}
	var k: int = 0
	for sid in world.states.keys():
		state_ids[sid] = k
		k += 1
	for p in range(1, world.provs.size()):
		var pd: Dictionary = world.provs[p]
		var si: int = 0
		var sidn: String = pd["state"]
		if sidn != "" and state_ids.has(sidn):
			si = int(state_ids[sidn]) + 1
		var ci: int = 0
		if world.meta.has("countries"):
			ci = world.meta["neutral_colors"].keys().find(pd["country"]) + 1
		state_img.set_pixel(p % 1024, p / 1024, Color8(si & 255, (si >> 8) & 255, ci, 255))
		var tc: Color = TERR_COL.get(pd["terrain"], Color(0.8, 0.8, 0.8))
		if pd["blocked"] and not world.meta.has("countries"):
			tc = _blocked_color(pd)
		terr_img.set_pixel(p % 1024, p / 1024, tc)
	state_tex = ImageTexture.create_from_image(state_img)
	terr_tex = ImageTexture.create_from_image(terr_img)
	occ_img = Image.create(1024, 8, false, Image.FORMAT_RGBA8)
	occ_img.fill(Color(0, 0, 0, 0))
	occ_tex = ImageTexture.create_from_image(occ_img)
	var rel_path: String = "res://assets/maps/%s/relief.png" % world.scn_id
	var rel_img: Image = null
	if ResourceLoader.exists(rel_path):
		rel_img = (load(rel_path) as Texture2D).get_image()
	if rel_img != null:
		if rel_img.is_compressed():
			rel_img.decompress()
		rel_img.generate_mipmaps()   # v0.32: uzaktan bakista titreme ve gereksiz bellek okumasi olmasin
	else:
		rel_img = Image.create(1, 1, false, Image.FORMAT_RGBA8)
		rel_img.fill(Color(0.0, 0.5, 0.5, 1.0))   # duz arazi (dosya yoksa golge bozulmasin)
	relief_tex = ImageTexture.create_from_image(rel_img)
	mat.set_shader_parameter("relief_map", relief_tex)
	mat.set_shader_parameter("id_map", tex)
	mat.set_shader_parameter("palette", pal_tex)
	mat.set_shader_parameter("state_map", state_tex)
	mat.set_shader_parameter("terr_palette", terr_tex)
	mat.set_shader_parameter("occ_map", occ_tex)
	mat.set_shader_parameter("map_size", Vector2(world.map_w, world.map_h))
	mat.set_shader_parameter("pal_w", float(PAL_W))
	_state_index = state_ids
	fit_camera()
	refresh_colors()

var _state_index: Dictionary = {}

func state_shader_id(sid: String) -> float:
	if _state_index.has(sid):
		return float(int(_state_index[sid]) + 1)
	return -1.0

func fit_camera() -> void:
	var vp: Vector2 = get_viewport_rect().size
	min_zoom = max(0.12, min(vp.x / float(world.map_w), vp.y / float(world.map_h)) * 0.9)
	if world.meta.has("countries"):
		min_zoom = 0.12
	var z: float = max(min_zoom, 1.0 if world.meta.has("countries") else 0.34)
	cam.zoom = Vector2(z, z)
	var mad: int = int(world.city_index.get(world.meta_str("start_city", "Madrid"), 1))
	cam.position = world.provs[mad]["label"]

func _blocked_color(pd: Dictionary) -> Color:
	var nc: Dictionary = world.meta.get("neutral_colors", {})
	var cty: String = String(pd.get("country", ""))
	if nc.has(cty):
		var a: Array = nc[cty]
		return Color(float(a[0]), float(a[1]), float(a[2]))
	return Color(0.66, 0.66, 0.68) if cty == "OUT" else Color(0.60, 0.74, 0.60)

func on_neutral_changed() -> void:
	for p in range(1, world.provs.size()):
		var pd: Dictionary = world.provs[p]
		var tc: Color = TERR_COL.get(pd["terrain"], Color(0.8, 0.8, 0.8))
		if pd["blocked"] and not world.meta.has("countries"):
			tc = _blocked_color(pd)
		terr_img.set_pixel(p % 1024, p / 1024, tc)
	terr_tex.update(terr_img)
	colors_dirty = true

func set_mode(m: int) -> void:
	mode = m
	colors_dirty = true

func refresh_front() -> void:
	# v0.48: SİYASİ modda palet yalnızca gerçek ctrl/cep değişiminde yeniden yapılır.
	# _check_pockets (6 saatte bir) ve _daily her gün koşulsuz sinyal yayınlıyordu; 4946 illik
	# palet yeniden yapımı günde 4-5 kez (en yüksek hızda saniyede 20+ kez) koşuyordu.
	# İkmal/hava modları günlük tazelik ister; siyasi/arazi modunda ctrl değişmedikçe
	# palet birebir aynıdır — bayrağı yalnız dünya tutan (world) set eder.
	if (mode == MODE_POLITICAL or mode == MODE_TERRAIN) and not world._palette_dirty:
		return
	world._palette_dirty = false
	# cephe hatlari / ordu planlari degistince overlay'i yeniden kurmasini iste
	colors_dirty = true
	if overlay != null and overlay.get("script") != null and overlay.has_method("mark_front_dirty"):
		overlay.mark_front_dirty()

func refresh_colors() -> void:
	colors_dirty = true

func _has_pocketed(p: int, side: int) -> bool:
	for id in world.prov_units[p]:
		var d = world.divisions[id]
		if d.side == side and d.pocketed:
			return true
	return false

func _mode_color(p: int) -> Color:
	var pd: Dictionary = world.provs[p]
	if pd["blocked"]:
		return _blocked_color(pd)
	var side: int = world.ctrl[p]
	var sid: String = pd["state"]
	var st: Dictionary = world.states.get(sid, {})
	if mode == MODE_POLITICAL:
		# v0.49: RENK KONTROLENCENE GORE. Onceki kural ulke rengini her zaman one cikariyordu:
		# Turkiye Irak'i isgal/ilhak etse de Irak pasteli, Almanya Beneluksu alsa da Belcik
		# pasteli gorunuyordu ("ilhaktan sonra renkler degismedi").
		# Yeni kural (HOI4 gibi):
		#  - Tarafin BASSTAN BERI topragi ya da tarafa bagli ulke (muttefik/katilan) -> ulke rengi.
		#  - Sonradan alinan yabanci toprak -> KONTROL EDEN tarafin rengi (+ asil sahibin taramasi,
		#    bkz. _rebuild_palette; ilhakta tarama kalkar).
		var cty: String = world.country_of_prov(p)
		if side == 1 or side == 2:
			# v0.49: ILHAK edilen toprak her zaman tarafin rengindedir (Irak->Turkiye,
			# Beneluks->Almanya); kurucu ulke pasteli geri gelmez.
			if int(world.annex_provs.get(p, 0)) == side:
				return world.sides[side]["color"]
			var own_side: bool = (p < world.start_ctrl.size() and String(world.start_ctrl[p]) == world.SIDE_KEYS[side]) \
					or world.country_on_side(cty, side)
			if own_side and cty != "" and world.meta.get("neutral_colors", {}).has(cty):
				return world.nation_color(cty)
			return world.sides[side]["color"]
		if cty != "" and world.meta.get("neutral_colors", {}).has(cty):
			return world.nation_color(cty)
		return Color(0.7, 0.7, 0.7)
	elif mode == MODE_TERRAIN:
		return TERR_COL.get(pd["terrain"], Color(0.8, 0.8, 0.8))
	elif mode == MODE_SUPPLY:
		# oyuncunun ikmal agi: yesil = bol, kirmizi = yok, mor = kusatilmis birlik var
		var ps: int = world.player_side
		if side != ps:
			if side == 1 or side == 2:
				return Color(0.74, 0.74, 0.78)
			return Color(0.78, 0.78, 0.78)
		if _has_pocketed(p, ps) or not world.is_linked(ps, p):
			return Color(0.50, 0.12, 0.60)
		var lvl: float = world.supply_level(ps, p)
		return Color(0.85, 0.15, 0.15).lerp(Color(0.2, 0.75, 0.25), clamp(lvl * 1.4, 0.0, 1.0))
	elif mode == MODE_WEATHER:
		var wc: Color = WEATHER_COL.get(world.weather_at(p), Color.WHITE)
		if side == 1 or side == 2:
			return wc.lerp(world.sides[side]["color"], 0.12)
		return wc
	elif mode == MODE_RESOURCE:
		if st.is_empty():
			return Color(0.9, 0.9, 0.9)
		var best: String = ""
		var bv: int = 0
		for k in st["res"].keys():
			if int(st["res"][k]) > bv:
				bv = int(st["res"][k])
				best = k
		if best == "":
			return Color(0.92, 0.92, 0.88)
		return RES_COL.get(best, Color(0.8, 0.8, 0.8))
	elif mode == MODE_RIVER:
		return Color(0.93, 0.92, 0.86)
	elif mode == MODE_MOUNTAIN:
		var t: String = pd["terrain"]
		if t == "mountain":
			return Color(0.40, 0.38, 0.42)
		elif t == "hills":
			return Color(0.72, 0.62, 0.50)
		elif t == "forest":
			return Color(0.62, 0.74, 0.58)
		return Color(0.90, 0.90, 0.84)
	elif mode == MODE_AIR:
		var sidv: String = String(pd["state"])
		if sidv != "" and world.air_sup.has(sidv):
			return Color(0.85, 0.25, 0.2).lerp(Color(0.2, 0.6, 0.95), world.air_share(sidv, world.player_side))
		if side == 1 or side == 2:
			return world.sides[side]["color"].lerp(Color(0.92, 0.92, 0.92), 0.65)
		return Color(0.88, 0.88, 0.88)
	elif mode == MODE_INFRA:
		var inf: int = world.infra_eff(p)
		return Color(0.95, 0.93, 0.85).lerp(Color(0.18, 0.35, 0.65), float(inf) / 5.0)
	return Color.WHITE

func _rebuild_palette() -> void:
	pal_img.set_pixel(0, 0, Color(0.18, 0.30, 0.40, 1.0))
	occ_img.set_pixel(0, 0, Color(0, 0, 0, 0))
	for p in range(1, world.provs.size()):
		var pc: Color = _mode_color(p)
		if tint.has(p):
			var tc: Color = tint[p]
			pc = pc.lerp(Color(tc.r, tc.g, tc.b, 1.0), tc.a)
		pal_img.set_pixel(p % 1024, p / 1024, pc)
		var oc := Color(0, 0, 0, 0)
		if mode == MODE_POLITICAL and not world.provs[p]["blocked"]:
			var side: int = int(world.ctrl[p])
			if (side == 1 or side == 2) and p < world.start_ctrl.size():
				var sk: String = String(world.start_ctrl[p])
				var home_cty: String = world.country_of_prov(p)
				# v0.49: isgal taramasi yalniz "yabanci toprak" icin cizilir; tarafa bagli
				# ulkenin kendi topragi (müttefik Belcik gibi) isgal gorunmez.
				var foreign: bool = sk != "" and sk != world.SIDE_KEYS[side] and not world.country_on_side(home_cty, side)
				if foreign:
					var oidx: int = world.SIDE_KEYS.find(sk)
					if oidx == 1 or oidx == 2:
						var base_oc: Color = world.sides[oidx]["color"]
						oc = Color(base_oc.r, base_oc.g, base_oc.b, 1.0)
					elif home_cty != "":
						# v0.49: isgal edilen her ulke (Irak/Suriye/Beneluks...) kendi
						# rengiyle taramalanir; eskiden yalniz meta.neutrals uyeleri ciziliyordu.
						oc = world.nation_color(home_cty)
		occ_img.set_pixel(p % 1024, p / 1024, oc)
	pal_tex.update(pal_img)
	occ_tex.update(occ_img)
	colors_dirty = false

func mode_hint() -> String:
	if mode == MODE_SUPPLY:
		return "İkmal: yeşil=bol, kırmızı=yok, mor=kuşatılmış (başkent/limana kara yolu yok)"
	elif mode == MODE_WEATHER:
		return "Hava Durumu: açık=sarı, yağmur=mavi, kar=beyaz, sıcak=turuncu, çamur=kahve"
	elif mode == MODE_RESOURCE:
		return "Kaynak: çelik=gri, kömür=siyah, tungsten=mor, bakır=turuncu, cıva=turkuaz"
	elif mode == MODE_INFRA:
		return "Altyapı: koyu mavi = yüksek (bombardıman altyapıyı düşürür)"
	elif mode == MODE_AIR:
		return "Hava: mavi = senin hava üstünlüğün, kırmızı = düşmanın, soluk = faaliyet yok"
	elif mode == MODE_RIVER:
		return "Nehirler yakınlaştırınca belirir; geçiş saldırıyı zayıflatır"
	elif mode == MODE_TERRAIN:
		return "Arazi: ova, tepelik, dağ, orman, bataklık, şehir"
	return ""

func _process(delta: float) -> void:
	if world == null:
		return
	if colors_dirty:
		_rebuild_palette()
	var z: float = cam.zoom.x
	mat.set_shader_parameter("zoom", z)
	mat.set_shader_parameter("sel_prov", float(sel_prov))
	var sst: float = -1.0
	if sel_prov > 0:
		sst = state_shader_id(world.provs[sel_prov]["state"])
	mat.set_shader_parameter("sel_state", sst)
	mat.set_shader_parameter("prov_border", clamp((z - 0.22) / 0.25, 0.0, 1.0))
	mat.set_shader_parameter("state_a", clampf((z - 0.4) / 0.08, 0.0, 1.0) if world.meta.has("countries") else 1.0)
	if world.meta.has("countries"):
		mat.set_shader_parameter("prov_border", clampf((z - 0.7) / 0.15, 0.0, 1.0))
	var tmix: float = 0.0
	var psat: float = 0.56
	var rstr: float = clamp(0.65 + (z - 0.25) * 0.55, 0.60, 1.20)
	if mode == MODE_POLITICAL:
		# Uzaktan HOI4 soluk siyasi renk; yakinlastirinca arazi ve 3D kabartma one cikar
		tmix = clamp((z - 0.28) / 0.62, 0.0, 1.0) * 0.50 + 0.08
		psat = lerpf(0.50, 0.70, clampf((z - 0.25) / 0.55, 0.0, 1.0))
	elif mode == MODE_TERRAIN or mode == MODE_MOUNTAIN:
		psat = 0.78
		rstr = clamp(0.95 + (z - 0.25) * 0.45, 0.90, 1.35)
	elif mode == MODE_RIVER:
		tmix = clamp((z - 0.30) / 0.6, 0.0, 1.0) * 0.45 + 0.12
		psat = 0.52
	if world.meta.has("countries") and mode == MODE_POLITICAL:
		# Ulke renkleri yakindan da net gorunsun; arazi dokusu hafif katman olarak kalsin
		tmix = clampf((z - 0.45) / 0.70, 0.0, 1.0) * 0.24 + 0.05
		psat = lerpf(0.58, 0.76, clampf((z - 0.25) / 0.55, 0.0, 1.0))
	mat.set_shader_parameter("terrain_mix", tmix)
	mat.set_shader_parameter("political_sat", psat)
	mat.set_shader_parameter("relief_strength", rstr)
	var ra: float = clamp((z - 0.30) / 0.34, 0.0, 1.0)
	if mode == MODE_RIVER:
		ra = 1.0
	if world.meta.has("countries") and mode != MODE_RIVER:
		ra = clampf((z - 0.7) / 0.15, 0.0, 1.0)
	river_sprite.visible = ra > 0.0
	river_sprite.modulate = Color(0.76, 0.90, 1.0, ra * 0.92)
	if pressing and not dragging and not long_armed:
		press_time += delta
		if press_time > 0.45:
			long_armed = true
			Input.vibrate_handheld(25)

# ------------------------------------------------------------------ girdi
func screen_to_map(sp: Vector2) -> Vector2:
	return get_canvas_transform().affine_inverse() * sp

func world_to_screen(mp: Vector2) -> Vector2:
	return get_canvas_transform() * mp

func _pick_or_bubble(sp: Vector2) -> int:
	if overlay != null and overlay.has_method("bubble_at"):
		var b: int = overlay.bubble_at(screen_to_map(sp))
		if b > 0:
			return b
	return pick(sp)

func pick(sp: Vector2) -> int:
	var m: Vector2 = screen_to_map(sp)
	var x: int = int(m.x)
	var y: int = int(m.y)
	if x < 0 or y < 0 or x >= id_img.get_width() or y >= id_img.get_height():
		return 0
	var c: Color = id_img.get_pixel(x, y)
	return int(round(c.r * 255.0)) + int(round(c.g * 255.0)) * 256

func zoom_at(sp: Vector2, factor: float) -> void:
	var before: Vector2 = screen_to_map(sp)
	var z: float = clamp(cam.zoom.x * factor, min_zoom, max_zoom)
	cam.zoom = Vector2(z, z)
	cam.force_update_scroll()
	var after: Vector2 = screen_to_map(sp)
	cam.position += before - after
	_clamp_cam()

func _clamp_cam() -> void:
	cam.position.x = clamp(cam.position.x, 0.0, float(world.map_w))
	cam.position.y = clamp(cam.position.y, 0.0, float(world.map_h))

func focus_on(p: int) -> void:
	cam.position = world.provs[p]["label"]
	_clamp_cam()

func _finish_box() -> void:
	var r: Rect2 = Rect2(box_a, box_b - box_a).abs()
	box_active = false
	box_selected.emit(r)

func _unhandled_input(event: InputEvent) -> void:
	if world == null:
		return
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			touches[st.index] = st.position
		else:
			touches.erase(st.index)
		if touches.size() >= 2:
			gesture_active = true
			pressing = false
			dragging = false
			long_armed = false
			box_active = false
			pinch_last = _pinch_dist()
		elif touches.size() == 0:
			gesture_active = false
		return
	if event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		touches[sd.index] = sd.position
		if touches.size() >= 2:
			var d: float = _pinch_dist()
			if pinch_last > 1.0 and d > 1.0:
				var mid: Vector2 = Vector2.ZERO
				for k in touches.keys():
					mid += touches[k]
				mid /= float(touches.size())
				zoom_at(mid, d / pinch_last)
			pinch_last = d
		return
	if gesture_active:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			zoom_at(mb.position, 1.15)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			zoom_at(mb.position, 1.0 / 1.15)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				pressing = true
				press_pos = mb.position
				press_time = 0.0
				dragging = false
				long_fired = false
				long_armed = false
				box_active = false
			else:
				if pressing:
					if box_active:
						_finish_box()
					elif long_armed:
						province_long_pressed.emit(pick(press_pos))
					elif not dragging:
						# v0.33: ordu sayaci = ordu dokunusu; sayacin disi = sehir dokunusu
						var cp: int = overlay.counter_at(screen_to_map(mb.position)) if overlay != null and overlay.has_method("counter_at") else 0
						var tp: int = cp if cp > 0 else _pick_or_bubble(mb.position)
						var now_ms: int = Time.get_ticks_msec()
						if tp > 0 and tp == _last_tap_pid and now_ms - _last_tap_ms <= 330:
							_last_tap_pid = 0
							_last_tap_ms = 0
							province_double_tapped.emit(tp)
						else:
							_last_tap_pid = tp
							_last_tap_ms = now_ms
							if cp > 0:
								army_tapped.emit(tp)
							else:
								province_tapped.emit(tp)
				pressing = false
				long_armed = false
				box_active = false
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				rpressing = true
				rpress_pos = mb.position
				box_active = false
			else:
				if rpressing:
					if box_active:
						_finish_box()
					else:
						province_long_pressed.emit(pick(mb.position))
				rpressing = false
				box_active = false
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if rpressing:
			if not box_active and mm.position.distance_to(rpress_pos) > 12.0:
				box_active = true
				box_a = rpress_pos
			if box_active:
				box_b = mm.position
		elif pressing:
			if long_armed:
				if not box_active and mm.position.distance_to(press_pos) > 14.0:
					box_active = true
					box_a = press_pos
				if box_active:
					box_b = mm.position
			else:
				if not dragging and mm.position.distance_to(press_pos) > 14.0:
					dragging = true
				if dragging:
					cam.position -= mm.relative / cam.zoom.x
					_clamp_cam()

func _pinch_dist() -> float:
	var pts: Array = touches.values()
	if pts.size() < 2:
		return 0.0
	return (pts[0] as Vector2).distance_to(pts[1] as Vector2)

# ui.gd: savunma hatti cizim modundaki aday bolgeler ve taslak hat (kapaliyken bos)
func set_line_draw(cand: Dictionary, draft: Array) -> void:
	line_cand = cand
	line_draft = draft
	line_rev += 1

# overlay.gd: ofansif hat boyamasi (hedef hatti, kazanilan iller). Degismediyse palet yenilenmez.
func set_tint(t: Dictionary) -> void:
	if t.hash() == tint.hash():
		return
	tint = t
	colors_dirty = true

# ui.gd: ofansif hat cizim modu taslagi (kapaliyken bos sozluk)
func set_off_draw(d: Dictionary) -> void:
	off_draft = d
	off_rev += 1
