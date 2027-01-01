extends VBoxContainer
## General / ordular bolumu (ekranin en alti, HOI4'teki ordu karti konumu).
##   ust  : PlanStrip  -- 6 hucreli serit; 1. hucre savunma hatti dugmesi (birlik/ordu secilince gorunur)
##   alt  : ArmyRow    -- ordu kartlari (+ "+" yeni ordu karti); her kartta durdur / YZ gorusu / saldiri oku / general
## ui.gd istenirse seridin ustune baska bir panel de ekler (hat cizim paneli): add_child + move_child(.., 0).
## Dunyaya (world) BAGLI DEGILDIR: ui.gd veriyi set_data() ile verir, sinyalleri dinler.

const BarTheme := preload("res://src/ui/army_bar/bar_theme.gd")
const PlanStrip := preload("res://src/ui/army_bar/plan_strip.gd")
const ArmyRow := preload("res://src/ui/army_bar/army_row.gd")

signal army_pressed(aid: int)                  # kart govdesine dokunuldu
signal stop_pressed(aid: int)                  # (2) saldiriyi durdur
signal attack_pressed(aid: int)                # (4) saldiri emri ver
signal verdict_pressed(aid: int)               # (3) YZ gorusu simgesine dokunuldu
signal new_pressed()                           # "+" karti
signal line_pressed()                          # (1) savunma hatti dugmesi
signal offense_pressed()                       # (strip 2. hucre) ofansif (taarruz) hatti dugmesi
signal pockets_pressed()                       # (strip 4. hucre) v0.25 cep temizleme
signal stance_pressed()                        # (strip 3. hucre) v0.24 taarruz tarzi

var strip = null
var row = null
var _sig: String = ""

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 3)
	strip = PlanStrip.new()
	strip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	strip.visible = false
	add_child(strip)
	row = ArmyRow.new()
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_child(row)
	strip.line_pressed.connect(_on_line_pressed)
	strip.offense_pressed.connect(_on_offense_pressed)
	strip.stance_pressed.connect(_on_stance_pressed)
	strip.pockets_pressed.connect(func(): pockets_pressed.emit())
	row.army_pressed.connect(_on_army)
	row.stop_pressed.connect(_on_stop)
	row.attack_pressed.connect(_on_attack)
	row.verdict_pressed.connect(_on_verdict)
	row.new_pressed.connect(_on_new)

# list: her ordu icin Dictionary
#   id:int  name:String  general:String  has_general:bool  units:int  color:Color
#   attack:bool  verdict:int (BarTheme.V_*)
# max_w: kart satirinin sigabilecegi en buyuk genislik (tasarim pikseli)
# strip_on: plan seridi gorunsun mu (birlik/ordu secili)   armed: savunma hatti cizim modu   armed_off: ofansif hat cizim modu
func set_data(list: Array, selected_id: int, max_w: float, plus: bool = true, strip_on: bool = false, armed: bool = false, armed_off: bool = false) -> void:
	var sig: String = "%d|%d|%d|%d|%d|%d|" % [selected_id, int(max_w), 1 if plus else 0, 1 if strip_on else 0, 1 if armed else 0, 1 if armed_off else 0]
	for d in list:
		var col: Color = d["color"]
		var aid: int = int(d["id"])
		sig += "%d:%s:%d:%d:%d:%d:%s:%s;" % [aid, String(d["name"]), int(d["units"]), 1 if bool(d["attack"]) else 0,
			int(d["verdict"]), 1 if aid == selected_id else 0, col.to_html(false), String(d.get("general", ""))]
	for d3 in list:
		sig += "%d:%d;" % [int(d3.get("bonus", -1)), 1 if bool(d3.get("waiting", false)) else 0]
	if sig == _sig:
		return
	_sig = sig
	var cards: Array = []
	for d2 in list:
		var c: Dictionary = (d2 as Dictionary).duplicate()
		c["selected"] = int(c["id"]) == selected_id
		cards.append(c)
	row.set_cards(cards, plus, max_w, selected_id)
	strip.visible = strip_on
	strip.set_armed(armed)
	strip.set_armed_off(armed_off)

func set_pockets(on: bool) -> void:
	strip.set_pockets(on)

func set_stance(v: int) -> void:
	strip.set_stance(v)

func _on_stance_pressed() -> void:
	stance_pressed.emit()

func _on_line_pressed() -> void:
	line_pressed.emit()

func _on_offense_pressed() -> void:
	offense_pressed.emit()

func _on_army(aid: int) -> void:
	army_pressed.emit(aid)

func _on_stop(aid: int) -> void:
	stop_pressed.emit(aid)

func _on_attack(aid: int) -> void:
	attack_pressed.emit(aid)

func _on_verdict(aid: int) -> void:
	verdict_pressed.emit(aid)

func _on_new() -> void:
	new_pressed.emit()
