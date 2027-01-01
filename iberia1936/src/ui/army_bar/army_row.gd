extends Control
## Ordu kartlari satiri (alt panel). Tum kartlari TEK Control olarak cizer ve dokunmayi kendisi isler:
##   - kisa dokunus: ilgili parcaya (govde / durdur / YZ gorusu / saldiri oku / "+") sinyal gonderir
##   - yatay surukleme veya fare tekerlegi: kart satirini kaydirir (kartlar sigmiyorsa)
## Dokunmatik ve fare ayni yolu kullanir (proje touch->mouse donusumu acik).

const BarTheme := preload("res://src/ui/army_bar/bar_theme.gd")
const ArmyCard := preload("res://src/ui/army_bar/army_card.gd")

signal army_pressed(aid: int)
signal stop_pressed(aid: int)
signal attack_pressed(aid: int)
signal verdict_pressed(aid: int)
signal new_pressed()

const DRAG_PX := 12.0      # bu kadar yatay hareket = kaydirma
const CANCEL_PX := 16.0    # kaydirma yokken bu kadar hareket = dokunus iptal
const PART_PLUS := "plus"

var cards: Array = []            # ArmyCard verisi (Dictionary) listesi
var show_plus: bool = true
var scroll_x: float = 0.0

var _hover_i: int = -2           # -2 yok, -1 "+" karti, >=0 kart indeksi
var _hover_part: String = ""
var _pressed: bool = false       # satir icinde bir yerde basili (bosluk dahil): surukleyerek kaydirma buradan baslar
var _down_i: int = -2
var _down_part: String = ""
var _drag: bool = false
var _drag_x0: float = 0.0
var _scroll0: float = 0.0
var _press_pos: Vector2 = Vector2.ZERO
var _t: float = 0.0
var _acc: float = 0.0

func _init() -> void:
	custom_minimum_size = Vector2(BarTheme.PLUS_W, BarTheme.CARD_H)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_NONE
	clip_contents = true

func _ready() -> void:
	set_process(false)

# ------------------------------------------------------------------ veri / yerlesim
func content_width() -> float:
	var n: int = cards.size()
	var w: float = float(n) * (BarTheme.CARD_W + BarTheme.CARD_GAP)
	if show_plus:
		return w + BarTheme.PLUS_W
	return maxf(0.0, w - BarTheme.CARD_GAP)

func max_scroll() -> float:
	return maxf(0.0, content_width() - size.x)

func _card_x(i: int) -> float:
	return float(i) * (BarTheme.CARD_W + BarTheme.CARD_GAP) - scroll_x

# Kartlari ayarlar. max_w: satirin gorunur en buyuk genisligi (ekrana gore).
func set_cards(list: Array, plus: bool, max_w: float, selected_id: int) -> void:
	var prev_sel: int = -1
	for c in cards:
		if bool(c.get("selected", false)):
			prev_sel = int(c["id"])
	cards = list
	show_plus = plus
	var vis_w: float = minf(content_width(), maxf(max_w, BarTheme.PLUS_W))
	custom_minimum_size = Vector2(maxf(vis_w, BarTheme.PLUS_W), BarTheme.CARD_H)
	var any_attack: bool = false
	for c2 in cards:
		if bool(c2.get("attack", false)):
			any_attack = true
	set_process(any_attack)
	# secim degistiyse secili karti gorunur kil (yerlesim guncellenince)
	if selected_id != prev_sel and selected_id != -1:
		call_deferred("ensure_visible", selected_id)
	else:
		call_deferred("_clamp_scroll")
	queue_redraw()

func ensure_visible(aid: int) -> void:
	for i in range(cards.size()):
		if int(cards[i]["id"]) == aid:
			var x0: float = float(i) * (BarTheme.CARD_W + BarTheme.CARD_GAP)
			var x1: float = x0 + BarTheme.CARD_W
			if x0 < scroll_x:
				scroll_x = x0
			elif x1 > scroll_x + size.x:
				scroll_x = x1 - size.x
			break
	_clamp_scroll()

func _clamp_scroll() -> void:
	var m: float = max_scroll()
	var s: float = clampf(scroll_x, 0.0, m)
	if s != scroll_x:
		scroll_x = s
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_clamp_scroll()
	elif what == NOTIFICATION_MOUSE_EXIT:
		_hover_i = -2
		_hover_part = ""
		queue_redraw()

# ------------------------------------------------------------------ isabet testi
# [kart indeksi, parca]  (-2/"" = bos; -1/"plus" = "+" karti)
func _hit(p: Vector2) -> Array:
	var lx: float = p.x + scroll_x
	var step: float = BarTheme.CARD_W + BarTheme.CARD_GAP
	var i: int = int(floor(lx / step))
	if i >= 0 and i < cards.size():
		var off: float = lx - float(i) * step
		if off <= BarTheme.CARD_W:
			var part: String = ArmyCard.part_at(Vector2(off, p.y))
			if part != "":
				return [i, part]
		return [-2, ""]
	if show_plus and i == cards.size():
		var off2: float = lx - float(cards.size()) * step
		if off2 >= 0.0 and off2 <= BarTheme.PLUS_W and p.y >= 0.0 and p.y < BarTheme.CARD_H:
			return [-1, PART_PLUS]
	return [-2, ""]

func _get_tooltip(at_position: Vector2) -> String:
	var h: Array = _hit(at_position)
	var i: int = int(h[0])
	if i == -1:
		return "Yeni ordu: önce birlikleri seç, sonra +"
	if i >= 0:
		return ArmyCard.tip(cards[i], String(h[1]))
	return ""

# ------------------------------------------------------------------ girdi
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_on_motion(event as InputEventMouseMotion)
	elif event is InputEventMouseButton:
		_on_button(event as InputEventMouseButton)

func _on_motion(mm: InputEventMouseMotion) -> void:
	if not _pressed:
		var h: Array = _hit(mm.position)
		if int(h[0]) != _hover_i or String(h[1]) != _hover_part:
			_hover_i = int(h[0])
			_hover_part = String(h[1])
			queue_redraw()
		return
	if not _drag and absf(mm.position.x - _drag_x0) > DRAG_PX and max_scroll() > 0.0:
		_drag = true
		_down_i = -2
		_down_part = ""
	if _drag:
		scroll_x = clampf(_scroll0 - (mm.position.x - _drag_x0), 0.0, max_scroll())
		queue_redraw()
	elif mm.position.distance_to(_press_pos) > CANCEL_PX:
		_down_i = -2
		_down_part = ""
		queue_redraw()

func _on_button(mb: InputEventMouseButton) -> void:
	if mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			var h: Array = _hit(mb.position)
			_pressed = true
			_down_i = int(h[0])
			_down_part = String(h[1])
			_press_pos = mb.position
			_drag_x0 = mb.position.x
			_scroll0 = scroll_x
			_drag = false
			queue_redraw()
		else:
			var fire_i: int = -2
			var fire_part: String = ""
			if not _drag and _down_i != -2:
				var h2: Array = _hit(mb.position)
				if int(h2[0]) == _down_i and String(h2[1]) == _down_part:
					fire_i = _down_i
					fire_part = _down_part
			_pressed = false
			_down_i = -2
			_down_part = ""
			_drag = false
			queue_redraw()
			if fire_part != "":
				_fire(fire_i, fire_part)
	elif mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_DOWN or mb.button_index == MOUSE_BUTTON_WHEEL_RIGHT):
		scroll_x = clampf(scroll_x + 70.0, 0.0, max_scroll())
		queue_redraw()
	elif mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_LEFT):
		scroll_x = clampf(scroll_x - 70.0, 0.0, max_scroll())
		queue_redraw()

func _fire(i: int, part: String) -> void:
	if part == PART_PLUS:
		new_pressed.emit()
		return
	if i < 0 or i >= cards.size():
		return
	var aid: int = int(cards[i]["id"])
	if part == ArmyCard.PART_STOP:
		stop_pressed.emit(aid)
	elif part == ArmyCard.PART_ATTACK:
		attack_pressed.emit(aid)
	elif part == ArmyCard.PART_VERDICT:
		verdict_pressed.emit(aid)
	elif part == ArmyCard.PART_BODY:
		army_pressed.emit(aid)

# ------------------------------------------------------------------ animasyon + cizim
func _process(delta: float) -> void:
	_t += delta
	_acc += delta
	if _acc >= 0.04:
		_acc = 0.0
		queue_redraw()

func _draw() -> void:
	var n: int = cards.size()
	for i in range(n):
		var x: float = _card_x(i)
		if x > size.x or x + BarTheme.CARD_W < 0.0:
			continue
		var hp: String = _hover_part if _hover_i == i else ""
		var dp: String = _down_part if _down_i == i else ""
		ArmyCard.draw(self, Vector2(x, 0.0), cards[i], hp, dp, _t)
	if show_plus:
		var px: float = _card_x(n)
		if px <= size.x and px + BarTheme.PLUS_W >= 0.0:
			ArmyCard.draw_plus(self, Vector2(px, 0.0), _hover_i == -1, _down_i == -1)
	# kaydirma ipuclari: gizli kart varsa kenarda ok
	var mid: float = BarTheme.CARD_H * 0.5
	if scroll_x > 1.0:
		var l := PackedVector2Array([Vector2(11.0, mid - 10.0), Vector2(4.0, mid), Vector2(11.0, mid + 10.0)])
		draw_polyline(l, BarTheme.with_a(BarTheme.COL_BORDER_HI, 0.9), 3.0, true)
	if scroll_x < max_scroll() - 1.0:
		var rr := PackedVector2Array([Vector2(size.x - 11.0, mid - 10.0), Vector2(size.x - 4.0, mid), Vector2(size.x - 11.0, mid + 10.0)])
		draw_polyline(rr, BarTheme.with_a(BarTheme.COL_BORDER_HI, 0.9), 3.0, true)
