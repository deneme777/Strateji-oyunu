extends Node2D
## Ana sahne: simulasyonu zaman butcesiyle surer (mobilde kare dusmesini onler).

const WorldScript := preload("res://src/sim/world.gd")
const MapViewScript := preload("res://src/view/map_view.gd")
const UIScript := preload("res://src/ui/ui.gd")

## Kare basina simulasyona ayrilan en fazla sure (mikrosaniye). Yuksek hizlarda (4-5) cihaz yetisemezse
## oyun yavaslar ama donmaz.
const SIM_BUDGET_USEC := 9000
const MAX_STEPS_PER_FRAME := 60
const MAX_BACKLOG_HOURS := 24.0

var world
var view
var ui
var acc: float = 0.0
var _input_ms: int = 0
const FPS_ACTIVE := 60
const FPS_IDLE := 30          # v0.26: dokunulmuyorken yarim kare hizi -> daha az isinma ve pil
const FPS_PAUSED := 15        # v0.32: duraklatilmis ve dokunulmuyor -> agir harita golgelendiricisi seyrek calisir
const ACTIVE_MS := 1500

const SCENARIOS := [
	{"id": "iberia", "title": "İber 1936", "sub": "İspanya İç Savaşı · Temmuz 1936 – Nisan 1939\nCumhuriyetçiler ↔ Milliyetçiler"},
	{"id": "west", "title": "Batı Cephesi 1940", "sub": "Fall Gelb · Nisan – Aralık 1940\nAlmanya ↔ Fransa (+ İngiliz seferi kuvveti, Belçika, Hollanda) · Maginot Hattı, zırh tümenleri, diplomasi"},
	{"id": "europe", "title": "Avrupa 1936", "sub": "Ocak 1936 – 1945 · savaş: Eylül 1939\nAlmanya ↔ Fransa, Britanya, Polonya · İzlanda’dan İran’a · ülke seç (TÜRKİYE DAHİL)"}]
var scn_menu: CanvasLayer

func _ready() -> void:
	Engine.max_fps = 60
	_show_menu()

func _show_menu() -> void:
	scn_menu = CanvasLayer.new()
	add_child(scn_menu)
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.09, 0.12, 1.0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scn_menu.add_child(bg)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.add_child(cc)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(520, 0)
	v.add_theme_constant_override("separation", 12)
	cc.add_child(v)
	var t := Label.new()
	t.text = "GRAND STRATEJİ"
	t.add_theme_font_size_override("font_size", 30)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var s := Label.new()
	s.text = "Bir senaryo seç"
	s.add_theme_font_size_override("font_size", 16)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(s)
	for sc in SCENARIOS:
		var b := Button.new()
		b.text = "%s\n%s" % [String(sc["title"]), String(sc["sub"])]
		b.custom_minimum_size = Vector2(0, 92)
		b.add_theme_font_size_override("font_size", 17)
		b.pressed.connect(_start.bind(String(sc["id"])))
		v.add_child(b)

var _started: bool = false

func _start(scn: String) -> void:
	# v0.46.14: cift dokunus / iki parmak ayni karede iki dunnya kurmasin
	if _started:
		return
	_started = true
	if scn_menu != null:
		scn_menu.queue_free()
		scn_menu = null
	world = WorldScript.new()
	world.load_data(scn)
	view = Node2D.new()
	view.set_script(MapViewScript)
	add_child(view)
	view.setup(world)
	ui = CanvasLayer.new()
	ui.set_script(UIScript)
	add_child(ui)
	ui.setup(world, view)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouseButton \
			or event is InputEventMouseMotion or event is InputEventGesture or event is InputEventKey:
		_input_ms = Time.get_ticks_msec()
		Engine.max_fps = FPS_ACTIVE

func _process(delta: float) -> void:
	var active: bool = Time.get_ticks_msec() - _input_ms < ACTIVE_MS
	Engine.max_fps = FPS_ACTIVE if active else FPS_IDLE
	if ui == null or world == null:
		return
	if not active and (ui.speed == 0 or world.game_over):
		Engine.max_fps = FPS_PAUSED
	# kare hizi dusunce sim butcesi buyur: oyun hizi degismez
	var budget: int = SIM_BUDGET_USEC if active else SIM_BUDGET_USEC * 2
	if ui.speed > 0 and not ui.blocked() and not world.game_over:
		acc += delta * float(ui.HOURS_PER_SEC[ui.speed])
		var t0: int = Time.get_ticks_usec()
		var steps: int = 0
		while acc >= 1.0 and steps < MAX_STEPS_PER_FRAME:
			acc -= 1.0
			world.step_hour()
			steps += 1
			if ui.speed == 0 or ui.blocked():
				break
			if Time.get_ticks_usec() - t0 > budget:
				break
		if acc > MAX_BACKLOG_HOURS:
			acc = MAX_BACKLOG_HOURS
	else:
		acc = 0.0

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if ui != null and world != null and ui.game_started:
			if what == NOTIFICATION_APPLICATION_PAUSED:
				ui._pause_popup()
			world.save_game()
