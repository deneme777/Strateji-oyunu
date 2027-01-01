extends CanvasLayer
## HOI4 duzeni: solda ordu paneli, altta ortada general/ordular bolumu (plan seridi + ordu kartlari), sagda insa paneli.
## Secim/emir denetleyicisi de burada. (v0.20: savas plani sistemi kaldirildi; savas sistemi temelden yeniden kurulacak.)

const BarTheme := preload("res://src/ui/army_bar/bar_theme.gd")
const ArmyBarScript := preload("res://src/ui/army_bar/army_bar.gd")
const SfxScript := preload("res://src/audio/sfx.gd")   # v0.50 (fork): ses efektleri + arkaplan muzigi

var sfx: Node = null   # v0.50: dosyalar yoksa sessiz calisir (play() kopekli)

const HOURS_PER_SEC := [0.0, 3.0, 8.0, 20.0, 48.0, 120.0]
const TERR_TR := {"plains": "Ova", "hills": "Tepelik", "mountain": "Dağ", "forest": "Orman", "marsh": "Bataklık", "urban": "Şehir", "desert": "Çöl"}
const WEATHER_TR := {"clear": "Açık", "rain": "Yağmur", "snow": "Kar", "heat": "Sıcak", "mud": "Çamur"}
var dipl_box: VBoxContainer

var world
var view
var speed: int = 0
var speed_before: int = 2
var auto_pause: bool = false
var _drag_scrolls: Array = []   # v0.50 (fork): dokunmatik suruklemeyle kayan paneller
var alert_hide_ms: int = 0
var alert_last: Dictionary = {}
var game_started: bool = false
var multi_mode: bool = false
var order_mode: bool = false
var transport_mode: bool = false
# savunma hatti cizim modu (v0.21)
var line_draw: bool = false
var line_units: Array = []        # hatta atanacak birlikler (cizim basladiginda secimden alinir)
var line_edit: int = -1            # duzenlenen hat (-1: yok)
var line_pick: Array = []         # dokunulan (taslak) bolgeler
var line_auto: bool = false       # "Oto hat" secili mi (yalniz tek bolge secili iken)
var line_country: String = ""     # secili bolgenin yuzlestigi ulke (oto hat icin)
var line_cand: Dictionary = {}    # cizilebilir sinir bolgeleri: il -> [ulke etiketleri]
var line_panel: PanelContainer
var line_info: Label
var btn_line_single: Button
var btn_line_auto: Button
var btn_line_ok: Button
var btn_line_cancel: Button
# ofansif (taarruz) hatti cizim modu (v0.23)
var off_draw: bool = false
var off_aid: int = -1             # plani cizilen ordu
var off_taps: Array = []          # dokunulan hedef bolgeleri (hat bunlari dusman topragindan birlestirir)
var off_prev: Dictionary = {}     # son onizleme (offense.preview)
var off_panel: PanelContainer
var off_info: Label
var btn_off_back: Button
var btn_off_ok: Button
var btn_off_del: Button
var btn_off_cancel: Button
var btn_off_next: Button   # v0.27: asama ekle
var btn_off_pop: Button    # v0.27: son asamayi sil
var vd_panel: Control = null   # v0.24: YZ gorusu ayrinti penceresi
var vd_info: Label
var vd_aid: int = -1
var jr_panel: PanelContainer   # v0.28 savas gunlugu
var jr_info: Label
const CLIP_MAX := 120000   # v0.29: pano icin parca boyu (karakter); buyuk metin Android panosuna sigmiyor
var _jr_part: int = 0
var _jr_full: bool = false
const AUTOSAVE_MIN_MS := 60000
var _autosave_ms: int = -AUTOSAVE_MIN_MS
var sel_prov: int = 0
var sel_state: String = ""
var sel_army: int = -1
var acc: float = 0.0

var root: Control
var date_label: Label
var status_label: Label
var mode_opt: OptionButton
var speed_btns: Array = []
var log_label: Label
var hint_label: Label
var messages: Array = []
var tools_panel: PanelContainer
var btn_multi: Button
var btn_order: Button
# ordu paneli (sol)
var army_panel: PanelContainer
var color_btn: Button
var name_edit: LineEdit
var palette_box: GridContainer
var gen_btn: Button
var info_label: Label
var army_scroll: ScrollContainer
var unit_box: VBoxContainer
var new_army_btn: Button
var join_row: HBoxContainer
var join_opt: OptionButton
var join_ids: Array = []
var join_sig: String = ""
var panel_ids: Array = []
var panel_ids_shown: Array = []
var rows: Dictionary = {}
# alt orta: general / ordular bolumu (ArmyBar)
var army_bar
# diger
var chip: PanelContainer
var chip_label: Label
var build_panel: PanelContainer
var build_summary: Label
var state_list: ItemList
var state_ids: Array = []
var state_detail: Label
var queue_list: ItemList
var train_box: VBoxContainer
var last_trainable: Array = []
var train_queue_box: VBoxContainer = null   # v0.50: suren egitimler (iptal edilebilir)
var last_train_queue_sig: String = ""
var _top_sig: String = ""
var _chip_sig: String = ""
var _build_sig: String = ""
var _battle_sig: String = ""
var alert_panel: PanelContainer
var alert_label: Label
var alert_prov: int = 0
var alert_lines: Array = []
var cmd_panel: PanelContainer
var cmd_list: VBoxContainer
var event_panel: PanelContainer
var event_title: Label
var event_text: Label
var event_opts: VBoxContainer
var menu_panel: PanelContainer
var help_panel: PanelContainer
var side_panel: PanelContainer
var load_btn: Button
var nation_panel: PanelContainer
var diplo_panel: PanelContainer
var diplo_tag: String = ""
var diplo_title: Label
var diplo_meta: Label
var diplo_stats: Label
var diplo_active: Label
var diplo_btns: Dictionary = {}
var country_opt: OptionButton
var war_panel: PanelContainer
var war_body: Label
var peace_panel: PanelContainer
var peace_hdr_lbl: Label
var peace_list: VBoxContainer
var peace_mode: String = "take"
var nation_box: VBoxContainer
var nation_sig: String = ""
var victory_panel: PanelContainer
var victory_label: Label
# --- v0.5: HOI4 ust bar + muharebe paneli
var top_flag: TextureRect
var lbl_pp: Label
var lbl_man: Label
var lbl_air: Label
var lbl_eq: Label
var lbl_civ: Label
var lbl_mil: Label
var battle_panel: PanelContainer
var battle_title: Label
var battle_bar: ProgressBar
var battle_bar_fg: StyleBoxFlat
var battle_bar_bg: StyleBoxFlat
var battle_info_lbl: Label
var battle_mods_lbl: Label
var battle_prov: int = 0

var cmd_title: Label
var dipl_panel: PanelContainer
var dipl_label: Label
var nation_scroll: ScrollContainer
var nation_t2: Label
var nation_section: String = ""
var start_banner: PanelContainer
var multi_box: VBoxContainer
var multi_sig: String = ""
var multi_aids: Array = []
var multi_target: int = -1
var manual_banner: PanelContainer
var prod_panel: PanelContainer
var prod_info: Label
var prod_rows: Dictionary = {}
var air_panel: PanelContainer
var air_stock_lbl: Label
var air_list: VBoxContainer
var air_sig: String = ""
var air_pick: String = ""
var air_pick_wing: int = -1
var air_banner: PanelContainer
var air_banner_lbl: Label
var battle_rt: RichTextLabel
# v0.33: ordu dokunusu (sayac) ile sehir dokunusu ayri; secim varken tek dokunus, cift dokunus ihtimali icin kisa bekler
const DBL_WAIT_MS := 340
var _pend_pid: int = -1
var _pend_army: bool = false
var support_mode: bool = false
var _support_ms: int = -1000   # destek emri verildigi an (hemen ardindan gelen cift dokunus yok sayilir)
var btn_support: Button
var btn_line_add: Button
var btn_line_del: Button
var _pend_ms: int = 0
var _row_dragging: bool = false
var _row_drag_y0: float = 0.0
var _row_scroll0: float = 0.0
var _row_drag_active: bool = false
var _row_drag_block_ms: int = 0

# ------------------------------------------------------------------ yardimcilar
func _dark(alpha: float = 0.86) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.065, 0.080, alpha)
	sb.border_color = Color(0.50, 0.41, 0.24, 0.90)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	sb.shadow_size = 4
	sb.content_margin_left = 7.0
	sb.content_margin_right = 7.0
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 4.0
	return sb

func _panel(parent: Node, alpha: float = 0.8) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _dark(alpha))
	parent.add_child(pc)
	return pc

func _btn(text: String, cb: Callable, parent: Node, w: float = 0.0, h: float = 40.0, fs: int = 0, toggle: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(w, h)
	b.toggle_mode = toggle
	if fs > 0:
		b.add_theme_font_size_override("font_size", fs)
	b.focus_mode = Control.FOCUS_NONE
	_style_color(b, Color(0.11, 0.13, 0.16, 0.95), Color(0.46, 0.38, 0.22, 0.88), 1)
	if toggle:
		b.toggled.connect(cb)
	else:
		b.pressed.connect(cb)
	b.pressed.connect(func() -> void:   # v0.50: buton tik sesi (dosya yoksa sessiz)
		if sfx != null:
			sfx.play("ui_click", -10.0, 0.06))
	parent.add_child(b)
	return b

func _label(text: String, parent: Node, fs: int = 0, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	if fs > 0:
		l.add_theme_font_size_override("font_size", fs)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l

func _outline(l: Label, size: int = 5) -> void:
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", size)

func _style_color(b: Button, bg: Color, border: Color, bw: int = 3) -> void:
	var nb := StyleBoxFlat.new()
	nb.bg_color = bg
	nb.border_color = border
	nb.set_border_width_all(bw)
	nb.set_corner_radius_all(4)
	var hb: StyleBoxFlat = nb.duplicate()
	hb.bg_color = bg.lightened(0.12)
	hb.border_color = border.lightened(0.28)
	var pb: StyleBoxFlat = nb.duplicate()
	pb.bg_color = bg.darkened(0.28)
	pb.border_color = border.darkened(0.2)
	var db: StyleBoxFlat = nb.duplicate()
	db.bg_color = Color(bg.r, bg.g, bg.b, 0.4)
	db.border_color = Color(border.r, border.g, border.b, 0.4)
	b.add_theme_stylebox_override("normal", nb)
	b.add_theme_stylebox_override("hover", hb)
	b.add_theme_stylebox_override("pressed", pb)
	b.add_theme_stylebox_override("disabled", db)
	b.add_theme_color_override("font_color", Color(0.92, 0.89, 0.78))
	b.add_theme_color_override("font_hover_color", Color(1, 0.97, 0.85))
	b.add_theme_color_override("font_pressed_color", Color(0.85, 0.8, 0.65))
	b.add_theme_color_override("font_disabled_color", Color(0.6, 0.58, 0.5))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

func _icon(iname: String) -> Texture2D:
	return load("res://assets/icons/%s.png" % iname)


# Ust bar menu butonu: genis ekranda ikon + yazi, dar ekranda sadece ikon (tooltip'li)
func _top_btn(text: String, icon_name: String, cb: Callable, parent: Node, tip: String) -> Button:
	var compact: bool = get_viewport().get_visible_rect().size.x < 1750.0
	var b := Button.new()
	b.custom_minimum_size = Vector2(40.0 if compact else 92.0, 34)
	b.tooltip_text = tip
	b.pressed.connect(cb)
	parent.add_child(b)
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 4)
	b.add_child(h)
	var tr := TextureRect.new()
	tr.texture = _icon(icon_name)
	tr.custom_minimum_size = Vector2(24, 24)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(tr)
	if not compact:
		var l := Label.new()
		l.text = text
		l.add_theme_font_size_override("font_size", 12)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(l)
	return b

func _chip(parent: Node, iname: String) -> Label:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 2)
	parent.add_child(h)
	var tr := TextureRect.new()
	tr.texture = _icon(iname)
	tr.custom_minimum_size = Vector2(20, 20)
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	h.add_child(tr)
	var l := _label("-", h, 14)
	l.add_theme_color_override("font_color", Color(0.93, 0.9, 0.78))
	return l

# ------------------------------------------------------------------ kurulum
func setup(w, v) -> void:
	world = w
	view = v
	root = Control.new()
	var th := Theme.new()
	th.default_font_size = 17
	th.set_color("font_color", "Label", Color(0.92, 0.89, 0.78))
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(0.13, 0.15, 0.19)
	bs.border_color = Color(0.44, 0.36, 0.20)
	bs.set_border_width_all(2)
	bs.set_corner_radius_all(4)
	bs.content_margin_left = 8.0
	bs.content_margin_right = 8.0
	bs.content_margin_top = 4.0
	bs.content_margin_bottom = 4.0
	th.set_stylebox("normal", "Button", bs)
	var bhv: StyleBoxFlat = bs.duplicate()
	bhv.bg_color = Color(0.20, 0.23, 0.28)
	bhv.border_color = Color(0.70, 0.58, 0.32)
	th.set_stylebox("hover", "Button", bhv)
	var bprs: StyleBoxFlat = bs.duplicate()
	bprs.bg_color = Color(0.07, 0.08, 0.11)
	th.set_stylebox("pressed", "Button", bprs)
	var bdis: StyleBoxFlat = bs.duplicate()
	bdis.bg_color = Color(0.13, 0.15, 0.19, 0.45)
	th.set_stylebox("disabled", "Button", bdis)
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_color("font_color", "Button", Color(0.92, 0.89, 0.78))
	th.set_color("font_hover_color", "Button", Color(1, 0.97, 0.85))
	var le := StyleBoxFlat.new()
	le.bg_color = Color(0.04, 0.05, 0.07)
	le.border_color = Color(0.44, 0.36, 0.20)
	le.set_border_width_all(2)
	le.set_corner_radius_all(3)
	le.content_margin_left = 6.0
	le.content_margin_right = 6.0
	th.set_stylebox("normal", "LineEdit", le)
	var lef: StyleBoxFlat = le.duplicate()
	lef.border_color = Color(0.75, 0.62, 0.35)
	th.set_stylebox("focus", "LineEdit", lef)
	var pop := StyleBoxFlat.new()
	pop.bg_color = Color(0.07, 0.08, 0.11, 0.98)
	pop.border_color = Color(0.44, 0.36, 0.20)
	pop.set_border_width_all(2)
	th.set_stylebox("panel", "PopupMenu", pop)
	th.set_color("font_color", "PopupMenu", Color(0.92, 0.89, 0.78))
	th.set_color("font_hover_color", "PopupMenu", Color(1, 0.97, 0.85))
	var il := StyleBoxFlat.new()
	il.bg_color = Color(0.04, 0.05, 0.07)
	il.border_color = Color(0.44, 0.36, 0.20)
	il.set_border_width_all(1)
	th.set_stylebox("panel", "ItemList", il)
	var ils := StyleBoxFlat.new()
	ils.bg_color = Color(0.32, 0.27, 0.13)
	th.set_stylebox("selected", "ItemList", ils)
	th.set_color("font_color", "ItemList", Color(0.9, 0.87, 0.76))
	root.theme = th
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# v0.50 (fork): ses yoneticisi — efekt dosyalari yoksa hicbir sey calismaz, hata da vermez
	sfx = SfxScript.new()
	add_child(sfx)
	_build_topbar()
	_build_log()
	_build_tools()
	_build_army_panel()
	_build_bottom()
	_build_chip()
	_build_battle_panel()
	_build_build_panel()
	_build_alert()
	_build_commander()
	_build_event_panel()
	_build_menu()
	_build_side_panel()
	_build_help()
	_build_nation_panel()
	_build_diplo_panel()
	_build_war_panel()
	_build_peace_panel()
	_build_dipl()
	_build_start_banner()
	_build_manual_banner()
	_build_prod_panel()
	_build_air_panel()
	_build_victory()
	view.province_tapped.connect(_on_tapped)
	view.army_tapped.connect(_on_army_tapped)
	view.province_double_tapped.connect(_on_double_tapped)
	view.province_long_pressed.connect(_on_long)
	view.box_selected.connect(_on_box)
	world.log_msg.connect(_on_log)
	world.event_fired.connect(_on_event)
	world.alert.connect(_on_alert)
	world.autosave.connect(_on_autosave)
	world.game_ended.connect(_on_game_ended)
	world.peace_conference_ready.connect(_on_peace_conference_ready)
	world.colors_changed.connect(view.refresh_colors)
	# v0.50 (fork): dikey parmak suruklemesinde paneller iceriginden kayar
	_collect_scroll_containers(root)
	_refresh_all()

# v0.50 (fork): agactaki tum ScrollContainer'lari dokunmatik kaydirma havuzuna kaydet
func _collect_scroll_containers(node: Node) -> void:
	if node is ScrollContainer:
		_setup_touch_scroll(node)
	for ch in node.get_children():
		_collect_scroll_containers(ch)

func _setup_touch_scroll(sc: ScrollContainer) -> void:
	if sc == null:
		return
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sc.follow_focus = true
	sc.scroll_deadzone = 8
	if not _drag_scrolls.has(sc):
		_drag_scrolls.append(sc)

func _input(ev: InputEvent) -> void:
	if ev is InputEventScreenDrag:
		var sd: InputEventScreenDrag = ev as InputEventScreenDrag
		if absf(sd.relative.y) > absf(sd.relative.x) * 0.55:
			for item in _drag_scrolls:
				if item != null and is_instance_valid(item):
					var sc: ScrollContainer = item as ScrollContainer
					if sc.is_visible_in_tree() and sc.get_global_rect().has_point(sd.position):
						sc.scroll_vertical = maxi(0, sc.scroll_vertical - int(round(sd.relative.y)))
						break

func _country_flag_tex(tag: String, s: int) -> Texture2D:
	var t: String = tag.to_upper()
	if t == "" or t == "FRA" or t == "GER":
		return _icon(_flag_name(s))
	var img := Image.create(46, 30, false, Image.FORMAT_RGBA8)
	if t == "TUR":
		img.fill(Color(0.89, 0.04, 0.09))
		# White crescent
		for y in range(30):
			for x in range(46):
				var dx1: float = x - 18.0
				var dy1: float = y - 15.0
				var dx2: float = x - 20.5
				var dy2: float = y - 15.0
				if dx1 * dx1 + dy1 * dy1 <= 64.0 and dx2 * dx2 + dy2 * dy2 >= 40.0:
					img.set_pixel(x, y, Color.WHITE)
		# White star dot
		for y2 in range(12, 19):
			for x2 in range(25, 32):
				var ddx: float = x2 - 28.0
				var ddy: float = y2 - 15.0
				if ddx * ddx + ddy * ddy <= 7.5:
					img.set_pixel(x2, y2, Color.WHITE)
	elif t == "ITA":
		img.fill_rect(Rect2i(0, 0, 15, 30), Color(0.0, 0.55, 0.27))
		img.fill_rect(Rect2i(15, 0, 16, 30), Color.WHITE)
		img.fill_rect(Rect2i(31, 0, 15, 30), Color(0.81, 0.17, 0.21))
	elif t == "HUN":
		img.fill_rect(Rect2i(0, 0, 46, 10), Color(0.81, 0.16, 0.21))
		img.fill_rect(Rect2i(0, 10, 46, 10), Color.WHITE)
		img.fill_rect(Rect2i(0, 20, 46, 10), Color(0.28, 0.44, 0.30))
	elif t == "ROU":
		img.fill_rect(Rect2i(0, 0, 15, 30), Color(0.0, 0.17, 0.50))
		img.fill_rect(Rect2i(15, 0, 16, 30), Color(0.99, 0.82, 0.09))
		img.fill_rect(Rect2i(31, 0, 15, 30), Color(0.81, 0.07, 0.15))
	elif t == "POL":
		img.fill_rect(Rect2i(0, 0, 46, 15), Color.WHITE)
		img.fill_rect(Rect2i(0, 15, 46, 15), Color(0.86, 0.08, 0.24))
	elif t == "AUT":
		img.fill_rect(Rect2i(0, 0, 46, 10), Color(0.93, 0.16, 0.22))
		img.fill_rect(Rect2i(0, 10, 46, 10), Color.WHITE)
		img.fill_rect(Rect2i(0, 20, 46, 10), Color(0.93, 0.16, 0.22))
	elif t == "BUL":
		img.fill_rect(Rect2i(0, 0, 46, 10), Color.WHITE)
		img.fill_rect(Rect2i(0, 10, 46, 10), Color(0.0, 0.59, 0.43))
		img.fill_rect(Rect2i(0, 20, 46, 10), Color(0.84, 0.15, 0.07))
	elif t == "SOV":
		img.fill(Color(0.80, 0.0, 0.0))
		img.fill_rect(Rect2i(5, 4, 8, 8), Color(0.98, 0.84, 0.12))
	elif t == "YUG":
		img.fill_rect(Rect2i(0, 0, 46, 10), Color(0.0, 0.22, 0.58))
		img.fill_rect(Rect2i(0, 10, 46, 10), Color.WHITE)
		img.fill_rect(Rect2i(0, 20, 46, 10), Color(0.87, 0.0, 0.0))
	elif t == "SPA":
		img.fill_rect(Rect2i(0, 0, 46, 8), Color(0.76, 0.09, 0.15))
		img.fill_rect(Rect2i(0, 8, 46, 14), Color(0.95, 0.77, 0.06))
		img.fill_rect(Rect2i(0, 22, 46, 8), Color(0.76, 0.09, 0.15))
	else:
		img.fill(world.nation_color(t))
	return ImageTexture.create_from_image(img)

func _flag_name(s: int) -> String:
	var fl: Array = world.meta.get("flags", ["flag_rep", "flag_nac"])
	return String(fl[clampi(s - 1, 0, fl.size() - 1)])

func _help_text() -> String:
	var extra: String = world.meta_str("help_extra", "")
	if extra == "":
		return HELP_TEXT
	return HELP_TEXT + "\n\n" + extra

func _build_topbar() -> void:
	# --- SOL UST (HOI4): Bayrak + Kaynaklar + Kompakt Menu Seridi
	var left_col := VBoxContainer.new()
	left_col.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	left_col.offset_left = 8.0
	left_col.offset_top = 8.0
	left_col.add_theme_constant_override("separation", 4)
	root.add_child(left_col)

	var res_pc := _panel(left_col, 0.90)
	var rh := HBoxContainer.new()
	rh.add_theme_constant_override("separation", 8)
	res_pc.add_child(rh)
	top_flag = TextureRect.new()
	top_flag.texture = _icon(_flag_name(1))
	top_flag.custom_minimum_size = Vector2(46, 30)
	top_flag.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	top_flag.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rh.add_child(top_flag)
	lbl_pp = _chip(rh, "pp")
	lbl_man = _chip(rh, "man")
	lbl_eq = _chip(rh, "equip")
	lbl_civ = _chip(rh, "civ")
	lbl_mil = _chip(rh, "mil")
	lbl_air = _chip(rh, "air")

	var menu_pc := _panel(left_col, 0.88)
	var mh := HBoxContainer.new()
	mh.add_theme_constant_override("separation", 4)
	menu_pc.add_child(mh)
	_top_btn("Hedefler", "focus", _toggle_nation, mh, "Milli Hedefler")
	_top_btn("İnşa", "build", _toggle_build, mh, "İnşa")
	_top_btn("Üretim", "production", _toggle_prod, mh, "Üretim (askeri fabrikalar)")
	_top_btn("Araştırma", "research", _open_research, mh, "Araştırma")
	_top_btn("Hava", "air", _toggle_air, mh, "Hava Kuvvetleri")
	_top_btn("Diplomasi", "diplomacy", _toggle_dipl, mh, "Diplomasi")
	_top_btn("Menü", "gear", _toggle_menu, mh, "Menü")

	# --- SAG UST (HOI4): Tarih + BUYUK Dokunmatik Hiz Dugmeleri + Harita Modu
	var right_pc := _panel(root, 0.92)
	right_pc.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	right_pc.offset_right = -8.0
	right_pc.offset_top = 8.0
	right_pc.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 4)
	right_pc.add_child(rv)

	var top_r := HBoxContainer.new()
	top_r.add_theme_constant_override("separation", 6)
	rv.add_child(top_r)
	date_label = _label("", top_r, 16)
	date_label.add_theme_color_override("font_color", Color(0.95, 0.87, 0.60))
	date_label.custom_minimum_size = Vector2(146, 0)
	mode_opt = OptionButton.new()
	mode_opt.custom_minimum_size = Vector2(114, 34)
	mode_opt.add_theme_font_size_override("font_size", 14)
	for m in view.MODES:
		mode_opt.add_item(m)
	mode_opt.item_selected.connect(_on_mode)
	top_r.add_child(mode_opt)

	var sp_box := HBoxContainer.new()
	sp_box.add_theme_constant_override("separation", 3)
	rv.add_child(sp_box)
	var names: Array = ["II", "1", "2", "3", "4", "5"]
	for i in range(names.size()):
		var w_btn: float = 48.0 if i == 0 else 41.0
		var sb: Button = _btn(names[i], _set_speed.bind(i), sp_box, w_btn, 40, 16)
		sb.tooltip_text = ["Duraklat (Boşluk)", "Hız 1 · 3 saat/sn", "Hız 2 · 8 saat/sn", "Hız 3 · 0,8 gün/sn", "Hız 4 · 2 gün/sn", "Hız 5 · 5 gün/sn"][i]
		speed_btns.append(sb)

	# Durum satiri (harita ortasini kapatmaz; alt sol ustunde kompakt)
	status_label = Label.new()
	status_label.position = Vector2(344, 102)   # v0.32: sol paneller ve il kutusuyla cakismasin
	status_label.add_theme_font_size_override("font_size", 12)
	_outline(status_label, 4)
	status_label.add_theme_color_override("font_color", Color(0.92, 0.88, 0.72, 0.92))
	root.add_child(status_label)
	status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _build_log() -> void:
	log_label = Label.new()
	log_label.add_theme_font_size_override("font_size", 15)
	_outline(log_label, 6)
	root.add_child(log_label)
	log_label.position = Vector2(344, 124)
	log_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_label = Label.new()
	hint_label.add_theme_font_size_override("font_size", 13)
	_outline(hint_label, 5)
	root.add_child(hint_label)
	hint_label.position = Vector2(344, 232)
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _build_tools() -> void:
	tools_panel = _panel(root, 0.7)
	tools_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	tools_panel.offset_left = -128.0
	tools_panel.offset_right = -8.0
	tools_panel.offset_top = -8.0
	tools_panel.offset_bottom = -8.0
	tools_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	tools_panel.add_child(v)
	btn_multi = _btn("Çoklu seç", _on_multi, v, 116, 40, 14, true)
	btn_order = _btn("Manuel emir", _on_order, v, 116, 40, 14, true)
	btn_order.tooltip_text = "Tekli/çoklu birlik seç, sonra hedef bölgeye çift tıkla veya Manuel emir ile dokun"
	var r := HBoxContainer.new()
	v.add_child(r)
	_btn("+", _zoom_in, r, 56, 38, 19)
	_btn("-", _zoom_out, r, 56, 38, 19)

func _build_army_panel() -> void:
	army_panel = _panel(root, 0.88)
	army_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	army_panel.offset_left = 8.0
	army_panel.offset_right = 328.0
	army_panel.offset_top = 98.0
	army_panel.offset_bottom = 98.0
	army_panel.visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	army_panel.add_child(v)
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 4)
	v.add_child(r1)
	color_btn = _btn("", _toggle_palette, r1, 34, 34)
	name_edit = LineEdit.new()
	name_edit.custom_minimum_size = Vector2(0, 34)
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit.add_theme_font_size_override("font_size", 16)
	name_edit.text_submitted.connect(_on_name_submitted)
	name_edit.focus_exited.connect(_on_name_focus_out)
	r1.add_child(name_edit)
	_btn("X", _clear_sel, r1, 34, 34, 15)
	palette_box = GridContainer.new()
	palette_box.columns = 6
	palette_box.visible = false
	v.add_child(palette_box)
	for hex in world.ARMY_COLORS:
		var sw := Button.new()
		sw.custom_minimum_size = Vector2(46, 30)
		_style_color(sw, Color.html(hex), Color(0, 0, 0, 0.8), 2)
		sw.pressed.connect(_set_color.bind(hex))
		palette_box.add_child(sw)
	gen_btn = _btn("Komutan: yok  >", _open_commander, v, 0, 36, 15)
	info_label = _label("", v, 13, true)
	multi_box = VBoxContainer.new()
	multi_box.add_theme_constant_override("separation", 3)
	multi_box.visible = false
	v.add_child(multi_box)
	army_scroll = ScrollContainer.new()
	army_scroll.custom_minimum_size = Vector2(0, 210)
	army_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	army_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	army_scroll.follow_focus = false
	army_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	army_scroll.gui_input.connect(_unit_scroll_input)
	v.add_child(army_scroll)
	unit_box = VBoxContainer.new()
	unit_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	unit_box.mouse_filter = Control.MOUSE_FILTER_PASS
	army_scroll.add_child(unit_box)
	var r3 := HBoxContainer.new()
	r3.add_theme_constant_override("separation", 3)
	v.add_child(r3)
	_btn("Hepsi", _select_all_army, r3, 54, 32, 12)
	_btn("Hiçbiri", _select_none_army, r3, 60, 32, 12)
	_btn("Çıkar", _remove_selected, r3, 50, 32, 12)
	_btn("Sil", _disband, r3, 38, 32, 12)
	var bl: Button = _btn("Hattan çıkar", _release_lines, r3, 90, 32, 12)
	bl.tooltip_text = "Seçili birlikleri savunma hattından çıkarır (yerlerinde kalırlar)"
	var r4 := HBoxContainer.new()
	r4.add_theme_constant_override("separation", 3)
	v.add_child(r4)
	var bs: Button = _btn("Böl ½", _split_army, r4, 64, 32, 12)
	bs.tooltip_text = "Seçili orduyu yan yana iki orduya böler (savunma hattı da bölünür)"
	btn_support = _btn("Destek saldırı", _support_toggle, r4, 112, 32, 12)
	btn_support.tooltip_text = "Süren bir saldırıyı komşu ilinden destekle; il alınsa da birlik yerinde kalır"
	var tb2: Button = _btn("Nakliye (deniz)", _transport_start, r4, 116, 32, 12)
	tb2.tooltip_text = "Seçili birlikleri liman bağlantısı olan başka bir limana gemiyle taşı"
	new_army_btn = _btn("+ Seçimden ordu kur", _new_army, v, 0, 36, 14)
	join_row = HBoxContainer.new()
	join_row.add_theme_constant_override("separation", 3)
	v.add_child(join_row)
	join_opt = OptionButton.new()
	join_opt.custom_minimum_size = Vector2(190, 34)
	join_opt.add_theme_font_size_override("font_size", 13)
	join_row.add_child(join_opt)
	_btn("Orduya kat", _join_army, join_row, 100, 34, 13)


func _build_bottom() -> void:
	army_bar = ArmyBarScript.new()
	root.add_child(army_bar)
	army_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	army_bar.offset_top = -6.0
	army_bar.offset_bottom = -6.0
	army_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	army_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	army_bar.visible = false
	army_bar.army_pressed.connect(_on_card)
	army_bar.stop_pressed.connect(_on_bar_stop)
	army_bar.attack_pressed.connect(_on_bar_attack)
	army_bar.verdict_pressed.connect(_on_bar_verdict)
	army_bar.new_pressed.connect(_new_army)
	army_bar.line_pressed.connect(_on_bar_line)
	army_bar.offense_pressed.connect(_on_bar_offense)
	army_bar.stance_pressed.connect(_on_bar_stance)
	army_bar.pockets_pressed.connect(_on_bar_pockets)
	_build_line_panel()
	_build_off_panel()
	_build_vd_panel()

func _build_chip() -> void:
	chip = _panel(root, 0.6)
	chip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	chip.offset_left = 8.0
	chip.offset_right = 330.0
	chip.offset_top = -8.0
	chip.offset_bottom = -8.0
	chip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip_label = _label("Haritada bir bölgeye dokun.", chip, 14, true)
	chip_label.custom_minimum_size = Vector2(300, 0)

func _build_build_panel() -> void:
	build_panel = _panel(root, 0.92)
	build_panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	build_panel.offset_top = 102.0
	build_panel.offset_bottom = -140.0
	build_panel.offset_left = -404.0
	build_panel.offset_right = -8.0
	build_panel.visible = false
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	build_panel.add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.custom_minimum_size = Vector2(370, 0)
	sc.add_child(v)
	build_summary = _label("", v, 15, true)
	_label("Eyaletler:", v, 15)
	state_list = ItemList.new()
	state_list.custom_minimum_size = Vector2(0, 150)
	state_list.item_selected.connect(_on_state_picked)
	v.add_child(state_list)
	state_detail = _label("", v, 15, true)
	var g := GridContainer.new()
	g.columns = 2
	v.add_child(g)
	_btn("+ Altyapı", _build.bind("infra"), g, 178, 38, 15)
	_btn("+ Tahkimat", _build.bind("fort"), g, 178, 38, 15)
	_btn("+ Sivil fabrika", _build.bind("civ"), g, 178, 38, 15)
	_btn("+ Askeri fabrika", _build.bind("mil"), g, 178, 38, 15)
	_btn("+ Hava alanı", _build.bind("air"), g, 178, 38, 15)
	_label("İnşaat kuyruğu:", v, 15)
	queue_list = ItemList.new()
	queue_list.custom_minimum_size = Vector2(0, 100)
	v.add_child(queue_list)
	_btn("Seçili inşaatı iptal et", _cancel_build, v, 0, 36, 14)
	_label("Birlik eğitimi:", v, 15)
	train_box = VBoxContainer.new()
	v.add_child(train_box)
	train_queue_box = VBoxContainer.new()   # v0.50 (fork): suren egitimler + iptal
	v.add_child(train_queue_box)

func _build_alert() -> void:
	alert_panel = _panel(root, 0.94)
	alert_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	alert_panel.offset_top = 102.0
	alert_panel.offset_bottom = 52.0
	alert_panel.offset_right = -8.0
	alert_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	alert_panel.visible = false
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(340, 0)
	alert_panel.add_child(v)
	alert_label = _label("", v, 16, true)
	alert_label.add_theme_color_override("font_color", Color(1.0, 0.8, 0.5))
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(h)
	_btn("Göster", _alert_show, h, 100, 38, 15)
	_btn("Tamam", _alert_ok, h, 100, 38, 15)

func _build_commander() -> void:
	cmd_panel = _panel(root, 0.96)
	cmd_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	cmd_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	cmd_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	cmd_panel.visible = false
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(520, 0)
	cmd_panel.add_child(v)
	cmd_title = _label("KOMUTAN SEÇ", v, 22)
	cmd_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 260)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	cmd_list = VBoxContainer.new()
	cmd_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(cmd_list)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(h)
	_btn("Görevden al", _assign_general.bind(-1), h, 130, 38, 15)
	_btn("Kapat", _close_commander, h, 90, 38, 15)

func _build_event_panel() -> void:
	event_panel = _panel(root, 0.96)
	event_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	event_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	event_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	event_panel.visible = false
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(560, 0)
	v.add_theme_constant_override("separation", 8)
	event_panel.add_child(v)
	event_title = _label("", v, 24, true)
	event_text = _label("", v, 16, true)
	event_opts = VBoxContainer.new()
	event_opts.add_theme_constant_override("separation", 6)
	v.add_child(event_opts)

func _build_menu() -> void:
	menu_panel = _panel(root, 0.95)
	menu_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	menu_panel.offset_left = -190.0
	menu_panel.offset_right = -8.0
	menu_panel.offset_top = 102.0
	menu_panel.offset_bottom = 46.0
	menu_panel.visible = false
	var v := VBoxContainer.new()
	menu_panel.add_child(v)
	_btn("Kaydet", _save_now, v, 170, 38, 15)
	_btn("Yükle", _load_now, v, 170, 38, 15)
	_btn("Yardım", _toggle_help, v, 170, 38, 15)
	_btn("Savaş günlüğü", _toggle_journal, v, 170, 38, 15)
	_btn("Ana menü", _to_main_menu, v, 170, 38, 15)
	var cb := CheckBox.new()
	cb.text = "Şehir kaybında duraklat"
	cb.button_pressed = false
	cb.toggled.connect(_on_autopause)
	v.add_child(cb)
	# v0.50 (fork): ses efektleri / muzik acma-kapama (dosyalar yoksa zaten sessiz)
	var sfx_cb := CheckBox.new()
	sfx_cb.text = "Ses efektleri"
	sfx_cb.button_pressed = true
	sfx_cb.toggled.connect(func(on: bool) -> void:
		if sfx != null:
			sfx.sfx_enabled = on)
	v.add_child(sfx_cb)
	var mus_cb := CheckBox.new()
	mus_cb.text = "Arkaplan müziği"
	mus_cb.button_pressed = true
	mus_cb.toggled.connect(func(on: bool) -> void:
		if sfx != null:
			sfx.music_enabled = on
			if not on and sfx._music != null:
				sfx._music.stop()
			elif on and sfx != null and sfx._music != null and not sfx._music.playing:
				sfx._play_track(0))
	v.add_child(mus_cb)
	_btn("Kapat", _toggle_menu, v, 170, 34, 14)

func _build_side_panel() -> void:
	side_panel = _panel(root, 0.97)
	side_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	side_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	side_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(540, 0)
	v.add_theme_constant_override("separation", 8)
	side_panel.add_child(v)
	_label(world.meta_str("title", "İber 1936"), v, 32)
	_label(world.meta_str("intro", "Temmuz 1936. İspanya iç savaşa sürükleniyor. Tarafını seç:"), v, 16, true)
	_btn(world.meta_str("side1_btn", "Cumhuriyetçiler (Madrid)"), _choose_side.bind(1), v, 0, 44, 18)
	_btn(world.meta_str("side2_btn", "Milliyetçiler (Burgos)"), _choose_side.bind(2), v, 0, 44, 18)
	var ch := HBoxContainer.new()
	ch.add_theme_constant_override("separation", 6)
	v.add_child(ch)
	country_opt = OptionButton.new()
	country_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	country_opt.custom_minimum_size = Vector2(0, 40)
	var c_order: Array = ["TUR", "ITA", "SOV", "POL", "AUT", "CZE", "HUN", "ROU", "YUG", "BUL", "GRE", "ALB", "SPA", "POR", "BEL", "NED", "LUX", "DEN", "SWE", "NOR", "FIN", "EST", "LAT", "LIT", "SUI", "IRL", "GER", "FRA", "GBR"]
	# v0.46.14: listede yalniz haritada gercekten topragi olan ulkeler gorunsun
	# (onceki hali Iber'de 28 ulke "toprak bulunamadı" hatasi veriyordu).
	var map_tags: Dictionary = {}
	for p in range(1, world.provs.size()):
		var p_cty: String = String(world.provs[p].get("country", ""))
		if p_cty != "":
			map_tags[p_cty] = true
	for ct in c_order:
		if world.diplo.has(ct) and map_tags.has(ct):
			country_opt.add_item("%s (%s)" % [String(world.diplo[ct]["name"]), ct])
			country_opt.set_item_metadata(country_opt.item_count - 1, ct)
	ch.add_child(country_opt)
	var bctry: Button = _btn("Bu Ülkeyle Başla", _choose_country, ch, 170, 40, 15)
	_style_color(bctry, Color(0.14, 0.34, 0.20), Color(0.55, 0.90, 0.62), 2)
	var bspec: Button = _btn("İzleyici Modu (YZ ↔ YZ)", _choose_side.bind(0), v, 0, 40, 16)
	_style_color(bspec, Color(0.16, 0.22, 0.30), Color(0.50, 0.72, 0.95), 2)
	load_btn = _btn("Kayıtlı oyunu yükle", _load_now, v, 0, 40, 16)
	load_btn.disabled = not world.has_save()
	_btn("Nasıl oynanır?", _toggle_help, v, 0, 38, 16)
	_label("Dokun = seç · uzun bas = emir · uzun bas + sürükle = kutu seçim · Hat/Ok çizerek savaş planı yap (hat gerçek sınırı izler) · Bekleyen birlikler siper kazanır (Sip) · Muharebe çubuğuna dokun = detay · Boşluk = duraklat", v, 13, true)

const HELP_TEXT := """KONTROLLER
Kaydır: sürükle · Yakınlaş: iki parmak / tekerlek / + − · Seç: dokun · Emir: uzun bas ve bırak (PC: sağ tık) · Kutu seçim: uzun bas + sürükle (PC: sağ tık + sürükle) · Çoklu seç butonu: dokunarak birlik ekle/çıkar · Duraklat: Boşluk.

ORDULAR (ALT PANEL)
Birlikleri seç, alttaki yeşil + kartıyla ordu kur. Her ordunun bir kartı vardır; kartın gövdesi orduyu seçer (seçiliyken tekrar dokun: ordunun yerine git). Kartın üst satırı soldan sağa: ■ Saldırıyı durdur (saldırı emri yokken içi dolu), YZ görüşü (yeşil tik: saldırı uygun · sarı ünlem: riskli · kırmızı çarpı: kayıp çok, ilerleme imkânı yok), → Saldırı emri ver. Kartlar sığmazsa yana sürükle. Sol panelde ad, renk, komutan ve birlik listesi çıkar. Haritada her sayaçta ordunun renk noktası görünür.

SAVUNMA HATTI
Birlik ya da ordu seç → kartların üstündeki plan şeridinde kalkan düğmesine bas → hattın geçeceği sınır bölgelerine dokun (vurgulananlar kendi sınır bölgelerin). Bir bölgeye dokununca Tek şehir / Oto hat (o ülkeyle olan tüm sınır) ve Onayla / İptal çıkar. Onaylamak yerine başka bölgelere de dokunursan elle (manuel) hat çizersin; bölgeye tekrar dokunmak seçimi kaldırır. Birlikler hat boyunca eşit yayılır, yalnız kendi topraklarından yürür ve yerlerinde durur. Hat haritada ordu renginde tırtıklı çizgi olarak görünür, yanında bağlı birlik sayısı yazar (az birlik varsa 8/14 gibi). Hat kurulurken sabitlenir: yeni bir ülkeye savaş ilan edilince kendiliğinden uzamaz, o sınıra önceden hat çizmen gerekir (tarafsız ülke sınırına da çizebilirsin). Bir birlik tek hatta bağlıdır; yeni hat çizersen seçili birlikler eskisinden ayrılır. Elle hareket emri ya da Hattan çıkar birliği hattan çıkarır. Bir orduyu tamamen seçip çizdiysen orduya sonradan katılan birlikler de hatta girer. YZ de kendi hatlarını çizer.

TAARRUZ HATTI (OFANSİF)
Bir ordu seç → seritteki ikinci düğme (ok + hedef çizgisi) → hedef hattının geçeceği DÜŞMAN bölgelerine dokun. Art arda dokunuşlar düşman toprağından geçen en kısa zincirle birleşir; hattın genişliği = hedef bölge sayısı. Haritada hedef hattı gri boyanır, cepheden hedefe giden koridor soluk sarı gösterilir ve hat kadar geniş, içi boş bir ok çıkar: hat ne kadar genişse saldırı o kadar geniş bir bantta ilerler. Seçili bölgeye tekrar dokunmak kaldırır, Geri al son dokunuşu siler. Onayla ile plan kurulur ve ordu kartındaki YZ görüşü planı değerlendirir (yeşil tik: uygun · sarı ünlem: riskli · kırmızı çarpı: kayıp çok, ilerleme imkânı yok). Kartın ok düğmesi saldırıyı başlatır, kare düğme durdurur. Saldıran birlik sayısı hat genişliğiyle büyür; ordunun savunma hattını tutan kısmı geride kalır, hat bozulmaz; saldıranlar hatta bağlı kalır ve savaş bitince hatta döner. Ele geçirilen iller ordu renginin açık tonuyla işaretlenir; hedeflerin hepsi alınınca taarruz biter.
NOT: YZ (NPC) henüz taarruz hattı çizmez ve saldırmaz; savaş sistemi aşama aşama yeniden kuruluyor.

SAVAŞ
Organizasyon (kısa vade) 0'a inerse birlik çekilir, çekilecek yer yoksa dağılır; moral uzun vadelidir. Yerinde duran birlik siper kazanır (savunma bonusu). İkmal başkent ve eyalet merkezlerinden akar; kesilen bölgedeki birlikler her gün org/moral kaybeder ama saldırı yemedikçe silinmez. Savaş çubuğu (0-100): yeşil sizin lehinize. Savaş bölgesine dokunursan detaylı çarpanlar açılır.

DENİZ NAKLİYESİ
Birlikleri seç, sol panelde Nakliye (deniz) düğmesine bas, yeşil limana dokun. Limanlar: Ceuta, Tetuán, Larache, Melilla, Palma, Mahón, Ibiza, Valensiya, Barselona, Alicante, Cádiz, Algeciras, Málaga, Kantabri limanları vb. Deniz kontrolü düşmandaysa nakliye yapılamaz; tartışmalı denizde yolculuk daha uzun sürer. Her bağlantıda günde en çok 3 birlik taşınır. Düşman limana çıkarma org kaybettirir. Cape Spartel olayı Boğaz'ı Milliyetçilere açar.

İNŞA
Üstteki İnşa düğmesi: sağda eyalet listesi, haritada her eyalet merkezinde slot/kuyruk rozeti. Altyapı ikmali artırır, tahkimat savunmayı, fabrikalar üretimi.

MİLLİ YÖNETİM
Milli: milli hedefler, araştırma, kararlar. Siyasi güç (SG) her gün kazanılır; seferberlik insan gücü verir.

İPUCU
Birlikleri cepheye yakın tut: ikmal başkent ve eyalet merkezlerinden akar, kuşatılan birlik yavaş yavaş erir."""

func _build_help() -> void:
	help_panel = _panel(root, 0.97)
	help_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	help_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	help_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	help_panel.visible = false
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(640, 0)
	v.add_theme_constant_override("separation", 6)
	help_panel.add_child(v)
	var t := _label("NASIL OYNANIR", v, 22)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 360)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var l := _label(_help_text(), sc, 15, true)
	l.custom_minimum_size = Vector2(610, 0)
	_btn("Kapat", _toggle_help, v, 0, 38, 15)

func _to_main_menu() -> void:
	if game_started:
		world.save_game()
	get_tree().reload_current_scene()

func _toggle_help() -> void:
	help_panel.visible = not help_panel.visible
	menu_panel.visible = false

func blocked() -> bool:
	return side_panel.visible or event_panel.visible or victory_panel.visible

# ------------------------------------------------------------------ hiz / duraklama
func _set_speed(i: int) -> void:
	speed = i
	if i > 0:
		speed_before = i
		if start_banner != null:
			start_banner.visible = false
	for k in range(speed_btns.size()):
		var sb: Button = speed_btns[k]
		if k == i:
			if i == 0:
				_style_color(sb, Color(0.58, 0.22, 0.18, 0.98), Color(0.95, 0.58, 0.42, 1.0), 1)
			else:
				_style_color(sb, Color(0.68, 0.54, 0.22, 0.98), Color(0.96, 0.85, 0.48, 1.0), 1)
			sb.add_theme_color_override("font_color", Color(1.0, 0.98, 0.92))
		else:
			_style_color(sb, Color(0.10, 0.12, 0.15, 0.96), Color(0.42, 0.35, 0.20, 0.85), 1)
			sb.add_theme_color_override("font_color", Color(0.84, 0.81, 0.72))
		sb.modulate = Color(1, 1, 1)

func _pause_popup() -> void:
	if speed > 0:
		speed_before = speed
	_set_speed(0)

func _resume_if_idle() -> void:
	if event_panel.visible or side_panel.visible or cmd_panel.visible:
		return
	_set_speed(speed_before)

func _choose_country() -> void:
	if country_opt == null or country_opt.item_count == 0:
		return
	# v0.46.14: liste acilip secilmemişse selected=-1 olur; metadata(-1) hata basiyordu
	if country_opt.selected < 0:
		_push_msg("Önce listeden bir ülke seç.")
		return
	var tag: String = String(country_opt.get_item_metadata(country_opt.selected))
	var res: Dictionary = world.cmd_play_as_country(tag)
	if bool(res.get("ok", false)):
		_choose_side(int(res["side"]))
		_push_msg(String(res.get("msg", "")))
	else:
		_push_msg(String(res.get("msg", "Ülke başlatılamadı.")))

func _choose_side(s: int) -> void:
	world.player_side = s
	side_panel.visible = false
	game_started = true
	if s == 0:
		view.sel_units = {}
		panel_ids = []
		sel_army = -1
		view.sel_army = -1
		view.refresh_colors()
		view.focus_on(int(world.sides[1]["capital"]))
		_push_msg("İzleyici modu: iki taraf da yapay zeka ile oynuyor.")
		speed_before = 2
		start_banner.visible = false
		_set_speed(2)
		_refresh_all()
		return
	world.begin_setup(s)
	view.sel_units = {}
	panel_ids = []
	sel_army = -1
	view.sel_army = -1
	view.refresh_colors()
	view.focus_on(int(world.sides[s]["capital"]))
	_push_msg("Taraf: %s. Hazırlık: orduları kur, hazır olunca Başlat'a bas." % world.sides[s]["name"])
	speed_before = 2
	_set_speed(0)
	start_banner.visible = true
	_refresh_all()

func _build_start_banner() -> void:
	start_banner = _panel(root, 0.94)
	start_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	start_banner.offset_top = 104.0
	start_banner.offset_bottom = 56.0
	start_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	start_banner.visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	start_banner.add_child(v)
	var t := _label("HAZIRLIK — OYUN DURAKLATILDI", v, 17)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_color_override("font_color", Color(0.95, 0.82, 0.45))
	var d := _label("Birlikler cepheye yakın konuşlandı, hazır ordu yok. Orduları kendin kur: birlikleri seç, alttaki + kartına bas. Başlasın mı?", v, 13, true)
	d.custom_minimum_size = Vector2(520, 0)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 8)
	v.add_child(h)
	var bgo: Button = _btn("Başlat ▶", _start_game_now, h, 130, 44, 17)
	_style_color(bgo, Color(0.10, 0.26, 0.13), Color(0.40, 0.90, 0.50), 3)
	var bq: Button = _btn("Hızlı kur", _start_quick_setup, h, 140, 44, 15)
	bq.tooltip_text = "Ordusuz birlikleri cephe boyunca ordulara böler ve YZ savunma hatlarını çizer"
	var bh: Button = _btn("Tarihî ordular", _start_historic, h, 140, 44, 15)
	bh.tooltip_text = "Senaryodaki hazır orduları geri yükler"

func _start_game_now() -> void:
	start_banner.visible = false
	_set_speed(2)

func _start_quick_setup() -> void:
	_push_msg(world.cmd_quick_setup(world.player_side))
	_refresh_all()

func _start_historic() -> void:
	var n: int = world.cmd_restore_historic_armies(world.player_side)
	_push_msg("%d tarihî ordu geri yüklendi." % n if n > 0 else "Geri yüklenecek tarihî ordu yok.")
	_refresh_all()

func _on_mode(idx: int) -> void:
	view.set_mode(idx)
	hint_label.text = view.mode_hint()

func _sfx_open() -> void:
	if sfx != null:
		sfx.play("ui_open", -9.0, 0.04)

func _toggle_build() -> void:
	if world.player_side == 0:
		return
	_hide_econ_panels()
	build_panel.visible = not build_panel.visible
	if build_panel.visible:
		_sfx_open()
		nation_panel.visible = false
		_refresh_build(true)

func _toggle_menu() -> void:
	_hide_econ_panels()
	menu_panel.visible = not menu_panel.visible
	if menu_panel.visible:
		_sfx_open()

func _on_autopause(on: bool) -> void:
	auto_pause = on

func _on_multi(on: bool) -> void:
	multi_mode = on

func _on_order(on: bool) -> void:
	_set_manual(on)


func _set_manual(on: bool) -> void:
	order_mode = on
	if btn_order != null:
		btn_order.set_pressed_no_signal(on)
	if manual_banner != null:
		manual_banner.visible = on
	if on:
		if transport_mode:
			_transport_cancel()
		_push_msg("MANUEL EMİR açık: birlik(ler) seç → hedef bölgeye dokun. Düşman bölgesi = saldırı, dost bölge = yürüyüş.")


func _build_manual_banner() -> void:
	manual_banner = _panel(root, 0.9)
	manual_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	manual_banner.offset_top = 104.0
	manual_banner.offset_bottom = 52.0
	manual_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	manual_banner.visible = false
	manual_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := _label("MANUEL EMİR AÇIK — birlik seç, hedefe dokun (düşman = saldırı) · kapatmak için tekrar bas", manual_banner, 14)
	l.add_theme_color_override("font_color", Color(1.0, 0.78, 0.35))

func _zoom_in() -> void:
	view.zoom_at(get_viewport().get_visible_rect().size / 2.0, 1.4)

func _zoom_out() -> void:
	view.zoom_at(get_viewport().get_visible_rect().size / 2.0, 1.0 / 1.4)

func _save_now() -> void:
	if world.save_game():
		_push_msg("Oyun kaydedildi.")
	else:
		_push_msg("Şu an kaydedilemedi.")
	menu_panel.visible = false

func _load_now() -> void:
	if world.load_game():
		side_panel.visible = false
		nation_panel.visible = false
		victory_panel.visible = false
		battle_panel.visible = false
		battle_prov = 0
		game_started = true
		view.sel_units = {}
		panel_ids = []
		sel_army = -1
		view.sel_army = -1
		sel_prov = 0
		view.sel_prov = 0
		transport_mode = false
		view.transport_marks = []
		_line_end(false)
		_off_end(false)
		view.on_neutral_changed()
		view.refresh_colors()
		view.focus_on(int(world.sides[maxi(1, world.player_side)]["capital"]))
		start_banner.visible = false
		_push_msg("Kayıt yüklendi.")
		_set_speed(0)
		_refresh_all()
	else:
		_push_msg("Kayıt bulunamadı.")
	menu_panel.visible = false

# ------------------------------------------------------------------ savas gunlugu (v0.28)
func _toggle_journal() -> void:
	menu_panel.visible = false
	if jr_panel == null:
		jr_panel = _panel(root, 0.97)
		jr_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		jr_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
		jr_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
		jr_panel.visible = false
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 8)
		jr_panel.add_child(v)
		_label("Savaş günlüğü", v, 20)
		jr_info = _label("", v, 14, true)
		jr_info.custom_minimum_size = Vector2(520, 0)
		_btn("Özeti kopyala", _copy_journal.bind(false), v, 0, 42, 16)
		_btn("Tamamını kopyala", _copy_journal.bind(true), v, 0, 42, 16)
		_btn("Kapat", _toggle_journal, v, 0, 38, 15)
	jr_panel.visible = not jr_panel.visible
	if jr_panel.visible:
		jr_info.text = "Her iki tarafın komutları, muharebeleri, il değişimleri ve günlük durumu kaydediliyor. Kopyaladıktan sonra sohbete yapıştır. Özet kısadır; tamamı her günü içerir."

func _copy_journal(full: bool) -> void:
	var parts: Array = []
	var cur: PackedStringArray = PackedStringArray()
	var size: int = 0
	for line in world.journal_text(full).split("\n"):
		if size + line.length() > CLIP_MAX and not cur.is_empty():
			parts.append("\n".join(cur))
			cur = PackedStringArray()
			size = 0
		cur.append(line)
		size += line.length() + 1
	parts.append("\n".join(cur))
	if full != _jr_full or _jr_part >= parts.size():
		_jr_part = 0
		_jr_full = full
	DisplayServer.clipboard_set("[parça %d/%d]\n%s" % [_jr_part + 1, parts.size(), parts[_jr_part]])
	jr_info.text = "Parça %d/%d panoya kopyalandı. Sohbete yapıştır%s" % [_jr_part + 1, parts.size(), "; sıradaki parça için aynı düğmeye tekrar bas." if _jr_part + 1 < parts.size() else "."]
	_jr_part += 1

func _on_autosave() -> void:
	# v0.26: 7 oyun gunu en yuksek hizda ~1,5 sn demek; her kayit takilma yapiyordu -> en cok dakikada bir
	var now: int = Time.get_ticks_msec()
	if game_started and now - _autosave_ms >= AUTOSAVE_MIN_MS:
		_autosave_ms = now
		world.save_game()

# ------------------------------------------------------------------ mesaj / uyari / olay
func _on_log(text: String, side: int) -> void:
	if sfx != null and text.begins_with("İnşaat tamamlandı"):
		sfx.play("build_done", -9.0, 0.04)   # v0.50: insaat bitis sesi
	if side != 0 and side != world.player_side:
		return
	_push_msg(text)

func _push_msg(text: String) -> void:
	messages.append([world.date_text().substr(0, 10) + "  " + text, Time.get_ticks_msec()])
	while messages.size() > 5:
		messages.pop_front()
	_render_log()

func _render_log() -> void:
	var lines: Array = []
	for m in messages:
		lines.append(m[0])
	log_label.text = "\n".join(lines)
	hint_label.position = Vector2(344, 50.0 + 22.0 * float(lines.size()) + 8.0)

# Uyari artik oyunu durdurmayan, ~7 sn sonra kendiliginden kapanan kucuk bir bildirim.
# "Uyarida duraklat" menu secenegi acikken yalniz sehir kaybi gibi kritik uyarilar oyunu durdurur.
func _on_alert(kind: String, text: String, prov: int, side: int) -> void:
	# v0.46.14: side==0 "herkese duyur" demektir (_on_log'taki gibi). Onceki hali ulke
	# kapitulasyonu / baskent dusme uyarilarini (side 0) sessizce yutuyordu.
	if side != 0 and side != world.player_side:
		return
	if not game_started:
		return
	var now: int = Time.get_ticks_msec()
	if now - int(alert_last.get(kind, -100000)) < 15000:
		return
	alert_last[kind] = now
	alert_prov = prov
	alert_lines.append(text)
	while alert_lines.size() > 2:
		alert_lines.pop_front()
	alert_label.text = "UYARI\n" + "\n".join(alert_lines)
	alert_panel.visible = true
	alert_hide_ms = now + 7000
	if auto_pause and kind == "city":
		_pause_popup()
		alert_hide_ms = now + 600000

func _alert_show() -> void:
	if alert_prov > 0:
		view.focus_on(alert_prov)
		sel_prov = alert_prov
		view.sel_prov = alert_prov
		_refresh_chip()

func _alert_ok() -> void:
	alert_panel.visible = false
	alert_lines = []
	if auto_pause:
		_resume_if_idle()

func _on_event(ev: Dictionary) -> void:
	event_title.text = ev["title"]
	event_text.text = ev["text"]
	for c in event_opts.get_children():
		c.queue_free()
	var opts: Array = ev["options"]
	for i in range(opts.size()):
		var b := Button.new()
		b.text = opts[i]["text"]
		b.custom_minimum_size = Vector2(0, 44)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.pressed.connect(_pick_option.bind(i))
		event_opts.add_child(b)
	event_panel.visible = true
	_pause_popup()

func _pick_option(i: int) -> void:
	world.resolve_event(i)
	event_panel.visible = false
	_refresh_all()
	_resume_if_idle()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			if ke.keycode == KEY_SPACE and not blocked():
				_set_speed(0 if speed > 0 else speed_before)
			elif ke.keycode >= KEY_1 and ke.keycode <= KEY_5 and not blocked():
				_set_speed(ke.keycode - KEY_0)

# ------------------------------------------------------------------ secim
func _common_army() -> int:
	var a: int = -2
	for id in view.sel_units.keys():
		if not world.divisions.has(id):
			continue
		var ar: int = world.divisions[id].army
		if a == -2:
			a = ar
		elif a != ar:
			return -1
	if a == -2 or a == -1 or not world.armies.has(a):
		return -1
	return a

func _set_panel_ids() -> void:
	var ids: Array = view.sel_units.keys()
	ids.sort()
	panel_ids = ids

func _after_selection() -> void:
	if line_draw:
		_line_end(false)
	if off_draw:
		_off_end(false)
	if transport_mode:
		transport_mode = false
		view.transport_marks = []
	_set_panel_ids()
	sel_army = _common_army()
	view.sel_army = sel_army
	_set_support(false)
	_refresh_all()

# Sehir alanina dokunus
func _on_tapped(pid: int) -> void:
	if not _mode_tap(pid):
		_queue_tap(pid, false)

# Ordu sayacina dokunus
func _on_army_tapped(pid: int) -> void:
	if not _mode_tap(pid):
		_queue_tap(pid, true)

# Cizim / emir / destek modlarinda dokunus hemen islenir
func _mode_tap(pid: int) -> bool:
	if blocked():
		return true
	if air_pick != "":
		if pid != 0:
			_air_pick_tap(pid)
		return true
	if line_draw:
		if pid != 0:
			_line_tap(pid)
		return true
	if off_draw:
		if pid != 0:
			_off_tap(pid)
		return true
	if pid == 0:
		_pend_pid = -1
		if not multi_mode and not transport_mode:
			_clear_sel()
		return true
	if support_mode:
		_set_support(false)
		_support_ms = Time.get_ticks_msec()
		var res: Dictionary = world.cmd_support_attack(view.sel_units.keys(), pid)
		_push_msg(String(res["msg"]))
		_refresh_all()
		return true
	if transport_mode:
		_transport_tap(pid)
		return true
	if order_mode and not view.sel_units.is_empty():
		_issue_move(pid)
		return true
	return false

func _queue_tap(pid: int, army: bool) -> void:
	_flush_tap()
	if view.sel_units.is_empty():
		_apply_tap(pid, army)
		return
	_pend_pid = pid
	_pend_army = army
	_pend_ms = Time.get_ticks_msec()

func _flush_tap() -> void:
	if _pend_pid == -1:
		return
	var p: int = _pend_pid
	_pend_pid = -1
	if not blocked():
		_apply_tap(p, _pend_army)

func _apply_tap(pid: int, army: bool) -> void:
	if army:
		_select_province(pid)
	else:
		_select_city(pid)

# Cift dokunus: secili birlikler o sehre gider (orada dost ordu olsa da)
func _on_double_tapped(pid: int) -> void:
	if line_draw or off_draw or transport_mode or support_mode or air_pick != "":
		_on_tapped(pid)   # cizim modlarinda hizli ikinci dokunus da normal dokunustur
		return
	if blocked() or pid == 0 or Time.get_ticks_msec() - _support_ms < 450:
		return
	_pend_pid = -1
	var ids: Array = view.sel_units.keys()
	var has_outside: bool = false
	for id in ids:
		if world.divisions.has(id) and world.divisions[id].prov != pid:
			has_outside = true
			break
	if has_outside:
		_issue_move(pid)
	elif not ids.is_empty() and int(world.ctrl[pid]) == world.player_side:
		# v0.50 (fork): hepsi bu ilde -> "yerinde kal": emirler iptal, hat/plan bu birlikleri
		# artik oynatmaz (II rozeti). Hattan da cikarilir ki kalan birlikler slotlari doldursun.
		world.cmd_line_release(ids)
		var held: int = world.cmd_hold(ids)
		_push_msg("%d birliğin emri iptal edildi, %s ilinde tutuluyor." % [held, String(world.provs[pid]["name"])])
	_refresh_all()

func _on_long(pid: int) -> void:
	_pend_pid = -1
	if blocked() or pid == 0 or line_draw or off_draw:
		return
	if view.sel_units.is_empty():
		# uzun basis (secim yokken): ilin birliklerini ve bagli oldugu ordunun tamamini sec
		var mine: Array = _my_units_in(pid)
		if mine.is_empty():
			return
		var aid: int = int(mine[0].army)
		if aid != -1 and world.armies.has(aid):
			sel_prov = pid
			view.sel_prov = pid
			_select_army(aid, false)
		else:
			_select_province(pid)
		return
	if not transport_mode:
		_issue_move(pid)

func _on_box(rect: Rect2) -> void:
	if blocked() or line_draw or off_draw or rect.size.length() < 10.0:
		return
	var add: bool = multi_mode or Input.is_key_pressed(KEY_SHIFT)
	if not add:
		view.sel_units = {}
	var n: int = 0
	for u in world.divisions.values():
		if not world.is_commandable(u) or not u.alive:
			continue
		var sp: Vector2 = view.world_to_screen(world.provs[u.prov]["label"])
		if rect.has_point(sp):
			view.sel_units[u.id] = true
			n += 1
	_push_msg("Kutu seçim: %d birlik." % n)
	_after_selection()

func _issue_move(pid: int) -> void:
	var side: int = world.player_side
	var nm: String = world.provs[pid]["name"]
	var um: Dictionary = world.line_unit_map()
	var on_line: int = 0
	for id in view.sel_units.keys():
		if um.has(id):
			on_line += 1
	var n: int = world.cmd_move(view.sel_units.keys(), pid)
	if n > 0:
		var atk: bool = world.enemy_present(pid, side)
		if sfx != null:
			sfx.play("army_attack" if atk else "army_move", -8.0, 0.05)   # v0.50: emir sesi
		var extra: String = " (%d birlik hatta bağlı; emri bitince hattına döner)" % on_line if on_line > 0 else ""
		_push_msg("%d birlik %s: %s%s" % [n, "saldırıya geçti" if atk else "yola çıktı", nm, extra])
	else:
		_push_msg("Oraya yol bulunamadı: %s" % nm)

func _my_units_in(pid: int) -> Array:
	var out: Array = []
	for u in world.units_of_side_in(pid, world.player_side):
		if u.nation == "":
			out.append(u)
	return out

# Sehir secimi: birlik secmez (cok secim kapaliyken eldeki secimi birakir)
func _open_diplo(tag: String) -> void:
	if not world.diplo.has(tag) or diplo_panel == null:
		return
	diplo_tag = tag
	diplo_panel.visible = true
	if nation_panel != null:
		nation_panel.visible = false
	_refresh_diplo()

func _select_city(pid: int) -> void:
	sel_prov = pid
	view.sel_prov = pid
	if not multi_mode:
		view.sel_units = {}
	_show_province(pid)

func _select_province(pid: int) -> void:
	var mine: Array = _my_units_in(pid)
	if mine.is_empty():
		var allied: Array = world.units_of_side_in(pid, world.player_side)
		if not allied.is_empty():
			_push_msg("%s ordusu kendi komutanlığında; onu yapay zekâ yönetiyor." % world.line_country_name(String(allied[0].nation)))
		_select_city(pid)
		return
	sel_prov = pid
	view.sel_prov = pid
	if multi_mode:
		var all_in: bool = true
		for u in mine:
			if not view.sel_units.has(u.id):
				all_in = false
		for u in mine:
			if all_in:
				view.sel_units.erase(u.id)
			else:
				view.sel_units[u.id] = true
	else:
		view.sel_units = {}
		for u in mine:
			view.sel_units[u.id] = true
	_show_province(pid)

func _show_province(pid: int) -> void:
	var sid: String = world.provs[pid]["state"]
	if sid != "" and build_panel.visible:
		_select_state(sid)
	_after_selection()
	var tap_cty: String = world.country_of_prov(pid)
	if tap_cty != "" and world.diplo.has(tap_cty) and world.ctrl[pid] != world.player_side and view.sel_units.is_empty():
		_open_diplo(tap_cty)
	if world.battles_now.has(pid) and world.battle_stats.has(pid):
		battle_prov = pid
		battle_panel.visible = true
		_refresh_battle()

func _set_support(on: bool) -> void:
	support_mode = on
	if btn_support != null:
		btn_support.text = "Hedefe dokun…" if on else "Destek saldırı"

func _support_toggle() -> void:
	if view.sel_units.is_empty():
		_push_msg("Destek saldırısı için önce birlik seç.")
		return
	_set_support(not support_mode)
	if support_mode:
		if order_mode:
			_set_manual(false)
		_push_msg("Destek saldırısı: saldırmakta olduğun komşu düşman iline dokun.")
	else:
		_push_msg("Destek saldırısı iptal edildi.")

func _split_army() -> void:
	if blocked():
		return
	if sel_army == -1 or not world.armies.has(sel_army):
		_push_msg("Bölmek için tek bir ordunun birliklerini seç.")
		return
	var aid: int = sel_army
	var na: int = world.cmd_split_army(aid)
	if na == -1:
		_push_msg("Orduyu bölmek için en az 2 birlik gerekli.")
		return
	_select_army(aid, false)
	_push_msg("Ordu ikiye bölündü: %d + %d birlik (yeni: %s)." % [world.army_units(aid).size(), world.army_units(na).size(), String(world.armies[na]["name"])])

func _clear_sel() -> void:
	if line_draw:
		_line_end(false)
	if off_draw:
		_off_end(false)
	view.sel_units = {}
	panel_ids = []
	sel_army = -1
	view.sel_army = -1
	transport_mode = false
	view.transport_marks = []
	_pend_pid = -1
	_set_support(false)
	_refresh_all()

func _select_army(aid: int, additive: bool) -> void:
	if not additive:
		view.sel_units = {}
	if sfx != null:
		sfx.play("army_select", -9.0, 0.05)   # v0.50: ordu secim sesi
	for u in world.army_units(aid):
		if world.is_commandable(u):
			view.sel_units[u.id] = true
	var first = world.army_units(aid)
	if first.size() > 0:
		sel_prov = first[0].prov
		view.sel_prov = sel_prov
	_after_selection()

func _select_all_army() -> void:
	if not panel_ids.is_empty():
		view.sel_units = {}
		for id in panel_ids:
			if world.divisions.has(id) and world.divisions[id].alive:
				view.sel_units[id] = true
				if rows.has(id) and is_instance_valid(rows[id]):
					rows[id].set_pressed_no_signal(true)
		sel_army = _common_army()
		view.sel_army = sel_army
		_refresh_all()
	elif sel_army != -1:
		_select_army(sel_army, false)

func _select_none_army() -> void:
	view.sel_units = {}
	for id in rows.keys():
		if is_instance_valid(rows[id]):
			rows[id].set_pressed_no_signal(false)
	_refresh_army(false)

func _unit_scroll_input(event: InputEvent) -> void:
	if army_scroll == null:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_row_dragging = true
				_row_drag_active = false
				_row_drag_y0 = mb.global_position.y
				_row_scroll0 = float(army_scroll.scroll_vertical)
			else:
				if _row_drag_active:
					_row_drag_block_ms = Time.get_ticks_msec() + 180
				_row_dragging = false
				_row_drag_active = false
	elif event is InputEventMouseMotion and _row_dragging:
		var mm := event as InputEventMouseMotion
		var dy: float = mm.global_position.y - _row_drag_y0
		if not _row_drag_active and absf(dy) > 10.0:
			_row_drag_active = true
		if _row_drag_active:
			army_scroll.scroll_vertical = maxi(0, int(round(_row_scroll0 - dy)))
			_row_drag_block_ms = Time.get_ticks_msec() + 180

func _on_card(aid: int) -> void:
	if blocked():
		return
	if multi_mode:
		_select_army(aid, true)
	elif sel_army == aid:
		var us: Array = world.army_units(aid)
		if us.size() > 0:
			view.focus_on(us[0].prov)
	else:
		_select_army(aid, false)

func _refresh_join_list() -> void:
	var ids: Array = []
	var sig: String = ""
	for aid in world.armies.keys():
		if world.armies[aid]["side"] == world.player_side and world.army_nation(int(aid)) == "":
			ids.append(aid)
			sig += "%d:%s;" % [aid, world.armies[aid]["name"]]
	ids.sort()
	if sig == join_sig:
		return
	join_sig = sig
	join_ids = ids
	join_opt.clear()
	for aid2 in ids:
		join_opt.add_item(String(world.armies[aid2]["name"]))

func _join_army() -> void:
	if view.sel_units.is_empty() or join_ids.is_empty() or join_opt.selected < 0 or join_opt.selected >= join_ids.size():
		_push_msg("Önce birlikleri seç ve katılacak orduyu listeden seç.")
		return
	var aid: int = int(join_ids[join_opt.selected])
	var n: int = world.cmd_join_army(aid, view.sel_units.keys())
	_push_msg("%d birlik orduya katıldı: %s" % [n, world.armies[aid]["name"]])
	_select_army(aid, false)

func _new_army() -> void:
	if view.sel_units.is_empty():
		_push_msg("Önce kutu seçimi veya Çoklu seç ile birlikleri seç, sonra + ile ordu kur.")
		return
	var aid: int = world.cmd_create_army(view.sel_units.keys(), world.player_side)
	_push_msg("Yeni ordu kuruldu: %s — rengi ve komutanı soldan seçebilirsin." % world.armies[aid]["name"])
	_select_army(aid, false)

func _remove_selected() -> void:
	world.cmd_remove_from_army(view.sel_units.keys())
	_push_msg("Seçili birlikler ordudan çıkarıldı.")
	_after_selection()

func _disband() -> void:
	if sel_army == -1:
		return
	var nm: String = String(world.armies[sel_army]["name"])
	world.cmd_disband_army(sel_army)
	_push_msg("Ordu dağıtıldı: %s" % nm)
	_after_selection()


func _on_row_toggled(on: bool, id: int) -> void:
	if Time.get_ticks_msec() < _row_drag_block_ms:
		if rows.has(id) and is_instance_valid(rows[id]):
			rows[id].set_pressed_no_signal(view.sel_units.has(id))
		return
	if on:
		view.sel_units[id] = true
	else:
		view.sel_units.erase(id)
	sel_army = _common_army()
	view.sel_army = sel_army

# ------------------------------------------------------------------ ordu duzenleme
func _toggle_palette() -> void:
	if sel_army != -1:
		palette_box.visible = not palette_box.visible

func _set_color(hex: String) -> void:
	if sel_army != -1:
		world.cmd_army_color(sel_army, hex)
		palette_box.visible = false
		_refresh_all()

func _on_name_submitted(txt: String) -> void:
	if sel_army != -1:
		world.cmd_army_rename(sel_army, txt)
	name_edit.release_focus()

func _on_name_focus_out() -> void:
	if sel_army != -1 and world.armies.has(sel_army):
		world.cmd_army_rename(sel_army, name_edit.text)

func _open_commander() -> void:
	if sel_army == -1:
		_push_msg("Komutan atamak için önce + ile ordu kur.")
		return
	cmd_title.text = "KOMUTAN SEÇ"
	_fill_commander_list()


func _fill_commander_list() -> void:
	for c in cmd_list.get_children():
		c.queue_free()
	var side: int = world.player_side
	for gid in world.generals.keys():
		var g: Dictionary = world.generals[gid]
		if g["side"] != side:
			continue
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		var sk := Label.new()
		sk.text = "S%d M%d" % [g["atk"], g["df"]]
		sk.custom_minimum_size = Vector2(70, 0)
		h.add_child(sk)
		var nm := Label.new()
		nm.text = g["name"]
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(nm)
		var used := Label.new()
		used.add_theme_font_size_override("font_size", 13)
		for aid in world.armies.keys():
			if int(world.armies[aid]["general"]) == int(gid):
				used.text = String(world.armies[aid]["name"])
		h.add_child(used)
		_btn("Ata", _assign_general.bind(int(gid)), h, 70, 36, 15)
		cmd_list.add_child(h)
	cmd_panel.visible = true

func _close_commander() -> void:
	cmd_panel.visible = false

func _assign_general(gid: int) -> void:
	if sel_army == -1:
		return
	world.cmd_assign_general(sel_army, gid)
	cmd_panel.visible = false
	_refresh_all()

# ------------------------------------------------------------------ deniz nakliyesi
func _transport_start() -> void:
	if transport_mode:
		_transport_cancel()
		return
	if view.sel_units.is_empty():
		_push_msg("Önce nakliye edilecek birlikleri seç (limanda olmalılar).")
		return
	var marks: Array = []
	var seen: Dictionary = {}
	for id in view.sel_units.keys():
		if not world.divisions.has(id):
			continue
		var uu = world.divisions[id]
		if uu.embarked or seen.has(uu.prov):
			continue
		seen[uu.prov] = true
		for t in world.transport_targets(uu.prov, world.player_side):
			marks.append({"from": uu.prov, "dest": t["dest"], "ok": t["ok"], "hours": t["hours"], "landing": t["landing"], "why": t["why"]})
	if marks.is_empty():
		_push_msg("Seçili birlikler bir limanda değil veya oradan deniz yolu yok. (Ceuta, Melilla, Tetuán, Palma, Mahón, Ibiza, Kantabri limanları...)")
		return
	transport_mode = true
	view.transport_marks = marks
	var parts: Array = []
	for rid in world.sea_regions.keys():
		var c: int = world.sea_control_of(rid)
		parts.append("%s: %s" % [world.sea_region_name(rid), world.sides[c]["name"] if c >= 1 else "tartışmalı"])
	hint_label.text = "Nakliye: yeşil limanlardan birine dokun (Nakliye düğmesine tekrar bas = iptal). " + " | ".join(parts)
	_refresh_all()

func _transport_tap(pid: int) -> void:
	var r: Dictionary = world.cmd_transport(view.sel_units.keys(), pid)
	_push_msg(String(r["msg"]))
	if int(r["n"]) > 0:
		transport_mode = false
		view.transport_marks = []
		hint_label.text = ""
		_refresh_all()

func _transport_cancel() -> void:
	transport_mode = false
	view.transport_marks = []
	hint_label.text = ""
	_refresh_all()

# ------------------------------------------------------------------ general / ordular bolumu (alt panel)
func _bar_max_width() -> float:
	# sol altta il bilgisi (~340 px) ve sag altta arac paneli (~140 px) var: orta bolum simetrik daraltilir
	var vw: float = get_viewport().get_visible_rect().size.x
	return maxf(300.0, vw - 2.0 * 344.0)

func _refresh_bar() -> void:
	if army_bar == null or world == null:
		return
	army_bar.visible = game_started
	if not game_started:
		return
	var aids: Array = []
	for aid in world.armies.keys():
		if int(world.armies[aid]["side"]) == world.player_side and world.army_nation(int(aid)) == "":
			aids.append(int(aid))
	aids.sort()
	var list: Array = []
	for aid2 in aids:
		var a: Dictionary = world.armies[aid2]
		var g: int = int(a["general"])
		var gname: String = ""
		if g != -1 and world.generals.has(g):
			gname = String(world.generals[g]["name"])
		var op: Dictionary = world.offense_of(aid2)
		list.append({"id": aid2, "name": String(a["name"]), "general": gname, "has_general": gname != "",
			"units": world.army_units(aid2).size(), "color": world.army_color(aid2),
			"attack": world.army_attack_on(aid2), "verdict": world.army_verdict(aid2),
			"bonus": -1 if op.is_empty() else int(round(float(op.get("bonus", 0.0)) * 100.0)),
			"waiting": not op.is_empty() and bool(op.get("waiting", false))})
	army_bar.set_data(list, sel_army, _bar_max_width(), true, line_draw or off_draw or not view.sel_units.is_empty(), line_draw, off_draw)
	var own_sel: bool = world.armies.has(sel_army) and int(world.armies[sel_army]["side"]) == world.player_side
	army_bar.set_stance(world.army_stance(sel_army) if own_sel else -1)
	army_bar.set_pockets(own_sel and world.army_pockets(sel_army))
	if vd_panel != null and vd_panel.visible:
		_vd_fill()

func _on_bar_stop(aid: int) -> void:
	if blocked() or not world.armies.has(aid):
		return
	var was_on: bool = world.army_attack_on(aid)
	world.cmd_army_stop_attack(aid)
	if was_on:
		_push_msg("%s: saldırı durduruldu." % String(world.armies[aid]["name"]))
	_refresh_bar()

func _on_bar_attack(aid: int) -> void:
	if blocked() or not world.armies.has(aid):
		return
	if world.army_attack_on(aid):
		return
	var r: Dictionary = world.cmd_offense_execute(aid)
	_push_msg(String(r["msg"]))
	_refresh_all()

func _on_bar_verdict(aid: int) -> void:
	if blocked() or not world.armies.has(aid):
		return
	if world.offenses.has(aid) and not off_draw and not line_draw:
		if vd_panel.visible and vd_aid == aid:
			vd_panel.visible = false
		else:
			vd_aid = aid
			vd_panel.visible = true
			_vd_fill()
		return
	var v: int = world.army_verdict(aid)
	var extra: String = ""
	if v == BarTheme.V_NONE:
		extra = " (saldırı planı çizilince burada görünecek)"
	_push_msg("%s — %s%s" % [String(world.armies[aid]["name"]), BarTheme.verdict_text(v), extra])

# ------------------------------------------------------------------ taarruz tarzi ve gorus ayrintisi (v0.24)
func _on_bar_stance() -> void:
	if blocked():
		return
	if not world.armies.has(sel_army) or int(world.armies[sel_army]["side"]) != world.player_side:
		_push_msg("Tarz seçmek için önce bir ordu kartına dokun.")
		return
	var s: int = (world.army_stance(sel_army) + 1) % 3
	world.cmd_army_set_stance(sel_army, s)
	var desc: Array = ["Dikkatli: yalnız dinç birlikler saldırır, yıpranan geri durur.", "Dengeli: olağan taarruz.", "Agresif: yorgun birlikler de saldırır, bir bölgeye daha çok yüklenilir."]
	_push_msg("%s — %s" % [String(world.armies[sel_army]["name"]), desc[s]])
	_refresh_bar()

func _on_bar_pockets() -> void:
	if blocked():
		return
	if not world.armies.has(sel_army) or int(world.armies[sel_army]["side"]) != world.player_side:
		_push_msg("Cep temizlemek için önce bir ordu kartına dokun.")
		return
	var on: bool = not world.army_pockets(sel_army)
	world.cmd_army_set_pockets(sel_army, on)
	_push_msg("%s — %s" % [String(world.armies[sel_army]["name"]), "cep temizleme açık: boş birlikler sarılmış düşmana saldırır." if on else "cep temizleme kapalı."])
	_refresh_bar()

func _build_vd_panel() -> void:
	vd_panel = _panel(army_bar, 0.94)
	army_bar.move_child(vd_panel, 0)
	vd_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vd_panel.visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	vd_panel.add_child(v)
	vd_info = _label("", v, 13, true)
	vd_info.custom_minimum_size = Vector2(440, 0)
	var b: Button = _btn("Kapat", _vd_close, v, 90, 34, 14)
	b.size_flags_horizontal = Control.SIZE_SHRINK_END

func _vd_close() -> void:
	vd_panel.visible = false

func _vd_fill() -> void:
	var d: Dictionary = world.offense_detail(vd_aid) if world.armies.has(vd_aid) else {}
	if d.is_empty() or off_draw or line_draw:
		vd_panel.visible = false
		return
	var st: String = ["Dikkatli", "Dengeli", "Agresif"][world.army_stance(vd_aid)]
	var t: String = "%s · %s · tarz: %s\n" % [String(world.armies[vd_aid]["name"]), BarTheme.verdict_text(int(d["verdict"])), st]
	if int(d.get("queued", 0)) > 0 or int(d.get("stage", 1)) > 1:
		t += "Aşama %d · sırada %d hat daha\n" % [int(d["stage"]), int(d["queued"])]
	if int(d["att_n"]) == 0:
		t += "Saldıracak dinç birlik yok ya da hedefe kara yolu kalmadı."
	else:
		t += "Güç: saldıran %d · savunan %d · oran %.2f (uygun ≥1,25 · kötü <0,70)\n" % [int(d["att"]), int(d["def"]), float(d["ratio"])]
		t += "Birlik: %d saldıran · %d savunan · cephe %d bölge\n" % [int(d["att_n"]), int(d["def_n"]), int(d["edge_n"])]
		t += "Savunana arazi ×%.2f · tahkimat ×%.2f\n" % [float(d["tdef"]), float(d["fort"])]
		t += "Saldıranlar: org %%%d · ikmal %%%d · plan +%%%d (en çok %%%d)\n" % [int(float(d["org"]) * 100.0), int(float(d["sup"]) * 100.0), int(round(float(d["bonus"]) * 100.0)), int(round(float(d["cap"]) * 100.0))]
		t += "→ " + _vd_advice(d)
	vd_info.text = t

func _vd_advice(d: Dictionary) -> String:
	if bool(d["waiting"]):
		return "Savaş ilanı bekleniyor; savunan güç tahmindir."
	var charging: bool = not bool(d["active"]) and float(d["bonus"]) < float(d["cap"]) * 0.6
	if int(d["verdict"]) == BarTheme.V_GOOD:
		return "Uygun; biraz beklersen plan bonusu daha da büyür." if charging else "Uygun: saldır."
	var tips: Array = []
	if float(d["org"]) < 0.6:
		tips.append("birlikler yorgun, dinlendir")
	if float(d["sup"]) < 0.6:
		tips.append("ikmal zayıf")
	if charging:
		tips.append("plan bonusunun dolmasını bekle")
	if float(d["fort"]) > 1.15:
		tips.append("tahkimatsız bir kesime çiz")
	if float(d["tdef"]) > 1.25:
		tips.append("arazi savunana yarıyor, düz bölgeden dolaş")
	if tips.size() < 2:
		tips.append("orduya birlik ekle ya da daha zayıf bir kesime çiz")
	return "%s; %s." % [String(tips[0]), String(tips[1])] if tips.size() > 1 else "%s." % String(tips[0])

# ------------------------------------------------------------------ savunma hatti cizimi (v0.21)
# Akis: birlik/ordu sec -> seritteki kalkan dugmesi -> sinir bolgelerine dokun -> (Tek sehir | Oto hat | manuel) -> Onayla
func _on_bar_line() -> void:
	if blocked():
		return
	if off_draw:
		_off_end(false)
	if line_draw:
		_line_end(true)
		return
	_line_begin()

func _build_line_panel() -> void:
	line_panel = _panel(army_bar, 0.92)
	army_bar.move_child(line_panel, 0)
	line_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	line_panel.visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	line_panel.add_child(v)
	var hdr := _label("SAVUNMA HATTI", v, 13)
	hdr.add_theme_color_override("font_color", Color(0.55, 0.78, 1.0))
	line_info = _label("", v, 13, true)
	line_info.custom_minimum_size = Vector2(440, 0)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	v.add_child(h)
	btn_line_single = _btn("Tek şehir", _on_line_single, h, 100, 38, 14, true)
	btn_line_auto = _btn("Oto hat", _on_line_auto, h, 190, 38, 14, true)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(sp)
	btn_line_ok = _btn("Onayla", _line_confirm, h, 100, 38, 15)
	_style_color(btn_line_ok, Color(0.10, 0.36, 0.18), Color(0.45, 0.90, 0.55), 2)
	btn_line_cancel = _btn("İptal", _on_line_cancel, h, 80, 38, 15)
	_style_color(btn_line_cancel, Color(0.40, 0.12, 0.12), Color(0.95, 0.45, 0.40), 2)
	var h2 := HBoxContainer.new()
	h2.add_theme_constant_override("separation", 4)
	v.add_child(h2)
	btn_line_add = _btn("Düzenle", _on_line_add, h2, 120, 36, 14)
	btn_line_add.tooltip_text = "Mevcut savunma hattındaki bölgeleri açar: dokunarak ekleyip çıkarabilirsin"
	btn_line_del = _btn("Plan sil", _on_line_delete, h2, 100, 36, 14)
	_style_color(btn_line_del, Color(0.40, 0.12, 0.12), Color(0.95, 0.45, 0.40), 2)
	btn_line_del.tooltip_text = "Seçili birliklerin savunma planını siler (birlikler yerinde kalır)"

func _line_begin() -> void:
	var ids: Array = []
	for id in view.sel_units.keys():
		if world.divisions.has(id):
			var u = world.divisions[id]
			if u.side == world.player_side and u.alive and not u.embarked:
				ids.append(int(id))
	if ids.is_empty():
		_push_msg("Savunma hattı için önce birlik veya ordu seç.")
		return
	var cand: Dictionary = world.line_candidates(world.player_side)
	if cand.is_empty():
		_push_msg("Hat çizilebilecek sınır bölgesi yok (kendi topraklarının başka ülkelerle sınırı).")
		return
	if transport_mode:
		_transport_cancel()
	if order_mode:
		_set_manual(false)
	line_draw = true
	line_units = ids
	line_pick = []
	line_edit = -1
	line_auto = false
	line_country = ""
	line_cand = cand
	_line_sync_view()
	_line_refresh()
	_push_msg("Savunma hattı: hattın geçeceği sınır bölgelerine dokun (vurgulananlar).")
	_refresh_bar()

# Bir sinir bolgesine dokunuldu: sec / secimi kaldir
func _line_tap(pid: int) -> void:
	if not line_cand.has(pid):
		_push_msg("Hat için kendi sınır bölgelerinden birine dokun (vurgulananlar).")
		return
	if line_pick.has(pid):
		line_pick.erase(pid)
	else:
		line_pick.append(pid)
	line_auto = false
	line_country = ""
	if line_pick.size() == 1:
		var opts: Array = world.line_countries_at(int(line_pick[0]), world.player_side)
		if not opts.is_empty():
			line_country = String(opts[0])
	_line_sync_view()
	_line_refresh()

# Taslak hat: tek bolge / oto hat (o ulkeyle tum sinir) / manuel secim
func _line_draft() -> Array:
	if not line_draw or line_pick.is_empty():
		return []
	if line_auto and line_pick.size() == 1 and line_country != "":
		return world.line_auto_provs(world.player_side, line_country)
	return line_pick.duplicate()

func _line_sync_view() -> void:
	if view != null:
		view.set_line_draw(line_cand if line_draw else {}, _line_draft())

func _on_line_single(_on: bool) -> void:
	# v0.22: toggled sinyali bool tasir; parametresiz imza Godot 4'te hic cagrilmadigi
	# icin dugmeler oluyordu (oto hat acilmiyordu). Dugme durumunu yoksay, modu uygula.
	_line_set_auto(false)

func _on_line_auto(_on: bool) -> void:
	_line_set_auto(true)

func _line_set_auto(on: bool) -> void:
	if line_pick.size() != 1:
		return
	if on and line_auto:
		# ayni dugmeye tekrar basis: bolge birden cok ulkeyle sinirsa siradaki ulke
		var opts: Array = world.line_countries_at(int(line_pick[0]), world.player_side)
		if opts.size() > 1:
			var i: int = opts.find(line_country)
			line_country = String(opts[(i + 1) % opts.size()])
	else:
		line_auto = on
	_line_sync_view()
	_line_refresh()

func _line_refresh() -> void:
	if line_panel == null:
		return
	line_panel.visible = line_draw
	if not line_draw:
		return
	var n: int = line_pick.size()
	btn_line_single.visible = n == 1
	btn_line_auto.visible = n == 1
	btn_line_single.set_pressed_no_signal(not line_auto)
	btn_line_auto.set_pressed_no_signal(line_auto)
	btn_line_ok.disabled = n == 0
	var has_plan: bool = not _line_plans().is_empty()
	btn_line_add.visible = has_plan
	btn_line_add.text = "Kaydet" if line_edit != -1 else ("Plana ekle" if n > 0 else "Düzenle")
	btn_line_add.disabled = false
	btn_line_del.visible = has_plan
	btn_line_ok.text = "Yeni hat" if has_plan else "Onayla"
	if n == 0 and has_plan:
		line_info.text = "Bu birliklerin planı var. “Düzenle” ile mevcut bölgeleri açıp ekleyip çıkarabilirsin."
	elif n == 0:
		line_info.text = "%d birlik. Hattın geçeceği sınır bölgelerine dokun. Birden çok bölgeye dokunursan manuel hat çizersin." % line_units.size()
	elif n == 1:
		var cname: String = world.line_country_name(line_country) if line_country != "" else "sınır"
		btn_line_auto.text = "Oto hat: %s" % cname
		if line_auto:
			var who: String = " (%s)" % world.line_hostile_names(world.player_side) if line_country == "HOSTILE" else " sınırının tamamı"
			line_info.text = "Oto hat · %s%s · %d bölge · %d birlik." % [cname, who, _line_draft().size(), line_units.size()]
		else:
			line_info.text = "Tek bölge · %s · %d birlik. Başka bir bölgeye dokunarak manuel hat çizebilirsin." % [String(world.provs[int(line_pick[0])]["name"]), line_units.size()]
	else:
		line_info.text = "Manuel hat · %d bölge · %d birlik. Dokunmaya devam et ya da onayla. (Seçili bölgeye tekrar dokunmak kaldırır.)" % [n, line_units.size()]

# Cizimdeki birliklerin bagli oldugu planlar: hat kimligi -> birlik sayisi
func _line_plans() -> Dictionary:
	var um: Dictionary = world.line_unit_map()
	var out: Dictionary = {}
	for id in line_units:
		if um.has(id):
			out[um[id]] = int(out.get(um[id], 0)) + 1
	return out

func _on_line_add() -> void:
	var plans: Dictionary = _line_plans()
	if plans.is_empty():
		_push_msg("Düzenlenecek savunma planı bulunamadı.")
		return
	var best: int = -1
	for lid in plans.keys():
		if best == -1 or int(plans[lid]) > int(plans[best]):
			best = int(lid)
	var draft: Array = _line_draft()
	if line_edit == -1 and draft.is_empty():
		line_edit = best
		# Mevcut hattin bolgelerini yukle -> dokunarak ekle veya cikar
		line_pick = []
		for ep in world.def_lines[best].get("provs", []):
			line_pick.append(int(ep))
		line_auto = false
		line_country = ""
		_line_sync_view()
		_line_refresh()
		_push_msg("Düzenleme modu: bölgelere dokunarak ekleyip çıkar, bitince Kaydet'e bas.")
		return
	var res: Dictionary = world.cmd_line_set_provs(line_edit, draft) if line_edit != -1 else world.cmd_line_add_provs(best, draft)
	_push_msg(String(res["msg"]))
	_line_end(false)
	_refresh_all()

func _on_line_delete() -> void:
	var n: int = world.cmd_line_delete(line_units)
	_push_msg("%d savunma planı silindi." % n)
	_line_end(false)
	_refresh_all()

func _line_confirm() -> void:
	if not line_draw or line_pick.is_empty():
		return
	var draft: Array = _line_draft()
	var kind: String = "manual"
	var country: String = ""
	if line_pick.size() == 1:
		kind = "auto" if line_auto else "single"
		country = line_country
	var res: Dictionary = world.cmd_line_create(line_units, draft, kind, country)
	var msg: String = String(res["msg"])
	if bool(res["ok"]):
		if int(res["n"]) < int(res["m"]):
			msg += " Birlik sayısı bölgeden az (%d/%d): bazı bölgeler boş kalacak." % [int(res["n"]), int(res["m"])]
		if int(res["stuck"]) > 0:
			msg += " %d birlik hatta ulaşamadı." % int(res["stuck"])
	_push_msg(msg)
	_line_end(false)
	_refresh_all()

func _on_line_cancel() -> void:
	_line_end(true)

func _line_end(announce: bool) -> void:
	var was: bool = line_draw
	line_draw = false
	line_units = []
	line_pick = []
	line_auto = false
	line_country = ""
	line_cand = {}
	if view != null:
		view.set_line_draw({}, [])
	if line_panel != null:
		line_panel.visible = false
	if announce and was:
		_push_msg("Savunma hattı çizimi iptal edildi.")
	_refresh_bar()

# Secili birlikleri hatlarindan cikar
func _release_lines() -> void:
	var ids: Array = view.sel_units.keys()
	if ids.is_empty():
		return
	var n: int = world.cmd_line_release(ids)
	_push_msg("%d birlik savunma hattından çıkarıldı." % n if n > 0 else "Seçili birlikler zaten bir hatta bağlı değil.")
	_refresh_all()

# ------------------------------------------------------------------ ofansif (taarruz) hatti cizimi (v0.23)
# Akis: ordu sec -> seritteki 2. dugme -> hedef hattinin gececegi DUSMAN bolgelerine dokun -> Onayla -> kartta ok ile baslat
func _on_bar_offense() -> void:
	if blocked():
		return
	if off_draw:
		_off_end(true)
		return
	if line_draw:
		_line_end(false)
	_off_begin()

func _build_off_panel() -> void:
	off_panel = _panel(army_bar, 0.92)
	army_bar.move_child(off_panel, 0)
	off_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	off_panel.visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	off_panel.add_child(v)
	var hdr := _label("TAARRUZ HATTI", v, 13)
	hdr.add_theme_color_override("font_color", Color(1.0, 0.62, 0.30))
	off_info = _label("", v, 13, true)
	off_info.custom_minimum_size = Vector2(440, 0)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	v.add_child(h)
	btn_off_back = _btn("Geri al", _off_back, h, 90, 38, 14)
	btn_off_del = _btn("Planı sil", _off_delete, h, 100, 38, 14)
	_style_color(btn_off_del, Color(0.30, 0.12, 0.12), Color(0.80, 0.40, 0.36), 2)
	btn_off_pop = _btn("Aşama sil", _off_pop, h, 96, 38, 14)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(sp)
	btn_off_next = _btn("Aşama ekle", _off_next, h, 112, 38, 15)
	_style_color(btn_off_next, Color(0.10, 0.36, 0.18), Color(0.45, 0.90, 0.55), 2)
	btn_off_ok = _btn("Onayla", _off_confirm, h, 100, 38, 15)
	_style_color(btn_off_ok, Color(0.10, 0.36, 0.18), Color(0.45, 0.90, 0.55), 2)
	btn_off_cancel = _btn("İptal", _off_cancel, h, 80, 38, 15)
	_style_color(btn_off_cancel, Color(0.40, 0.12, 0.12), Color(0.95, 0.45, 0.40), 2)

func _off_begin() -> void:
	if sel_army == -1 or not world.armies.has(sel_army):
		_push_msg("Taarruz hattı için önce bir ordu seç (birlikleri seç → + kartıyla ordu kur).")
		return
	if int(world.armies[sel_army]["side"]) != world.player_side:
		return
	if world.army_attack_on(sel_army) and not world.offenses.has(sel_army):
		_push_msg("Bu ordu saldırıda: yeni hat çizmek için önce kartındaki kare düğmeyle durdur.")
		return
	if transport_mode:
		_transport_cancel()
	if order_mode:
		_set_manual(false)
	vd_panel.visible = false
	off_draw = true
	off_aid = sel_army
	off_taps = []
	_off_sync()
	_push_msg("Taarruz hattı: hedef hattının geçeceği düşman bölgelerine dokun.")
	_refresh_bar()

# Hedef bolgesine dokunuldu: ekle / (secili ise) kaldir
func _off_tap(pid: int) -> void:
	if off_taps.has(pid):
		off_taps.erase(pid)
	else:
		if not world.offense_valid_target(world.player_side, pid):
			_push_msg("Hedef hattı için cepheden ulaşılabilen bir düşman (ya da savaşa girince düşman olacak tarafsız) bölgesine dokun.")
			return
		off_taps.append(pid)
	_off_sync()

func _off_back() -> void:
	if off_taps.is_empty():
		return
	off_taps.pop_back()
	_off_sync()

# Onizlemeyi (hedef hatti, koridor, ok) hesaplar; haritaya ve panele yansitir
func _off_sync() -> void:
	off_prev = {}
	if off_draw and not off_taps.is_empty():
		# plan varsa taslak "sonraki asama" olarak gosterilir
		if world.offenses.has(off_aid):
			off_prev = world.offense_stage_preview(off_aid, off_taps)
		if off_prev.is_empty():
			off_prev = world.offense_preview(world.player_side, off_aid, off_taps)
	if view != null:
		view.set_off_draw(off_prev if off_draw else {})
	_off_refresh()

func _off_refresh() -> void:
	if off_panel == null:
		return
	off_panel.visible = off_draw
	if not off_draw:
		return
	var n: int = off_taps.size()
	btn_off_back.disabled = n == 0
	var has_plan: bool = world.offenses.has(off_aid)
	var attacking: bool = world.army_attack_on(off_aid)
	var queued: int = world.offense_of(off_aid)["next"].size() if has_plan else 0
	btn_off_ok.disabled = n == 0 or attacking
	btn_off_ok.text = "Yeni hat" if has_plan else "Onayla"
	btn_off_next.visible = has_plan
	btn_off_next.disabled = not off_prev.has("label") or queued >= 2
	btn_off_pop.visible = queued > 0
	btn_off_del.visible = has_plan
	if has_plan and (n == 0 or off_prev.is_empty()):
		var cur: int = int(world.offense_of(off_aid).get("stage", 1))
		off_info.text = "%s · %d. hat çizili, sırada %d hat daha. İleride bir bölgeye dokunup “Aşama ekle” dersen ordu oraya kendiliğinden devam eder. “Yeni hat” planı baştan çizer%s." % [String(world.armies[off_aid]["name"]), cur, queued, " (önce saldırıyı durdur)" if attacking else ""]
		return
	if off_prev.has("label"):
		off_info.text = "%d. aşama taslağı: %d bölge. “Aşama ekle” önceki hattın arkasına ekler." % [int(off_prev["stage"]), off_prev["targets"].size()]
		return
	if n == 0 or off_prev.is_empty():
		off_info.text = "%s · hedef hattı çiz: saldırılacak düşman bölgelerine dokun. Birden çok bölgeye dokunursan hat birleşir; hat ne kadar genişse saldırı o kadar geniş ilerler." % String(world.armies[off_aid]["name"])
		return
	off_info.text = "Hedef hattı: %d bölge (genişlik) · koridor %d bölge · ~%d saldırı birliği · %s." % [off_prev["rem"].size(), off_prev["corridor"].size(), int(off_prev["need"]), BarTheme.verdict_text(int(off_prev["verdict"]))]
	if bool(off_prev.get("waiting", false)):
		off_info.text += " Tarafsız toprak: saldırı savaş ilanıyla başlar."

func _off_confirm() -> void:
	if not off_draw or off_taps.is_empty():
		return
	var res: Dictionary = world.cmd_offense_plan(off_aid, off_taps)
	_push_msg(String(res["msg"]))
	if bool(res["ok"]):
		_off_end(false)
	_refresh_all()

func _off_next() -> void:
	if not off_draw or off_taps.is_empty():
		return
	var res: Dictionary = world.cmd_offense_add_stage(off_aid, off_taps)
	_push_msg(String(res["msg"]))
	if bool(res["ok"]):
		_off_end(false)
	_refresh_all()

func _off_pop() -> void:
	if not off_draw:
		return
	world.cmd_offense_pop_stage(off_aid)
	view.off_rev += 1
	_off_sync()

func _off_delete() -> void:
	if not off_draw:
		return
	world.cmd_offense_delete(off_aid)
	_push_msg("Taarruz planı silindi.")
	_off_end(false)
	_refresh_all()

func _off_cancel() -> void:
	_off_end(true)

func _off_end(announce: bool) -> void:
	var was: bool = off_draw
	off_draw = false
	off_aid = -1
	off_taps = []
	off_prev = {}
	if view != null:
		view.set_off_draw({})
	if off_panel != null:
		off_panel.visible = false
	if announce and was:
		_push_msg("Taarruz hattı çizimi iptal edildi.")
	_refresh_bar()

# ------------------------------------------------------------------ uretim paneli (HOI4 uretim hatlari)
func _hide_econ_panels() -> void:
	if prod_panel != null:
		prod_panel.visible = false
	if air_panel != null:
		air_panel.visible = false

func _build_prod_panel() -> void:
	prod_panel = _panel(root, 0.97)
	prod_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	prod_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prod_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	prod_panel.visible = false
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(620, 0)
	v.add_theme_constant_override("separation", 5)
	prod_panel.add_child(v)
	var hr := HBoxContainer.new()
	v.add_child(hr)
	var t := _label("ÜRETİM — Askeri Fabrikalar", hr, 18)
	t.add_theme_color_override("font_color", Color(0.95, 0.82, 0.45))
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn("Kapat", _toggle_prod, hr, 90, 34, 14)
	prod_info = _label("", v, 13, true)
	for t2 in world.EQ_TYPES:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		v.add_child(row)
		var ic := TextureRect.new()
		ic.texture = _icon("eq_" + String(t2))
		ic.custom_minimum_size = Vector2(36, 36)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(ic)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 1)
		row.add_child(info)
		var l1 := _label("", info, 14)
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(0, 9)
		bar.min_value = 0.0
		bar.max_value = 100.0
		bar.show_percentage = false
		info.add_child(bar)
		_btn("−5", _prod_step.bind(String(t2), -5), row, 42, 36, 13)
		_btn("−", _prod_step.bind(String(t2), -1), row, 38, 36, 16)
		var cnt := _label("0", row, 17)
		cnt.custom_minimum_size = Vector2(30, 0)
		cnt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_btn("+", _prod_step.bind(String(t2), 1), row, 38, 36, 16)
		_btn("+5", _prod_step.bind(String(t2), 5), row, 42, 36, 13)
		prod_rows[String(t2)] = {"lbl": l1, "bar": bar, "cnt": cnt}
	var note := _label("Verim zamanla artar (yeşil çubuk); hatta fabrika eklemek verimi düşürür. Topçu ve zırh savaşta tükenir ve saldırıya bonus verir; uçaklar Hava panelinde kanat olur. Bombardıman fabrika çıktısını azaltır.", v, 12, true)
	note.add_theme_color_override("font_color", Color(0.75, 0.72, 0.62))

func _toggle_prod() -> void:
	if world.player_side == 0:
		return
	if prod_panel.visible:
		prod_panel.visible = false
		return
	_sfx_open()
	nation_panel.visible = false
	build_panel.visible = false
	menu_panel.visible = false
	dipl_panel.visible = false
	air_panel.visible = false
	prod_panel.visible = true
	_refresh_prod()

func _prod_step(t: String, delta: int) -> void:
	var err: String = world.cmd_prod_set(world.player_side, t, delta)
	if err != "":
		_push_msg(err)
	_refresh_prod()

func _refresh_prod() -> void:
	if prod_panel == null or not prod_panel.visible:
		return
	var s: int = world.player_side
	var avail: int = world.prod_avail(s)
	var used: int = world.prod_assigned(s)
	prod_info.text = "Askeri fabrika: %d kullanımda / %d · Boşta %d · Bombardıman hasarı %%%d" % [used, avail, max(0, avail - used), int(world.ind_damage(s) * 100.0)]
	for t in world.EQ_TYPES:
		var row: Dictionary = prod_rows[String(t)]
		var ln: Dictionary = world.prod[s][t]
		row["lbl"].text = "%s · stok %d · +%.2f/gün · verim %%%d" % [String(world.EQ_NAMES[t]), int(world.stock_of(s, String(t))), world.prod_output(s, String(t)), int(float(ln["eff"]) * 100.0)]
		row["bar"].value = float(ln["eff"]) * 100.0
		row["cnt"].text = str(int(ln["f"]))

# ------------------------------------------------------------------ hava paneli (kanatlar ve gorevler)
func _build_air_panel() -> void:
	air_panel = _panel(root, 0.97)
	air_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	air_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	air_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	air_panel.visible = false
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(660, 0)
	v.add_theme_constant_override("separation", 5)
	air_panel.add_child(v)
	var hr := HBoxContainer.new()
	v.add_child(hr)
	var t := _label("HAVA KUVVETLERİ", hr, 18)
	t.add_theme_color_override("font_color", Color(0.95, 0.82, 0.45))
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn("Kapat", _toggle_air, hr, 90, 34, 14)
	air_stock_lbl = _label("", v, 13, true)
	var nr := HBoxContainer.new()
	nr.add_theme_constant_override("separation", 6)
	v.add_child(nr)
	_btn("+ Avcı kanadı", _wing_new.bind("fighter"), nr, 0, 36, 14).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn("+ Yakın destek", _wing_new.bind("cas"), nr, 0, 36, 14).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn("+ Bombardıman", _wing_new.bind("bomber"), nr, 0, 36, 14).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 270)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	air_list = VBoxContainer.new()
	air_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	air_list.add_theme_constant_override("separation", 6)
	sc.add_child(air_list)
	var note := _label("Her kanat 12 uçaktır ve bir hava alanına bağlıdır (alan başına 24 uçak). Hava üstünlüğü (avcılar) karadaki savaşa ±%20 yansır; yakın destek saldırıya/savunmaya +%35'e kadar bonus verir; bombardıman düşman fabrikalarını ya da altyapısını vurur. Menzil: avcı ~1100, destek ~900, bombardıman ~1600.", v, 12, true)
	note.add_theme_color_override("font_color", Color(0.75, 0.72, 0.62))
	air_banner = _panel(root, 0.94)
	air_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	air_banner.offset_top = 104.0
	air_banner.offset_bottom = 56.0
	air_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	air_banner.visible = false
	var bv := HBoxContainer.new()
	bv.add_theme_constant_override("separation", 10)
	air_banner.add_child(bv)
	air_banner_lbl = _label("", bv, 15)
	air_banner_lbl.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0))
	_btn("İptal", _air_pick_cancel, bv, 90, 34, 14)

func _toggle_air() -> void:
	if world.player_side == 0:
		return
	if air_panel.visible:
		air_panel.visible = false
		return
	nation_panel.visible = false
	build_panel.visible = false
	menu_panel.visible = false
	dipl_panel.visible = false
	prod_panel.visible = false
	air_panel.visible = true
	_sfx_open()
	air_sig = ""
	_refresh_air()

func _wing_new(t: String) -> void:
	var err: String = world.cmd_wing_create(world.player_side, t)
	if err != "":
		_push_msg(err)
	air_sig = ""
	_refresh_air()

func _wing_cycle(wid: int) -> void:
	if not world.air_wings.has(wid):
		return
	var w: Dictionary = world.air_wings[wid]
	var lst: Array = world.TYPE_MISSIONS[String(w["type"])]
	var i: int = lst.find(String(w["mission"]))
	var nxt: String = String(lst[(i + 1) % lst.size()])
	var err: String = world.cmd_wing_mission(world.player_side, wid, nxt)
	if err != "":
		_push_msg(err)
	elif sfx != null:
		sfx.play("air_order", -9.0, 0.04)   # v0.50: hava emri sesi
	air_sig = ""
	_refresh_air()

func _wing_disband(wid: int) -> void:
	world.cmd_wing_disband(world.player_side, wid)
	air_sig = ""
	_refresh_air()

func _wing_pick(mode: String, wid: int) -> void:
	air_pick = mode
	air_pick_wing = wid
	air_panel.visible = false
	var w: Dictionary = world.air_wings[wid]
	if mode == "region":
		air_banner_lbl.text = "GÖREV BÖLGESİ SEÇ: haritada bir bölgeye dokun (%s menzili ~%d)" % [String(world.EQ_NAMES[String(w["type"])]), int(world.AIR_RANGE[String(w["type"])])]
	else:
		air_banner_lbl.text = "ÜS SEÇ: hava alanı olan kendi bölgene dokun"
	air_banner.visible = true

func _air_pick_tap(pid: int) -> void:
	var sid: String = String(world.provs[pid]["state"])
	if sid == "" or not world.states.has(sid):
		_push_msg("Geçerli bir bölgeye dokun.")
		return
	var err: String
	if air_pick == "region":
		err = world.cmd_wing_region(world.player_side, air_pick_wing, sid)
	else:
		err = world.cmd_wing_base(world.player_side, air_pick_wing, sid)
	if err != "":
		_push_msg(err)
		return
	_push_msg("Kanat ayarlandı: %s" % String(world.states[sid]["name"]))
	_air_pick_end()

func _air_pick_cancel() -> void:
	_air_pick_end()

func _air_pick_end() -> void:
	air_pick = ""
	air_pick_wing = -1
	air_banner.visible = false
	air_panel.visible = true
	air_sig = ""
	_refresh_air()

func _refresh_air() -> void:
	if air_panel == null or not air_panel.visible:
		return
	var s: int = world.player_side
	var st: Dictionary = world.eq_stock[s]
	air_stock_lbl.text = "Stok: Avcı %d · Yakın destek %d · Bombardıman %d   |   Toplam uçak %d" % [int(st["fighter"]), int(st["cas"]), int(st["bomber"]), world.total_planes(s)]
	var sig: String = air_stock_lbl.text
	var ids: Array = []
	for wid in world.air_wings.keys():
		if int(world.air_wings[wid]["side"]) == s:
			ids.append(int(wid))
	ids.sort()
	for wid2 in ids:
		var w: Dictionary = world.air_wings[wid2]
		sig += "|%d:%d:%s:%s:%s:%d" % [wid2, int(w["planes"]), String(w["mission"]), String(w["region"]), String(w["base"]), int(world.air_share(String(w["region"]), s) * 20.0)]
	if sig == air_sig:
		return
	air_sig = sig
	for c in air_list.get_children():
		c.queue_free()
	if ids.is_empty():
		var e := _label("Henüz kanat yok. Yukarıdan kanat kur (12 uçak stok gerekir) ve bir görev ver.", air_list, 14, true)
		e.add_theme_color_override("font_color", Color(0.85, 0.8, 0.6))
	for wid3 in ids:
		var w2: Dictionary = world.air_wings[wid3]
		var t: String = String(w2["type"])
		var panel := PanelContainer.new()
		air_list.add_child(panel)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 3)
		panel.add_child(v)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 6)
		v.add_child(hb)
		var ic := TextureRect.new()
		ic.texture = _icon("eq_" + t)
		ic.custom_minimum_size = Vector2(30, 30)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hb.add_child(ic)
		var share_txt: String = ""
		if world.air_sup.has(String(w2["region"])):
			share_txt = " · üstünlük %%%d" % int(world.air_share(String(w2["region"]), s) * 100.0)
		var bname: String = String(world.states[String(w2["base"])]["name"]) if world.states.has(String(w2["base"])) else "?"
		var rname: String = String(world.states[String(w2["region"])]["name"]) if world.states.has(String(w2["region"])) else "?"
		var l := Label.new()
		l.text = "%s · %d uçak · deneyim %%%d\nÜs: %s · Bölge: %s\nGörev: %s%s" % [world.wing_name(w2), int(w2["planes"]), int(float(w2["exp"]) * 100.0), bname, rname, String(world.MISSION_NAMES[String(w2["mission"])]), share_txt]
		l.add_theme_font_size_override("font_size", 13)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(l)
		var br := HBoxContainer.new()
		br.add_theme_constant_override("separation", 5)
		v.add_child(br)
		_btn("Görev ▸", _wing_cycle.bind(int(wid3)), br, 100, 32, 13)
		_btn("Bölge seç", _wing_pick.bind("region", int(wid3)), br, 100, 32, 13)
		_btn("Üs seç", _wing_pick.bind("base", int(wid3)), br, 90, 32, 13)
		_btn("Dağıt", _wing_disband.bind(int(wid3)), br, 80, 32, 13)


# ------------------------------------------------------------------ yenileme
func _short_unit(u, on_line: bool = false) -> String:
	var f: String = ""
	if u.embarked:
		f += " DENİZDE"
	if u.pocketed:
		f += " K"
	if u.routed:
		f += " D"
	if u.attack_target != -1:
		f += " S"
	elif not u.path.is_empty():
		f += " Y"
	if on_line:
		f += " Hat"
	if world.off_units.has(u.id):
		f += " Taarruz"
	var ep: String = ""
	if u.entrench >= 0.05:
		ep = " Sip%d" % int(round(u.entrench * 3.0))
	return "%s  %d/%d  M%d  %d%%%s%s" % [u.name.split(" (")[0], int(u.org), int(u.org_max), int(u.moral), int(u.supply * 100.0), ep, f]

func _refresh_all() -> void:
	if world == null:
		return
	view.refresh_front()
	_refresh_top(true)
	if diplo_panel != null and diplo_panel.visible:
		_refresh_diplo()
	_refresh_chip(true)
	_refresh_army(true)
	_refresh_bar()
	_refresh_build(true)
	_refresh_battle(true)

func _refresh_top(force: bool = false) -> void:
	var s: int = world.player_side
	var f_id: String = ""
	var f_p: int = -1
	var r_br: String = ""
	var r_p: int = -1
	var eq_v: int = 0
	var pp_v: int = 0
	var mp_v: int = 0
	if s != 0:
		var fp_f: float = world.focus_progress(s)
		if fp_f >= 0.0:
			f_id = String(world.focus_active[s].get("id", ""))
			f_p = int(fp_f * 100.0)
		if not world.research[s].is_empty():
			r_br = String(world.research[s].get("branch", ""))
			if r_br != "":
				r_p = int(world.research_progress(s, r_br) * 100.0)
		eq_v = int(world.sides[s]["equipment"])
		pp_v = int(world.pp.get(s, 0.0))
		mp_v = int(world.manpower.get(s, 0.0))
	var sig: String = "%d|%d|%s|%d|%d|%d|%d|%s:%d|%s:%d|%d" % [world.hour, s, world.player_country, speed, pp_v, mp_v, eq_v, f_id, f_p, r_br, r_p, world.air_wings.size()]
	if not force and sig == _top_sig:
		return
	_top_sig = sig
	date_label.text = world.date_text()
	if s == 0:
		lbl_pp.text = "YZ"
		lbl_man.text = "-"
		lbl_air.text = "%d/%d" % [world.total_planes(1), world.total_planes(2)]
		lbl_eq.text = "%d/%d" % [world.count_units(1), world.count_units(2)]
		var t1: Dictionary = world.side_totals(1)
		var t2: Dictionary = world.side_totals(2)
		lbl_civ.text = "%d/%d" % [t1["civ"], t2["civ"]]
		lbl_mil.text = "%d/%d" % [t1["mil"], t2["mil"]]
		return
	var e: int = world.other(s)
	var t: Dictionary = world.side_totals(s)
	if top_flag != null:
		top_flag.texture = _country_flag_tex(world.player_country, s)
	lbl_pp.text = str(pp_v)
	lbl_man.text = "%dK" % mp_v
	lbl_air.text = str(world.total_planes(s))
	lbl_eq.text = str(eq_v)
	lbl_civ.text = str(t["civ"])
	lbl_mil.text = str(t["mil"])
	var ftxt: String = ""
	if f_p >= 0:
		var fname: String = String(world._find_focus(world.SIDE_KEYS[s], f_id).get("name", f_id))
		ftxt += " · Hedef: %s %%%d" % [fname, f_p]
	if r_p >= 0 and world.tech_defs.has(r_br):
		ftxt += " · Araş: %s %%%d" % [String(world.tech_defs[r_br]["name"]), r_p]
	var spd: String = "duraklatıldı" if speed == 0 else "hız %d (%.1f gün/sn)" % [speed, float(HOURS_PER_SEC[speed]) / 24.0]
	var total_days: int = int((world.end_unix - world.start_unix) / 86400)
	var day_now: int = int(world.hour / 24)
	status_label.text = "Bölge %d/%d · Birlik %d/%d · Puan %d–%d · Gün %d/%d · %s%s" % [world.count_provinces(s), world.count_provinces(e), world.count_units(s), world.count_units(e), int(world._score(s)), int(world._score(e)), day_now, total_days, spd, ftxt]

func _refresh_chip(force: bool = false) -> void:
	var pid: int = sel_prov
	var p_ctrl: int = int(world.ctrl[pid]) if pid > 0 else -1
	var p_bat: int = 1 if (pid > 0 and world.battles_now.has(pid)) else 0
	var p_cnt: int = world.prov_units[pid].size() if pid > 0 else 0
	var sig: String = "%d|%d|%d|%d|%d|%d" % [pid, world.hour, world.player_side, p_ctrl, p_bat, p_cnt]
	if not force and sig == _chip_sig:
		return
	_chip_sig = sig
	if pid <= 0:
		chip_label.text = "Haritada bir bölgeye dokun."
		return
	var pd: Dictionary = world.provs[pid]
	var sid: String = pd["state"]
	var stn: String = ""
	if sid != "" and world.states.has(sid):
		stn = world.states[sid]["name"]
	var lvl: int = int(world.supply_level(world.player_side, pid) * 100.0)
	var txt: String = "%s (%s) · %s\n%s · Altyapı %d · %s · İkmal %%%d" % [pd["name"], stn, world.side_label(world.ctrl[pid]), TERR_TR.get(pd["terrain"], "?"), world.infra_eff(pid), WEATHER_TR.get(world.weather_at(pid), "?"), lvl]
	if pd["rivers"].size() > 0:
		txt += " · Nehir"
	if int(pd.get("bunk", 0)) > 0:
		txt += " · Bunker %d" % int(pd["bunk"])
	if pd["blocked"] and String(pd.get("country", "")) != "OUT":
		txt += " · TARAFSIZ (savaş ilan edilmeden girilmez)"
	var en: int = 0
	var org: float = 0.0
	for id in world.prov_units[pid]:
		var d = world.divisions[id]
		if d.side != world.player_side:
			en += 1
			org += d.org / max(d.org_max, 1.0)
	if en > 0:
		txt += "\nDüşman: %d birlik (ort. org %%%d)" % [en, int(100.0 * org / float(en))]
	if world.battles_now.has(pid):
		txt += "\nSAVAŞ SÜRÜYOR"
	chip_label.text = txt

# Birden fazla ordudan birlik secildiyse: ordulari listele + birlestirme secenegi
func _largest_army(aids: Array) -> int:
	var best: int = -1
	var bn: int = -1
	for a in aids:
		var n: int = world.army_units(int(a)).size()
		if n > bn:
			bn = n
			best = int(a)
	return best

func _refresh_multi() -> void:
	var counts: Dictionary = {}
	for id in view.sel_units.keys():
		if not world.divisions.has(id):
			continue
		var ar: int = world.divisions[id].army
		if ar != -1 and world.armies.has(ar):
			counts[ar] = int(counts.get(ar, 0)) + 1
	var aids: Array = counts.keys()
	aids.sort()
	multi_aids = aids
	if aids.size() < 2:
		multi_box.visible = false
		multi_sig = ""
		return
	if not aids.has(multi_target):
		multi_target = _largest_army(aids)
	var sig: String = "%d|" % multi_target
	for a in aids:
		sig += "%d:%d:%d;" % [a, counts[a], world.army_units(int(a)).size()]
	multi_box.visible = true
	if sig == multi_sig:
		return
	multi_sig = sig
	for c in multi_box.get_children():
		c.queue_free()
	var hdr := _label("SEÇİLİ %d ORDU" % aids.size(), multi_box, 14)
	hdr.add_theme_color_override("font_color", Color(0.95, 0.82, 0.45))
	var total: int = 0
	for aid in aids:
		var a2: Dictionary = world.armies[aid]
		var tot: int = world.army_units(int(aid)).size()
		total += tot
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 4)
		multi_box.add_child(hb)
		var sw := ColorRect.new()
		sw.custom_minimum_size = Vector2(10, 30)
		sw.color = world.army_color(int(aid))
		hb.add_child(sw)
		var nm := Label.new()
		nm.text = "%s (%d/%d)" % [String(a2["name"]), int(counts[aid]), tot]
		nm.clip_text = true
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.add_theme_font_size_override("font_size", 13)
		hb.add_child(nm)
		var tb: Button = _btn("Ana", _set_merge_target.bind(int(aid)), hb, 48, 30, 12)
		tb.modulate = Color(1, 1, 0.5) if int(aid) == multi_target else Color(1, 1, 1)
		tb.tooltip_text = "Birleşen ordu bu ordunun adını, komutanını ve emirlerini korur"
		_btn("Seç", _select_only_army.bind(int(aid)), hb, 48, 30, 12)
	var tname: String = String(world.armies[multi_target]["name"]) if world.armies.has(multi_target) else "-"
	var mb: Button = _btn("Birleştir: %d ordu → %s (%d birlik)" % [aids.size(), tname, total], _merge_selected, multi_box, 0, 38, 14)
	_style_color(mb, Color(0.10, 0.22, 0.30), Color(0.45, 0.80, 0.95), 3)

func _set_merge_target(aid: int) -> void:
	multi_target = aid
	multi_sig = ""
	_refresh_multi()

func _select_only_army(aid: int) -> void:
	_select_army(aid, false)
	_refresh_all()

func _merge_selected() -> void:
	if multi_aids.size() < 2 or not world.armies.has(multi_target):
		return
	var others: Array = []
	for a in multi_aids:
		if int(a) != multi_target:
			others.append(int(a))
	var target: int = multi_target
	_push_msg(world.cmd_merge_armies(target, others))
	multi_sig = ""
	_select_army(target, false)
	_refresh_all()

func _refresh_army(force: bool) -> void:
	var ids: Array = []
	for id in panel_ids:
		if world.divisions.has(id):
			ids.append(id)
	army_panel.visible = not ids.is_empty()
	if not army_panel.visible:
		return
	var amode: bool = sel_army != -1 and world.armies.has(sel_army)
	if amode:
		multi_box.visible = false
		multi_sig = ""
	else:
		_refresh_multi()
	new_army_btn.visible = not amode
	join_row.visible = not amode
	if not amode:
		_refresh_join_list()
	gen_btn.disabled = not amode
	color_btn.disabled = not amode
	name_edit.editable = amode
	if not amode:
		palette_box.visible = false
		if not name_edit.has_focus():
			name_edit.text = "Karışık / ordusuz seçim"
		_style_color(color_btn, Color(0.3, 0.3, 0.3), Color(0.6, 0.6, 0.6), 2)
		gen_btn.text = "Komutan: önce ordu kur"
		info_label.text = "%d birlik seçili. Ordu kurmak için + kullan." % view.sel_units.size()
		if multi_aids.size() >= 2:
			name_edit.text = "Birden çok ordu seçili" if not name_edit.has_focus() else name_edit.text
			info_label.text = "%d birlik · %d ordu seçili. Ana ordu seçip 'Birleştir' ile tek orduda topla." % [view.sel_units.size(), multi_aids.size()]
	else:
		var a: Dictionary = world.armies[sel_army]
		if not name_edit.has_focus():
			name_edit.text = String(a["name"])
		_style_color(color_btn, world.army_color(sel_army), Color(1, 1, 1, 0.9), 2)
		var g: int = int(a["general"])
		gen_btn.text = "Komutan: %s  >" % (world.generals[g]["name"] if g != -1 and world.generals.has(g) else "yok (ata)")
		var us: Array = world.army_units(sel_army)
		var org: float = 0.0
		var mor: float = 0.0
		for u in us:
			org += u.org / max(u.org_max, 1.0)
			mor += u.moral
		var n: int = max(us.size(), 1)
		var stat: String = " · ▶ Saldırı emri" if world.army_attack_on(sel_army) else ""
		info_label.text = "%d birlik (%d seçili) · Org %%%d · Moral %d%s" % [us.size(), view.sel_units.size(), int(100.0 * org / float(n)), int(mor / float(n)), stat]
	if force or ids != panel_ids_shown:
		for c in unit_box.get_children():
			c.queue_free()
		rows = {}
		panel_ids_shown = ids.duplicate()
		var ulm: Dictionary = world.line_unit_map()
		for id in ids:
			var u2 = world.divisions[id]
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 3)
			hb.mouse_filter = Control.MOUSE_FILTER_PASS
			var sw := ColorRect.new()
			sw.custom_minimum_size = Vector2(6, 28)
			sw.color = world.army_color(u2.army)
			sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hb.add_child(sw)
			var cb := CheckBox.new()
			cb.text = _short_unit(u2, ulm.has(id))
			cb.clip_text = true
			cb.custom_minimum_size = Vector2(0, 30)
			cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cb.button_pressed = view.sel_units.has(id)
			cb.focus_mode = Control.FOCUS_NONE
			cb.mouse_filter = Control.MOUSE_FILTER_PASS
			cb.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
			cb.gui_input.connect(_unit_scroll_input)
			cb.add_theme_font_size_override("font_size", 13)
			cb.toggled.connect(_on_row_toggled.bind(id))
			hb.add_child(cb)
			unit_box.add_child(hb)
			rows[id] = cb
	else:
		var ulm2: Dictionary = world.line_unit_map()
		for id in ids:
			if rows.has(id) and is_instance_valid(rows[id]):
				rows[id].text = _short_unit(world.divisions[id], ulm2.has(id))


# ------------------------------------------------------------------ insa paneli
func _select_state(sid: String) -> void:
	sel_state = sid
	var idx: int = state_ids.find(sid)
	if idx != -1:
		state_list.select(idx)
	_refresh_build(false)

func _on_state_picked(idx: int) -> void:
	if idx >= 0 and idx < state_ids.size():
		sel_state = state_ids[idx]
		view.focus_on(int(world.states[sel_state]["center"]))
		_refresh_build(false)

func _build(kind: String) -> void:
	if sel_state == "":
		_push_msg("Önce bir eyalet seç.")
		return
	var err: String = world.cmd_queue_build(world.player_side, sel_state, kind)
	if err != "":
		_push_msg("İnşa edilemez: %s" % err)
	else:
		_push_msg("%s kuyruğa eklendi: %s" % [world.kind_name(kind), world.states[sel_state]["name"]])
	_refresh_build(false)

func _cancel_build() -> void:
	var sel: PackedInt32Array = queue_list.get_selected_items()
	if sel.size() > 0:
		world.cmd_cancel_build(world.player_side, sel[0])
		_refresh_build(true)

func _cancel_train(idx: int) -> void:
	world.cmd_cancel_train(world.player_side, idx)
	_push_msg("Eğitim iptal edildi; teçhizat ve insan gücü iade edildi.")
	_refresh_build(true)
	_refresh_top(true)

func _train(tpl: String) -> void:
	var err: String = world.cmd_queue_train(world.player_side, tpl)
	if err != "":
		_push_msg("Eğitilemedi: %s" % err)
	else:
		_push_msg("Eğitim başladı: %s" % world.templates[tpl]["name"])
	_refresh_build(true)
	_refresh_top(true)

func _refresh_build(force: bool) -> void:
	if not build_panel.visible:
		return
	var side: int = world.player_side
	if side == 0:
		return
	var q_arr: Array = world.sides[side]["queue"]
	var tr_arr: Array = world.sides[side]["train"]
	var b_sig: String = "%d|%d|%s|%d|%d|%d|%d" % [side, world.hour, sel_state, int(world.sides[side]["equipment"]), q_arr.size(), tr_arr.size(), int(world.manpower.get(side, 0.0))]
	if not force and b_sig == _build_sig:
		return
	_build_sig = b_sig
	var t: Dictionary = world.side_totals(side)
	build_summary.text = "Teçhizat: %d | Sivil fabrika: %d (%d puan/gün) | Askeri: %d | Çelik/kömür: %d" % [int(world.sides[side]["equipment"]), t["civ"], t["civ"], t["mil"], t["steel"]]
	var ids: Array = []
	for sid in world.states.keys():
		var st: Dictionary = world.states[sid]
		if world.ctrl[int(st["center"])] == side:
			ids.append(sid)
	if force or ids != state_ids:
		state_ids = ids
		state_list.clear()
		for sid in state_ids:
			var st2: Dictionary = world.states[sid]
			state_list.add_item("%s  (yeni slot %d/%d)" % [st2["name"], world.state_used_slots(sid, side), st2["slots"]])
		if sel_state != "" and state_ids.has(sel_state):
			state_list.select(state_ids.find(sel_state))
	else:
		for i in range(state_ids.size()):
			var st3: Dictionary = world.states[state_ids[i]]
			state_list.set_item_text(i, "%s  (yeni slot %d/%d)" % [st3["name"], world.state_used_slots(state_ids[i], side), st3["slots"]])
	if sel_state != "" and world.states.has(sel_state):
		var s: Dictionary = world.states[sel_state]
		var res: String = ""
		for k in s["res"].keys():
			res += "%s:%d " % [k, int(s["res"][k])]
		state_detail.text = "%s\nSivil %d (+%d) | Askeri %d (+%d) | Yeni slot %d/%d\nAltyapı +%d | Tahkimat %d/3 | Hava alanı %d/3 | Hava: %s\nKaynak: %s" % [s["name"], s["civ"], s["civ_b"], s["mil"], s["mil_b"], world.state_used_slots(sel_state, side), s["slots"], s["infra_b"], s["fort"], s["airf"], WEATHER_TR.get(world.weather.get(sel_state, "clear"), "?"), res if res != "" else "yok"]
	else:
		state_detail.text = "Bir eyalet seç (listeden veya haritada eyalete dokunarak)."
	queue_list.clear()
	for q in q_arr:
		var pct: int = int(100.0 * float(q["progress"]) / float(q["cost"]))
		queue_list.add_item("%s — %s  %%%d" % [world.kind_name(q["kind"]), world.states[q["state"]]["name"], pct])
	var trn: Array = world.sides[side]["trainable"]
	if force or trn != last_trainable:
		last_trainable = trn.duplicate()
		for c in train_box.get_children():
			c.queue_free()
		for tpl in trn:
			var tt: Dictionary = world.templates[tpl]
			var eqn: String = "" if world.train_eq_type(String(tpl)) == "inf" else " zırh"
			_btn("Eğit: %s (%d%s)" % [tt["name"], int(tt["cost"]), eqn], _train.bind(tpl), train_box, 0, 36, 14)
	if train_queue_box != null:
		var tq_sig: String = "%d|" % side
		for ti in range(tr_arr.size()):
			var td: Dictionary = tr_arr[ti]
			tq_sig += "%s:%d;" % [String(td.get("tpl", "")), int(ceil(float(td.get("days", 0.0))))]
		if force or tq_sig != last_train_queue_sig:
			last_train_queue_sig = tq_sig
			for c2 in train_queue_box.get_children():
				c2.queue_free()
			if not tr_arr.is_empty():
				var hdr := _label("Süren eğitimler:", train_queue_box, 14)
				hdr.add_theme_color_override("font_color", Color(0.85, 0.8, 0.6))
				for ti2 in range(tr_arr.size()):
					var td2: Dictionary = tr_arr[ti2]
					var tpl_id: String = String(td2.get("tpl", ""))
					var tname: String = String(world.templates.get(tpl_id, {}).get("name", tpl_id))
					var rem_d: int = maxi(1, int(ceil(float(td2.get("days", 0.0)))))
					var row_h := HBoxContainer.new()
					row_h.add_theme_constant_override("separation", 6)
					train_queue_box.add_child(row_h)
					var rl := _label("%s — %d gün kaldı" % [tname, rem_d], row_h, 13)
					rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					_btn("İptal", _cancel_train.bind(ti2), row_h, 64, 30, 12)

# ------------------------------------------------------------------ milli yonetim
func _open_war_panel() -> void:
	if war_panel == null:
		return
	war_panel.visible = true
	if diplo_panel != null:
		diplo_panel.visible = false
	if peace_panel != null:
		peace_panel.visible = false
	_refresh_war_panel()

func _build_war_panel() -> void:
	war_panel = _panel(root, 0.96)
	war_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	war_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	war_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	war_panel.visible = false
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(540, 260)
	v.add_theme_constant_override("separation", 8)
	war_panel.add_child(v)
	var hdr := HBoxContainer.new()
	v.add_child(hdr)
	var ttl := _label("SAVAŞ GENEL BAKIŞ", hdr, 20)
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ttl.add_theme_color_override("font_color", Color(0.98, 0.86, 0.50))
	_btn("×", func(): war_panel.visible = false, hdr, 34, 30, 15)
	war_body = _label("", v, 14, true)
	var br := HBoxContainer.new()
	br.add_theme_constant_override("separation", 8)
	v.add_child(br)
	var bp: Button = _btn("Barış Görüşmeleri Aç", _open_peace_conference, br, 220, 40, 14)
	_style_color(bp, Color(0.14, 0.34, 0.22), Color(0.55, 0.92, 0.65), 2)
	_btn("Kapat", func(): war_panel.visible = false, br, 100, 40, 14)

func _refresh_war_panel() -> void:
	if war_panel == null or not war_panel.visible:
		return
	var ov: Dictionary = world.war_overview_data()
	var st_txt: String = "SAVAŞTA" if bool(ov["active"]) else "BARIŞ DÖNEMİ"
	var txt: String = "Durum: %s · Dünya Gerilimi: %%%d

" % [st_txt, int(round(float(ov["tension"])))]
	var n1: String = String(world.sides[1]["name"])
	var n2: String = String(world.sides[2]["name"])
	var p1: int = int(ov["provs"][1])
	var p2: int = int(ov["provs"][2])
	var d1: int = int(ov["divs"][1])
	var d2: int = int(ov["divs"][2])
	var f1: int = int(ov["facs"][1])
	var f2: int = int(ov["facs"][2])
	var s1: int = int(ov["surrender"][1])
	var s2: int = int(ov["surrender"][2])
	var c1: int = int(ov["casualties"].get(1, 0))
	var c2: int = int(ov["casualties"].get(2, 0))
	txt += "%s  —  İl: %d · Tümen: %d · Fabrika: %d · Teslimiyet: %%%d · Kayıp: %dK
" % [n1, p1, d1, f1, s1, c1]
	txt += "%s  —  İl: %d · Tümen: %d · Fabrika: %d · Teslimiyet: %%%d · Kayıp: %dK

" % [n2, p2, d2, f2, s2, c2]
	var tot: int = maxi(1, p1 + p2)
	txt += "Savaş Katılımı (Tahmini): %s %%%d  |  %s %%%d" % [n1, int(round(float(p1) / float(tot) * 100.0)), n2, int(round(float(p2) / float(tot) * 100.0))]
	var c_arr: Array = ov.get("countries", [])
	if c_arr.size() > 0:
		txt += "\n\nDİĞER ÜLKELER (BAŞKENT / TESLİMİYET / SKOR):"
		for ci in c_arr:
			var cap_st: String = "KAPİTÜLE" if bool(ci["capitulated"]) else ("%%%d" % int(ci["surrender"]))
			txt += "\n• %s — Başkent: %s · Teslimiyet: %s · VP: %d · Skor: %d" % [String(ci["name"]), String(ci["capital"]), cap_st, int(ci["vp"]), int(ci["war_score"])]
	war_body.text = txt

func _on_peace_conference_ready(info: Dictionary) -> void:
	peace_mode = "take"
	if war_panel != null:
		war_panel.visible = false
	if peace_panel != null:
		peace_panel.visible = true
		_refresh_peace_panel()
	_push_msg(String(info.get("reason", "Otomatik Barış Konferansı açıldı.")))

func _open_peace_conference() -> void:
	# v0.46.14: konferans ancak savas bitmis/karsi taraf kapitule etmisken acilabilir;
	# onceki hali baris doneminde bile "bedava ilhak" kapisuydu.
	if not world.pending_peace_conf:
		_push_msg("Aktif bir barış konferansı yok: savaş bir tarafın teslim olmasıyla biter.")
		return
	world.peace_open_calc()
	peace_mode = "take"
	if war_panel != null:
		war_panel.visible = false
	peace_panel.visible = true
	_refresh_peace_panel()

func _build_peace_panel() -> void:
	peace_panel = _panel(root, 0.97)
	peace_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	peace_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	peace_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	peace_panel.visible = false
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(600, 420)
	v.add_theme_constant_override("separation", 6)
	peace_panel.add_child(v)
	var hdr := HBoxContainer.new()
	v.add_child(hdr)
	var ttl := _label("BARIŞ KONFERANSI", hdr, 20)
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ttl.add_theme_color_override("font_color", Color(0.98, 0.88, 0.56))
	_btn("×", func(): peace_panel.visible = false, hdr, 34, 30, 15)
	peace_hdr_lbl = _label("", v, 14)
	peace_hdr_lbl.add_theme_color_override("font_color", Color(0.75, 0.95, 0.78))
	var mrow := HBoxContainer.new()
	mrow.add_theme_constant_override("separation", 4)
	v.add_child(mrow)
	for item in [["take", "Eyalet Al"], ["puppet", "Kukla Yap"], ["government", "Hükümet Değiştir"], ["liberate", "Özgürleştir"]]:
		var mk: String = String(item[0])
		var ml: String = String(item[1])
		var mb: Button = _btn(ml, _set_peace_mode.bind(mk), mrow, 0, 34, 12)
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	peace_list = VBoxContainer.new()
	peace_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	peace_list.add_theme_constant_override("separation", 4)
	sc.add_child(peace_list)
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 8)
	v.add_child(brow)
	var b_ok: Button = _btn("Onayla ve Çık (Barışı İmzala)", _on_peace_confirm, brow, 260, 40, 14)
	_style_color(b_ok, Color(0.14, 0.36, 0.20), Color(0.55, 0.94, 0.65), 2)
	_btn("İptal", func(): peace_panel.visible = false, brow, 90, 40, 14)

func _refresh_peace_panel() -> void:
	if peace_panel == null or not peace_panel.visible:
		return
	var mode_tr := {"take": "Eyalet Al", "puppet": "Kukla Yap", "government": "Hükümet Değiştir", "liberate": "Özgürleştir"}
	var l_nm: String = String(world.peace_context.get("loser_name", ""))
	var hdr_extra: String = ("  ·  Mağlup: %s" % l_nm) if l_nm != "" else ""
	peace_hdr_lbl.text = "Kalan Savaş Puanı: %d  ·  Aktif Talep: %d  ·  Tür: %s%s" % [world.peace_score, world.peace_demands.size(), String(mode_tr.get(peace_mode, "Eyalet Al")), hdr_extra]
	for ch in peace_list.get_children():
		ch.queue_free()
	# v0.46.14: talep listesi KAZANAN tarafin perspektifinden kurulur; oyuncu kaybettiyse
	# liste kilitlenir (talep edemez, yalnizca antlaşmayı imzalar).
	var my_s: int = maxi(1, int(world.peace_context.get("winner_side", maxi(1, world.player_side))))
	var en_s: int = world.other(my_s)
	var player_won: bool = world.player_side == 0 or my_s == maxi(1, world.player_side)
	if not player_won:
		var lose_lbl := _label("Savaşı kaybettin. Kazanan taraf şartlarını dayatıyor — imzala ve kabul et.", peace_list, 14)
		lose_lbl.add_theme_color_override("font_color", Color(0.95, 0.55, 0.45))
		return
	var loser_tags: Array = world.peace_context.get("loser_tags", [])
	var picked: Dictionary = {}
	for dm in world.peace_demands:
		picked[String(dm["sid"])] = String(dm["type"])
	var shown: int = 0
	for sid in world.states.keys():
		var st: Dictionary = world.states[sid]
		var st_cty: String = String(st.get("country", ""))
		var in_losers: bool = loser_tags.has(st_cty)
		# v0.49: ULKE savasinda (loser_tags dolu) listeye YALNIZ maglub ulkenin eyaletleri
		# girer — onceki kural "dusman tarafin kontrolundeki her eyalet"i de ekliyordu:
		# Turkiye'nin Irak konferansinda 27 ALMAN eyaleti gorunup alinabiliyordu.
		# Ana savasta eyalet, HERHANGI bir ili dusman elindeyse listelenir (eskiden yalniz
		# center; hala savasan eyaletler listede yoktu -> alinsa da Fransa'da kaliyordu) VEYA
		# eyaletin ulkesi kapitule ettiyse listelenir.
		var is_listed: bool = false
		if not loser_tags.is_empty():
			is_listed = in_losers
		else:
			for pid_l in st.get("provinces", []):
				if int(world.ctrl[int(pid_l)]) == en_s:
					is_listed = true
					break
			if not is_listed and bool(world.country_capitulated.get(st_cty, false)):
				is_listed = true
		if not is_listed:
			continue
		var cost: int = world.peace_state_cost(sid, peace_mode)
		var svp: int = world._state_vp(sid)
		var row := HBoxContainer.new()
		peace_list.add_child(row)
		var is_p: bool = picked.has(sid)
		var can_afford: bool = is_p or cost <= world.peace_score
		var tag_txt: String = (" [SEÇİLİ: %s]" % String(mode_tr.get(picked[sid], ""))) if is_p else (" [Puan Yetersiz]" if not can_afford else "")
		var lb := _label("%s (%d il · %d VP) — %d puan%s" % [String(st.get("name", sid)), int(st.get("provinces", []).size()), svp, cost, tag_txt], row, 12)
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var btn: Button = _btn("Geri Al" if is_p else "Talep Et", _on_peace_toggle.bind(sid), row, 88, 30, 11)
		if is_p:
			_style_color(btn, Color(0.40, 0.16, 0.16), Color(0.95, 0.50, 0.45), 1)
		elif not can_afford:
			btn.disabled = true
		shown += 1
		if shown >= 80:
			break

func _set_peace_mode(mk: String) -> void:
	peace_mode = mk
	_refresh_peace_panel()

func _on_peace_toggle(sid: String) -> void:
	var res: Dictionary = world.peace_toggle_demand(sid, peace_mode)
	_push_msg(String(res.get("msg", "")))
	_refresh_peace_panel()

func _on_peace_confirm() -> void:
	var res: Dictionary = world.peace_confirm_all()
	peace_panel.visible = false
	if not bool(res.get("ok", true)):
		_push_msg("Barış antlaşması imzalanamadı: " + String(res.get("msg", "")))
	else:
		_push_msg("Barış antlaşması imzalandı (%d eyalet kararı uygulandı)." % int(res.get("applied", 0)))
	_refresh_all()

func _build_diplo_panel() -> void:
	diplo_panel = _panel(root, 0.95)
	diplo_panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	diplo_panel.offset_top = 102.0
	diplo_panel.offset_bottom = -132.0
	diplo_panel.offset_left = -456.0
	diplo_panel.offset_right = -8.0
	diplo_panel.visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	diplo_panel.add_child(v)
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	v.add_child(hdr)
	diplo_title = _label("DİPLOMASİ", hdr, 18)
	diplo_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	diplo_title.add_theme_color_override("font_color", Color(0.98, 0.88, 0.56))
	_btn("Savaş", _open_war_panel, hdr, 64, 30, 12)
	_btn("×", func(): diplo_panel.visible = false, hdr, 34, 30, 15)
	diplo_meta = _label("", v, 13, true)
	diplo_stats = _label("", v, 13, true)
	diplo_stats.add_theme_color_override("font_color", Color(0.86, 0.92, 0.98))
	diplo_active = _label("", v, 12, true)
	diplo_active.add_theme_color_override("font_color", Color(0.68, 0.92, 0.72))
	var lbl_act := _label("DİPLOMATİK EYLEMLER", v, 12)
	lbl_act.add_theme_color_override("font_color", Color(0.95, 0.82, 0.48))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(grid)
	var acts: Array = [
		["declare_war", "Savaş İlan Et", Color(0.45, 0.14, 0.14)],
		["justify", "Savaş Gerekçesi (10 PG)", Color(0.38, 0.18, 0.14)],
		["guarantee", "Bağımsızlığı Garanti Et", Color(0.14, 0.30, 0.20)],
		["nap", "Saldırmazlık Paktı", Color(0.16, 0.26, 0.36)],
		["improve", "İlişkileri İyileştir", Color(0.16, 0.28, 0.24)],
		["invite_faction", "İttifaka Davet Et", Color(0.28, 0.24, 0.12)],
		["ask_mil", "Askeri Geçiş İste", Color(0.20, 0.22, 0.28)],
		["offer_mil", "Askeri Geçiş Teklif Et", Color(0.20, 0.22, 0.28)],
		["ask_dock", "Liman Erişimi İste", Color(0.16, 0.24, 0.32)],
		["attache", "Ataşe Gönder (50 PG)", Color(0.26, 0.20, 0.28)],
		["license", "Üretim Lisansı İste", Color(0.22, 0.22, 0.22)],
		["lend_lease", "Lend-Lease Yardımı", Color(0.18, 0.26, 0.18)],
	]
	for row in acts:
		var key: String = String(row[0])
		var txt: String = String(row[1])
		var col: Color = row[2]
		var b: Button = _btn(txt, _on_diplo_act.bind(key), grid, 0, 38, 12)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_color(b, col, Color(0.72, 0.65, 0.45), 1)
		diplo_btns[key] = b

func _on_diplo_act(key: String) -> void:
	if diplo_tag == "" or not world.diplo.has(diplo_tag):
		return
	var res: Dictionary = world.diplo_action(diplo_tag, key)
	_push_msg(String(res.get("msg", "")))
	_refresh_diplo()
	_refresh_top()

func _refresh_diplo() -> void:
	if diplo_panel == null or not diplo_panel.visible or not world.diplo.has(diplo_tag):
		return
	var d: Dictionary = world.diplo[diplo_tag]
	var st_txt: String = "Savaşta" if String(d["status"]) == "savaş" else "Barışta"
	var fac_txt: String = String(d["faction"]) if String(d["faction"]) != "" else "Yok"
	diplo_title.text = "%s (%s)" % [String(d["name"]), String(d["tag"])]
	diplo_meta.text = "İdeoloji: %s · Durum: %s · İttifak: %s · Dünya Gerilimi: %%%d" % [
		String(d["ideology"]), st_txt, fac_txt, int(round(world.world_tension))]
	var wg_txt: String = "Yok"
	if bool(d["war_goal"]):
		wg_txt = "HAZIR"
	elif int(d["justify_days"]) > 0:
		wg_txt = "%d gün" % int(d["justify_days"])
	diplo_stats.text = "Görüş: %+d · İstikrar: %%%d · Savaş Desteği: %%%d · Gerekçe: %s" % [
		int(d["opinion"]), int(d["stability"]), int(d["war_support"]), wg_txt]
	var badges: Array = []
	if bool(d["improving"]):
		badges.append("İlişkiler İyileştiriliyor")
	if bool(d["nap"]):
		badges.append("Saldırmazlık Paktı")
	if bool(d["guaranteed"]):
		badges.append("Garanti Altında")
	if bool(d["mil_access"]):
		badges.append("Askeri Geçiş")
	if bool(d["dock_rights"]):
		badges.append("Liman Erişimi")
	if bool(d["lend_lease"]):
		badges.append("Lend-Lease")
	if bool(d["attache"]):
		badges.append("Ataşe")
	if bool(d["license"]):
		badges.append("Lisans")
	diplo_active.text = ("Aktif: " + " · ".join(badges)) if not badges.is_empty() else "Aktif anlaşma yok."
	if diplo_btns.has("declare_war"):
		diplo_btns["declare_war"].disabled = not bool(d["war_goal"]) or String(d["status"]) == "savaş" or bool(d["nap"])
	if diplo_btns.has("improve"):
		diplo_btns["improve"].text = "İlişkiyi Durdur" if bool(d["improving"]) else "İlişkileri İyileştir"
	if diplo_btns.has("nap"):
		diplo_btns["nap"].text = "Paktı İptal Et" if bool(d["nap"]) else "Saldırmazlık Paktı"
	if diplo_btns.has("guarantee"):
		diplo_btns["guarantee"].text = "Garantiyi Kaldır" if bool(d["guaranteed"]) else "Bağımsızlığı Garanti Et"
	if diplo_btns.has("lend_lease"):
		diplo_btns["lend_lease"].text = "Lend-Lease Durdur" if bool(d["lend_lease"]) else "Lend-Lease Yardımı"

func _build_nation_panel() -> void:
	nation_panel = _panel(root, 0.94)
	nation_panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	nation_panel.offset_top = 102.0
	nation_panel.offset_bottom = -140.0
	nation_panel.offset_left = -436.0
	nation_panel.offset_right = -8.0
	nation_panel.visible = false
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	nation_scroll = sc
	nation_panel.add_child(sc)
	nation_box = VBoxContainer.new()
	nation_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nation_box.add_theme_constant_override("separation", 4)
	nation_box.custom_minimum_size = Vector2(0, 0)
	sc.add_child(nation_box)

func _toggle_nation() -> void:
	_open_nation("focus")

func _open_research() -> void:
	_open_nation("research")

func _open_nation(section: String) -> void:
	if world.player_side == 0:
		return
	_hide_econ_panels()
	if nation_panel.visible and nation_section == section:
		nation_panel.visible = false
		return
	nation_section = section
	nation_panel.visible = true
	build_panel.visible = false
	menu_panel.visible = false
	dipl_panel.visible = false
	_refresh_nation(true)
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(nation_scroll):
		return
	if section == "research" and nation_t2 != null and is_instance_valid(nation_t2):
		nation_scroll.scroll_vertical = int(nation_t2.position.y)
	else:
		nation_scroll.scroll_vertical = 0

func _build_dipl() -> void:
	dipl_panel = _panel(root, 0.96)
	dipl_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	dipl_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	dipl_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	dipl_panel.visible = false
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(500, 0)
	dipl_panel.add_child(v)
	var t := _label("DİPLOMASİ", v, 22)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var dsc := ScrollContainer.new()
	dsc.custom_minimum_size = Vector2(500, 380)
	dsc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(dsc)
	var dinner := VBoxContainer.new()
	dinner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dsc.add_child(dinner)
	dipl_label = _label("", dinner, 14, true)
	dipl_label.custom_minimum_size = Vector2(480, 0)
	dipl_box = VBoxContainer.new()
	dipl_box.add_theme_constant_override("separation", 4)
	dinner.add_child(dipl_box)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(h)
	_btn("Kapat", _toggle_dipl, h, 90, 38, 15)

func _toggle_dipl() -> void:
	_hide_econ_panels()
	if dipl_panel.visible:
		dipl_panel.visible = false
		return
	_sfx_open()
	var s: int = maxi(1, world.player_side)
	var e: int = world.other(s)
	var txt: String = "%s (sen)  ↔  %s\nSavaş: %s\nBölge: %d – %d\nBirlik: %d – %d\nBaşkent: %s / %s\n" % [
		String(world.sides[s]["name"]), String(world.sides[e]["name"]), world.meta_str("war_name", "İspanya İç Savaşı (Temmuz 1936 – Nisan 1939)"),
		world.count_provinces(s), world.count_provinces(e), world.count_units(s), world.count_units(e),
		String(world.provs[int(world.sides[s]["capital"])]["name"]), String(world.provs[int(world.sides[e]["capital"])]["name"])]
	for rid in world.sea_regions.keys():
		var c: int = world.sea_control_of(rid)
		txt += "Deniz · %s: %s\n" % [world.sea_region_name(rid), String(world.sides[c]["name"]) if c >= 1 else "tartışmalı"]
	txt += "\nZafer: düşman başkentini ele geçirince hükümet taşınır (kalan hak: sen %d / rakip %d); haklar bitince başkent düşerse savaş biter. Süre sonu %s: puan (bölge + şehir) farkı %%12'den azsa beraberlik.\n" % [world.CAPITAL_MAX_MOVES - int(world._cap_moves.get(s, 0)), world.CAPITAL_MAX_MOVES - int(world._cap_moves.get(e, 0)), world.meta_str("end_text", "1 Nisan 1939")]
	if world.neutrals.is_empty():
		txt += "\nDış yardım ve yabancı müdahale şimdilik olaylar ve Milli Hedefler üzerinden işler; ayrı bir diplomasi ekranı (ittifak, gönüllü gönderme) sonraki sürümde."
	else:
		txt += "\nTARAFSIZ ÜLKELER\n"
	dipl_label.text = txt
	_rebuild_dipl()
	nation_panel.visible = false
	build_panel.visible = false
	menu_panel.visible = false
	dipl_panel.visible = true

func _rebuild_dipl() -> void:
	for c in dipl_box.get_children():
		c.queue_free()
	var s: int = world.player_side
	for tg in world.neutral_tags():
		var nn: Dictionary = world.neutrals[tg]
		var stt: String = String(nn["state"])
		var ally: String = String(world.sides[int(nn["ally"])]["name"])
		var ln: String = "%s — %s" % [String(nn["name"]), "TARAFSIZ" if stt == "neutral" else ("TESLİM OLDU" if stt == "capitulated" else "SAVAŞTA (%s tarafında)" % ally)]
		var lb: Label = _label(ln, dipl_box, 15)
		lb.add_theme_color_override("font_color", Color(0.95, 0.85, 0.5) if stt == "neutral" else Color(0.6, 0.9, 0.6))
		var dsc: Label = _label(String(nn["desc"]), dipl_box, 12, true)
		dsc.modulate = Color(1, 1, 1, 0.75)
		dsc.custom_minimum_size = Vector2(480, 0)
		if stt == "neutral":
			if s == world.aggressor_side():
				var cost: int = int(world.meta.get("declare_cost", 15))
				var bt: Button = _btn("Savaş ilan et: %s (SG %d)" % [String(nn["name"]), cost], _declare.bind(String(tg)), dipl_box, 0, 38, 14)
				bt.disabled = world.can_declare_war(s, String(tg)) != ""
			else:
				_label("Bu ülkeye saldırı ancak karşı taraf savaş ilan edince başlar; o zamana kadar bölgesine girilemez. Ama sınırına şimdiden savunma hattı çizip birlik konuşlandırabilirsin.", dipl_box, 12, true)

func _declare(tag: String) -> void:
	var err: String = world.cmd_declare_war(world.player_side, tag)
	if err != "":
		_push_msg("Savaş ilan edilemedi: %s" % err)
	else:
		_push_msg("Savaş ilan edildi: %s" % String(world.neutrals[tag]["name"]))
	_rebuild_dipl()
	_refresh_top()
	_refresh_all()

func _refresh_nation(force: bool) -> void:
	if not nation_panel.visible:
		return
	var s: int = world.player_side
	var sig: String = "%s|%d|%d|%d|%d|%s|%s|%s" % [world.date_key(), int(world.pp[s]), int(world.manpower[s]), int(world.air[s]), int(world.conscription[s]), str(world.techs[s]), str(world.research[s]), str(world.focus_active[s])]
	if force or sig != nation_sig:
		nation_sig = sig
		_rebuild_nation()

func _rebuild_nation() -> void:
	for c in nation_box.get_children():
		c.queue_free()
	var s: int = world.player_side
	var sum := _label("SG %d · İnsan gücü %d bin · Hava %d/6 · Seferberlik %d" % [int(world.pp[s]), int(world.manpower[s]), int(world.air[s]), int(world.conscription[s])], nation_box, 14, true)
	sum.add_theme_color_override("font_color", Color(0.95, 0.9, 0.7))
	var t1 := _label("MİLLİ HEDEFLER", nation_box, 15)
	t1.add_theme_color_override("font_color", Color(0.85, 0.8, 0.6))
	var active: Dictionary = world.focus_active[s]
	var fprog: float = world.focus_progress(s)
	for fd in world.focus_tree.get(world.SIDE_KEYS[s], []):
		var fid: String = String(fd["id"])
		var dv := _label(String(fd.get("desc", "")), nation_box, 11, true)
		dv.modulate = Color(1, 1, 1, 0.75)
		if world.focus_done[s].has(fid):
			var dl := _label("[TAMAM] %s" % String(fd["name"]), nation_box, 13)
			dl.add_theme_color_override("font_color", Color(0.5, 0.9, 0.5))
		elif not active.is_empty() and String(active["id"]) == fid:
			_label("%s — %%%d sürüyor" % [String(fd["name"]), int(fprog * 100.0)], nation_box, 13)
		else:
			var err: String = world.focus_available(s, fid)
			if err == "":
				_btn("Başlat: %s (%d gün)" % [String(fd["name"]), int(fd["days"])], _start_focus.bind(fid), nation_box, 0, 34, 13)
			else:
				_label("[kilitli] %s · %s" % [String(fd["name"]), err], nation_box, 12)
	var t2 := _label("ARAŞTIRMA", nation_box, 15)
	nation_t2 = t2
	t2.add_theme_color_override("font_color", Color(0.85, 0.8, 0.6))
	for br in world.tech_defs.keys():
		var td: Dictionary = world.tech_defs[br]
		var lvl: int = int(world.techs[s].get(br, 0))
		var rp: float = world.research_progress(s, String(br))
		var line := _label("%s — Seviye %d/%d · %s" % [String(td["name"]), lvl, int(td["max"]), String(td["desc"])], nation_box, 12, true)
		line.modulate = Color(1, 1, 1, 0.85)
		if rp >= 0.0:
			_label("Araştırılıyor: %%%d" % int(rp * 100.0), nation_box, 12)
		elif lvl < int(td["max"]):
			_btn("Araştır: %s" % String(td["name"]), _start_research.bind(String(br)), nation_box, 0, 32, 13)
	var t3 := _label("KARARLAR", nation_box, 15)
	t3.add_theme_color_override("font_color", Color(0.85, 0.8, 0.6))
	for d in world.decision_defs(s):
		var b := _btn("%s (SG %d)" % [String(d["name"]), int(d["pp"])], _run_decision.bind(String(d["id"])), nation_box, 0, 34, 13)
		b.tooltip_text = String(d["desc"])
		var dl2 := _label(String(d["desc"]), nation_box, 11, true)
		dl2.modulate = Color(1, 1, 1, 0.75)

func _start_focus(fid: String) -> void:
	var err: String = world.cmd_start_focus(world.player_side, fid)
	if err != "":
		_push_msg(err)
	else:
		_push_msg("Milli Hedef başladı.")
		_refresh_nation(true)

func _start_research(branch: String) -> void:
	var err: String = world.cmd_start_research(world.player_side, branch)
	if err != "":
		_push_msg(err)
	else:
		_push_msg("Araştırma başladı.")
		_refresh_nation(true)

func _run_decision(did: String) -> void:
	var err: String = world.cmd_decision(world.player_side, did)
	if err != "":
		_push_msg("Uygulanamadı: %s" % err)
	else:
		_push_msg("Karar uygulandı.")
	_refresh_nation(true)
	_refresh_top()

# ------------------------------------------------------------------ muharebe paneli (v0.5)
func _build_battle_panel() -> void:
	battle_panel = _panel(root, 0.96)
	battle_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	battle_panel.offset_right = -8.0
	battle_panel.offset_left = -8.0
	battle_panel.offset_top = -220.0
	battle_panel.offset_bottom = -220.0
	battle_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	battle_panel.visible = false
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(420, 0)
	v.add_theme_constant_override("separation", 4)
	battle_panel.add_child(v)
	var hr := HBoxContainer.new()
	v.add_child(hr)
	battle_title = _label("MUHAREBE", hr, 16)
	battle_title.add_theme_color_override("font_color", Color(0.9, 0.78, 0.45))
	battle_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn("X", _close_battle, hr, 34, 28, 13)
	battle_bar = ProgressBar.new()
	battle_bar.custom_minimum_size = Vector2(0, 20)
	battle_bar.min_value = 0.0
	battle_bar.max_value = 100.0
	battle_bar.show_percentage = false
	battle_bar_bg = StyleBoxFlat.new()
	battle_bar_bg.bg_color = Color(0.45, 0.2, 0.15)
	battle_bar_bg.set_corner_radius_all(3)
	battle_bar_fg = StyleBoxFlat.new()
	battle_bar_fg.bg_color = Color(0.2, 0.4, 0.6)
	battle_bar_fg.set_corner_radius_all(3)
	battle_bar.add_theme_stylebox_override("background", battle_bar_bg)
	battle_bar.add_theme_stylebox_override("fill", battle_bar_fg)
	v.add_child(battle_bar)
	battle_rt = RichTextLabel.new()
	battle_rt.bbcode_enabled = true
	battle_rt.fit_content = false
	battle_rt.scroll_active = true
	battle_rt.custom_minimum_size = Vector2(0, 360)
	battle_rt.add_theme_font_size_override("normal_font_size", 13)
	battle_rt.add_theme_font_size_override("bold_font_size", 13)
	v.add_child(battle_rt)

func _close_battle() -> void:
	battle_panel.visible = false

# Faktor satiri: renk oyuncunun bakisindan (yesil = senin lehine, kirmizi = aleyhine, gri = notr)
func _fac(label: String, val: String, fav: int, player_att: bool) -> String:
	var col: String = "#b8b3a0"
	var note: String = "nötr"
	if fav != 0:
		var good: bool = (fav > 0) == player_att
		col = "#6fdc7a" if good else "#ff6b5e"
		note = "saldıran lehine" if fav > 0 else "savunan lehine"
	return "[color=%s]●[/color] %s  [b]%s[/b]  [color=#8d8a7c](%s)[/color]\n" % [col, label, val, note]

func _sgn(x: float, eps: float = 0.001) -> int:
	if x > eps:
		return 1
	if x < -eps:
		return -1
	return 0

func _refresh_battle(force: bool = false) -> void:
	_refresh_prod()
	_refresh_air()
	if battle_panel == null or not battle_panel.visible:
		return
	if battle_prov <= 0 or not world.battles_now.has(battle_prov) or not world.battle_stats.has(battle_prov):
		battle_panel.visible = false
		_battle_sig = ""
		return
	var bsig: String = "%d|%d|%d" % [battle_prov, world.hour, world.player_side]
	if not force and bsig == _battle_sig:
		return
	_battle_sig = bsig
	var s: Dictionary = world.battle_stats[battle_prov]
	var side_a: int = int(s["a_side"])
	var side_d: int = int(s["d_side"])
	var pa: bool = side_a == world.player_side
	var pd: Dictionary = world.provs[battle_prov]
	var nm: String = String(pd["name"])
	var cv: Variant = pd["city"]
	if cv != null:
		nm = String(cv["name"])
	battle_title.text = "MUHAREBE: %s" % nm
	var ac: Color = world.sides[side_a]["color"]
	var dc: Color = world.sides[side_d]["color"]
	battle_bar_fg.bg_color = ac
	battle_bar_bg.bg_color = dc
	var share: float = float(s["share"])
	battle_bar.value = clampf(share * 100.0, 2.0, 98.0)
	var an: String = String(world.sides[side_a]["name"])
	var dn: String = String(world.sides[side_d]["name"])
	var m: Dictionary = s["mods"]
	var cnt: float = float(world.bal["counter"])
	var eff_a: float = float(s["A"]) / max(float(m["terr_d"]) * float(m["fort"]), 0.01)
	var eff_d: float = float(s["D"]) * cnt
	var trend: String = "Dengede"
	if share > 0.6:
		trend = "Saldıran üstünlük kuruyor"
	elif share < 0.4:
		trend = "Savunan tutuyor"
	var txt: String = ""
	txt += "[b]Gidişat:[/b] %s  ([color=%s]%s %%%d[/color] / [color=%s]%s %%%d[/color])\n" % [trend, ac.lightened(0.3).to_html(false), an, int(share * 100.0), dc.lightened(0.3).to_html(false), dn, int((1.0 - share) * 100.0)]
	txt += "[b]Ateş gücü:[/b] Saldıran %.0f ↔ Savunan %.0f   [color=#8d8a7c](etkin hasar: %.1f ↔ %.1f)[/color]\n" % [float(s["A"]), float(s["D"]), eff_a, eff_d]
	var wait: int = int(s["a_wait"])
	txt += "[b]Cephe genişliği:[/b] %d / %d birlik saldırıyor%s\n\n" % [int(s["a_n"]), int(s["width"]), (" · +%d sıra bekliyor" % wait) if wait > 0 else ""]
	txt += "[b]Savaşı etkileyen faktörler[/b]\n"
	var terr_name: String = String(TERR_TR.get(String(s["terr"]), String(s["terr"])))
	txt += _fac("Saldıran arazi verimi (%s)" % terr_name, "×%.2f" % float(m["terr_a"]), _sgn(float(m["terr_a"]) - 1.0), pa)
	txt += _fac("Savunma arazisi", "×%.2f" % float(m["terr_d"]), -_sgn(float(m["terr_d"]) - 1.0), pa)
	if float(m["river"]) < 0.999:
		txt += _fac("Nehir geçişi", "×%.2f" % float(m["river"]), -1, pa)
	if float(m["fort"]) > 1.001:
		txt += _fac("Tahkimat / kale", "×%.2f" % float(m["fort"]), -1, pa)
	if int(m.get("bunk", 0)) > 0:
		txt += _fac("Bunker seviyesi (zırh saldırısı zayıflar)", "%d" % int(m["bunk"]), -1, pa)
	if float(m.get("arm", 0.0)) > 0.0:
		txt += _fac("Zırh payı (açık arazide ezme)", "%%%d" % int(float(m["arm"]) * 100.0), 1, pa)
	if float(m.get("comb", 0.0)) > 0.0:
		txt += _fac("Birleşik silahlar (zırh+piyade)", "+%%%d" % int(float(m["comb"]) * 100.0), 1, pa)
	if float(m["ent"]) > 0.005:
		txt += _fac("Savunanın siperi", "+%%%d" % int(float(m["ent"]) * 100.0), -1, pa)
	var wname: String = String(WEATHER_TR.get(String(s["weather"]), String(s["weather"])))
	txt += _fac("Hava durumu (%s)" % wname, "×%.2f" % float(m["weather"]), _sgn(float(m["weather"]) - 1.0), pa)
	var air_d: float = float(m["air_a"]) - float(m["air_d"])
	txt += _fac("Hava desteği", "S %+d%% / D %+d%%" % [int((float(m["air_a"]) - 1.0) * 100.0), int((float(m["air_d"]) - 1.0) * 100.0)], _sgn(air_d, 0.005), pa)
	if float(m.get("plan", 0.0)) > 0.005:
		txt += _fac("Planlama bonusu", "S +%%%d" % int(round(float(m["plan"]) * 100.0)), 1, pa)
	txt += _fac("Komutan", "S +%%%d / D +%%%d" % [int(float(m["gen_a"]) * 100.0), int(float(m["gen_d"]) * 100.0)], _sgn(float(m["gen_a"]) - float(m["gen_d"]), 0.005), pa)
	txt += _fac("Topçu / zırh desteği", "S +%%%d / D +%%%d" % [int((float(m.get("sup_a", 1.0)) - 1.0) * 100.0), int((float(m.get("sup_d", 1.0)) - 1.0) * 100.0)], _sgn(float(m.get("sup_a", 1.0)) - float(m.get("sup_d", 1.0)), 0.01), pa)
	txt += _fac("İkmal", "S %%%d / D %%%d" % [int(float(s["a_sup"]) * 100.0), int(float(s["d_sup"]) * 100.0)], _sgn(float(s["a_sup"]) - float(s["d_sup"]), 0.05), pa)
	txt += _fac("Organizasyon", "S %%%d / D %%%d" % [int(float(s["a_org"]) * 100.0), int(float(s["d_org"]) * 100.0)], _sgn(float(s["a_org"]) - float(s["d_org"]), 0.05), pa)
	if wait > 0:
		txt += _fac("Genişlik sınırı", "%d birlik dışarıda" % wait, -1, pa)
	txt += "\n[b][color=%s]%s — Saldıran (%d)[/color][/b]\n" % [ac.lightened(0.3).to_html(false), an, int(s["a_n"])]
	for e in s["a_units"]:
		txt += "%s  Org %%%d · Can %%%d · Moral %d · İkmal %%%d\n" % [String(e["name"]), int(e["org"]), int(e["hp"]), int(e["moral"]), int(e["sup"])]
	txt += "\n[b][color=%s]%s — Savunan (%d)[/color][/b]\n" % [dc.lightened(0.3).to_html(false), dn, int(s["d_n"])]
	for e2 in s["d_units"]:
		txt += "%s  Org %%%d · Can %%%d · Moral %d · İkmal %%%d\n" % [String(e2["name"]), int(e2["org"]), int(e2["hp"]), int(e2["moral"]), int(e2["sup"])]
	var keep_scroll: float = battle_rt.get_v_scroll_bar().value
	if battle_rt.text != txt:
		battle_rt.text = txt
		battle_rt.get_v_scroll_bar().value = keep_scroll

# ------------------------------------------------------------------ zafer
func _build_victory() -> void:
	victory_panel = _panel(root, 0.97)
	victory_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	victory_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	victory_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	victory_panel.visible = false
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(560, 0)
	v.add_theme_constant_override("separation", 8)
	victory_panel.add_child(v)
	var t := _label("SAVAŞ BİTTİ", v, 30)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	victory_label = _label("", v, 17, true)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(h)
	_btn("Son kaydı yükle", _load_now, h, 160, 40, 15)
	_btn("Kapat", _close_victory, h, 100, 40, 15)

func _on_game_ended() -> void:
	# v0.46.14: ULKE savasi (orn. Irak) sonrasinda oyun devam eder — "SAVAŞ BİTTİ"
	# paneli yalniz gercek oyun sonunda (game_over) acilir; ulke savaslari icin
	# yalniz baris konferansi paneli acilir, oyun akis etmeye devam eder.
	if not world.game_over:
		_push_msg("Savaştaki tüm karşı ülkeler kapitüle oldu — oyun devam ediyor.")
		return
	var w: int = int(world.winner)
	var won: bool = w == world.player_side
	var wn: String = String(world.sides[w]["name"]) if w != 0 else "-"
	var title: String = "BERABERE"
	if w == 0:
		title = "BERABERE"
	elif won:
		title = "ZAFER!"
	else:
		title = "YENİLGİ"
	if world.player_side == 0 and w != 0:
		title = "SAVAŞ BİTTİ"
	victory_label.text = "%s\nKazanan: %s\nBölge %d - %d · Birlik %d - %d\n\nTarih: %s" % [title, wn, world.count_provinces(1), world.count_provinces(2), world.count_units(1), world.count_units(2), world.date_text()]
	victory_panel.visible = true
	_pause_popup()

func _close_victory() -> void:
	victory_panel.visible = false
	_resume_if_idle()

# ------------------------------------------------------------------ dongu
func _process(delta: float) -> void:
	if world == null:
		return
	if _pend_pid != -1 and Time.get_ticks_msec() - _pend_ms >= DBL_WAIT_MS:
		_flush_tap()
	acc += delta
	if acc > 0.35:
		acc = 0.0
		_refresh_top()
		_refresh_chip()
		_refresh_army(false)
		_refresh_bar()
		_refresh_build(false)
		_refresh_nation(false)
		_refresh_battle()
		view.build_mode = build_panel.visible
		view.sel_build_state = sel_state
		var now: int = Time.get_ticks_msec()
		if alert_panel.visible and now > alert_hide_ms:
			_alert_ok()
		var before: int = messages.size()
		while messages.size() > 0 and now - int(messages[0][1]) > 22000:
			messages.pop_front()
		if before != messages.size():
			_render_log()
