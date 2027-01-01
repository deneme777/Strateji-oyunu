extends Control
## Alt panel (general / ordular) ONIZLEME sahnesi -- oyunu acmadan tum durumlari gormek icin.
## Calistirma: Godot'ta  src/ui/army_bar/preview.tscn  dosyasini ac -> F6 (Sahneyi Calistir).
## Kartlara dokun: govde = sec, kare = saldiriyi durdur, ok = saldiri emri, daire = YZ gorusu (sirayla degisir),
## "+" = yeni ordu, serit 1. hucre = savunma hatti dugmesi (basinca "kurulu" olur, tekrar basinca kapanir).

const BarTheme := preload("res://src/ui/army_bar/bar_theme.gd")
const ArmyBar := preload("res://src/ui/army_bar/army_bar.gd")

var bar = null
var armies: Array = []
var sel: int = 2
var next_id: int = 5
var narrow: bool = false
var armed: bool = false
var armed_off: bool = false
var info: Label = null

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.20, 0.27, 0.34)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var tools := VBoxContainer.new()
	tools.position = Vector2(12.0, 12.0)
	add_child(tools)
	info = Label.new()
	info.text = "Alt panel önizlemesi"
	tools.add_child(info)
	_tool_btn(tools, "Seçili ordu: saldırı emri aç/kapat", _toggle_attack)
	_tool_btn(tools, "Seçili ordu: YZ görüşü sıradaki", _cycle_verdict)
	_tool_btn(tools, "Ordu ekle", _add_army)
	_tool_btn(tools, "Ordu sil (sonuncu)", _del_army)
	_tool_btn(tools, "Dar ekran aç/kapat (kaydırma testi)", _toggle_narrow)
	armies = [
		_mk(1, "1. Ordu", 12, Color(1.00, 0.83, 0.00), false, BarTheme.V_NONE),
		_mk(2, "2. Ordu", 9, Color(0.00, 0.90, 1.00), true, BarTheme.V_GOOD),
		_mk(3, "3. Ordu", 7, Color(1.00, 0.24, 0.94), false, BarTheme.V_RISKY),
		_mk(4, "4. Ordu", 14, Color(0.49, 1.00, 0.00), true, BarTheme.V_BAD),
	]
	bar = ArmyBar.new()
	add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bar.offset_top = -10.0
	bar.offset_bottom = -10.0
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.army_pressed.connect(_on_army)
	bar.stop_pressed.connect(_on_stop)
	bar.attack_pressed.connect(_on_attack)
	bar.verdict_pressed.connect(_on_verdict)
	bar.new_pressed.connect(_add_army)
	bar.line_pressed.connect(_on_line)
	bar.offense_pressed.connect(_on_offense)
	_refresh()

func _tool_btn(parent: Node, text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	parent.add_child(b)

func _mk(id: int, nm: String, units: int, col: Color, atk: bool, ver: int) -> Dictionary:
	return {"id": id, "name": nm, "general": "", "has_general": id % 2 == 0, "units": units, "color": col,
		"attack": atk, "verdict": ver}

func _find(aid: int) -> int:
	for i in range(armies.size()):
		if int(armies[i]["id"]) == aid:
			return i
	return -1

func _refresh() -> void:
	var w: float = 380.0 if narrow else get_viewport_rect().size.x - 2.0 * 344.0
	bar.set_data(armies, sel, maxf(300.0, w), true, sel != -1, armed, armed_off)

func _say(t: String) -> void:
	info.text = t

func _on_army(aid: int) -> void:
	sel = aid
	_say("Seçildi: %d" % aid)
	_refresh()

func _on_stop(aid: int) -> void:
	var i: int = _find(aid)
	if i != -1:
		armies[i]["attack"] = false
		_say("Saldırı durduruldu: %d" % aid)
		_refresh()

func _on_attack(aid: int) -> void:
	var i: int = _find(aid)
	if i != -1:
		armies[i]["attack"] = true
		_say("Saldırı emri verildi: %d" % aid)
		_refresh()

func _on_verdict(aid: int) -> void:
	var i: int = _find(aid)
	if i != -1:
		armies[i]["verdict"] = (int(armies[i]["verdict"]) + 1) % 4
		_refresh()

func _on_line() -> void:
	armed = not armed
	_say("Savunma hattı çizim modu: %s" % ("açık" if armed else "kapalı"))
	_refresh()

func _on_offense() -> void:
	armed_off = not armed_off
	_say("Taarruz hattı çizim modu: %s" % ("açık" if armed_off else "kapalı"))
	_refresh()

func _toggle_attack() -> void:
	var i: int = _find(sel)
	if i != -1:
		armies[i]["attack"] = not bool(armies[i]["attack"])
		_refresh()

func _cycle_verdict() -> void:
	_on_verdict(sel)

func _add_army() -> void:
	armies.append(_mk(next_id, "%d. Ordu" % next_id, 8, Color.from_hsv(float(next_id) * 0.17, 0.8, 1.0), false, BarTheme.V_NONE))
	sel = next_id
	next_id += 1
	_refresh()

func _del_army() -> void:
	if armies.is_empty():
		return
	var last: Dictionary = armies.pop_back()
	if sel == int(last["id"]):
		sel = int(armies[armies.size() - 1]["id"]) if not armies.is_empty() else -1
	_refresh()

func _toggle_narrow() -> void:
	narrow = not narrow
	_refresh()
