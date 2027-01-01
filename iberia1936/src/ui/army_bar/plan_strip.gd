extends Control
## Plan seridi (cizim 3, ustteki 6 hucreli serit).
##   Hucre 1 : SAVUNMA HATTI dugmesi -- dokununca hat cizim modu acilir (HOI4'teki savunma hatti emri gibi).
##             Cizim modundayken hucre "kurulu" (mavi, parlak) gorunur; tekrar dokunmak cizimi iptal eder.
##   Hucre 2 : OFANSIF (TAARRUZ) HATTI dugmesi -- ordu secilince: hedef hattini dusman bolgelerine cizersin; ordu kartindaki ok yurutur.
##   Hucre 3 : TAARRUZ TARZI -- dokundukca Dikkatli (1 ok) -> Dengeli (2) -> Agresif (3)
##   Hucre 4 : CEPLERI TEMIZLE -- acikken ordunun bos birlikleri sarilmis dusmana kendiliginden saldirir
##   Hucre 5-6: simdilik bos (ileride gorsel + mekanik olarak doldurulacak)

const BarTheme := preload("res://src/ui/army_bar/bar_theme.gd")

signal line_pressed()        # savunma hatti dugmesine dokunuldu
signal offense_pressed()     # ofansif hat dugmesine dokunuldu
signal pockets_pressed()     # v0.25: cep temizleme ac/kapa
signal stance_pressed()      # v0.24: taarruz tarzi dugmesi (Dikkatli / Dengeli / Agresif)

const CANCEL_PX := 14.0

var armed: bool = false      # savunma hatti cizim modu acik mi
var armed_off: bool = false  # ofansif hat cizim modu acik mi
var pockets: bool = false     # secili orduda cep temizleme acik mi
var stance: int = -1         # secili ordunun tarzi (-1: ordu secili degil)

var _hover: int = -1
var _down: int = -1
var _press_pos: Vector2 = Vector2.ZERO

func _init() -> void:
	custom_minimum_size = strip_size()
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_NONE

static func strip_size() -> Vector2:
	var n: float = float(BarTheme.SLOT_N)
	var inner_w: float = n * BarTheme.SLOT_W + (n - 1.0) * BarTheme.SLOT_GAP
	return Vector2(inner_w + BarTheme.STRIP_PAD * 2.0, BarTheme.SLOT_H + BarTheme.STRIP_PAD * 2.0)

func _slot_rect(i: int) -> Rect2:
	var x: float = BarTheme.STRIP_PAD + float(i) * (BarTheme.SLOT_W + BarTheme.SLOT_GAP)
	return Rect2(x, BarTheme.STRIP_PAD, BarTheme.SLOT_W, BarTheme.SLOT_H)

func _slot_at(p: Vector2) -> int:
	for i in range(BarTheme.SLOT_N):
		if _slot_rect(i).grow(1.5).has_point(p):
			return i
	return -1

func set_armed(on: bool) -> void:
	if on != armed:
		armed = on
		queue_redraw()

func set_stance(v: int) -> void:
	if v != stance:
		stance = v
		queue_redraw()

func set_pockets(on: bool) -> void:
	if on != pockets:
		pockets = on
		queue_redraw()

func set_armed_off(on: bool) -> void:
	if on != armed_off:
		armed_off = on
		queue_redraw()

func _get_tooltip(at_position: Vector2) -> String:
	if _slot_at(at_position) == 3:
		return "Cepleri temizle\nSarılmış düşmana ordunun boş birlikleri kendiliğinden saldırır"
	if _slot_at(at_position) == 2:
		return "Taarruz tarzı\nDikkatli: az kayıp, yorulan geri durur · Dengeli · Agresif: ısrarlı ve yoğun"
	if _slot_at(at_position) == 1:
		return "Taarruz hattı çiz\nOrdu seç → bu düğme → hedef hattının geçeceği düşman bölgelerine dokun → ordu kartındaki ok ile saldırıyı başlat"
	return "Savunma hattı çiz\nBirlikleri veya orduyu seç → bu düğme → hattın geçeceği sınır bölgelerine dokun"

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _down == -1:
			var hv: int = _slot_at(mm.position)
			if hv != _hover:
				_hover = hv
				queue_redraw()
		elif mm.position.distance_to(_press_pos) > CANCEL_PX:
			_down = -1
			queue_redraw()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			_down = _slot_at(mb.position)
			_press_pos = mb.position
			queue_redraw()
		else:
			var up: int = _slot_at(mb.position)
			var was: int = _down
			_down = -1
			queue_redraw()
			if was == up:
				if was == 0:
					line_pressed.emit()
				elif was == 1:
					offense_pressed.emit()
				elif was == 2:
					stance_pressed.emit()
				elif was == 3:
					pockets_pressed.emit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_hover = -1
		queue_redraw()

# Ust uste ok uclari: 1 Dikkatli, 2 Dengeli, 3 Agresif
func _draw_stance(r: Rect2) -> void:
	var fill: Color = BarTheme.COL_SLOT
	if _down == 2:
		fill = BarTheme.COL_SLOT_DOWN
	elif _hover == 2:
		fill = BarTheme.COL_SLOT_HOVER
	BarTheme.box(self, r, 4, fill, BarTheme.COL_BORDER, 2)
	var cols: Array = [Color(0.45, 0.80, 0.95), Color(0.98, 0.84, 0.35), Color(1.0, 0.45, 0.25)]
	var n: int = 2 if stance < 0 else stance + 1
	var col: Color = BarTheme.COL_DIM if stance < 0 else cols[stance]
	var c: Vector2 = r.get_center()
	var hw: float = r.size.x * 0.24
	var y0: float = c.y - float(n - 1) * 4.0
	for k in range(n):
		var y: float = y0 + float(k) * 8.0
		draw_polyline(PackedVector2Array([Vector2(c.x - hw, y + 3.0), Vector2(c.x, y - 4.0), Vector2(c.x + hw, y + 3.0)]), col, 2.6, true)

# Cember icine dogru dort ok: cep temizleme. Acikken yesil zemin.
func _draw_pockets(r: Rect2) -> void:
	var fill: Color = Color(0.10, 0.36, 0.18) if pockets else BarTheme.COL_SLOT
	if _down == 3:
		fill = BarTheme.COL_SLOT_DOWN
	elif _hover == 3 and not pockets:
		fill = BarTheme.COL_SLOT_HOVER
	BarTheme.box(self, r, 4, fill, BarTheme.COL_BORDER, 2)
	var col: Color = Color(0.70, 1.0, 0.75) if pockets else BarTheme.COL_DIM
	var c: Vector2 = r.get_center()
	var rad: float = r.size.x * 0.34
	draw_circle(c, 2.6, col)
	for k in range(4):
		var dv: Vector2 = Vector2.from_angle(PI * 0.25 + PI * 0.5 * float(k))
		var tip: Vector2 = c + dv * 4.5
		var side_v := Vector2(-dv.y, dv.x)
		draw_line(c + dv * rad, tip, col, 2.0, true)
		draw_polyline(PackedVector2Array([tip + dv * 3.5 + side_v * 3.0, tip, tip + dv * 3.5 - side_v * 3.0]), col, 2.0, true)

func _draw() -> void:
	BarTheme.box(self, Rect2(Vector2.ZERO, size), 6, BarTheme.COL_PANEL, BarTheme.COL_BORDER, 2)
	for i in range(BarTheme.SLOT_N):
		var r: Rect2 = _slot_rect(i)
		if i == 2:
			_draw_stance(r)
			continue
		if i == 3:
			_draw_pockets(r)
			continue
		if i > 3:
			# 5-6: simdilik bos hucreler (rezerve)
			BarTheme.box(self, r, 4, BarTheme.with_a(BarTheme.COL_SLOT, 0.55), BarTheme.with_a(BarTheme.COL_BORDER, 0.45), 1)
			continue
		var is_armed: bool = armed if i == 0 else armed_off
		var accent: Color = BarTheme.COL_DEFENSE if i == 0 else BarTheme.COL_ATTACK
		var fill: Color = BarTheme.COL_SLOT
		var edge: Color = BarTheme.COL_BORDER
		var icon_col: Color = accent
		if is_armed:
			fill = Color(0.09, 0.19, 0.33, 1.0) if i == 0 else Color(0.30, 0.15, 0.07, 1.0)
			edge = accent
			icon_col = accent.lightened(0.35)
		if _down == i:
			fill = BarTheme.COL_SLOT_DOWN
			edge = BarTheme.COL_BORDER_HI
		elif _hover == i and not is_armed:
			fill = BarTheme.COL_SLOT_HOVER
			edge = BarTheme.COL_BORDER_HI
		BarTheme.box(self, r, 4, fill, edge, 2)
		if i == 0:
			BarTheme.icon_defense(self, r.grow(-4.0), icon_col)
		else:
			BarTheme.icon_offense(self, r.grow(-4.0), icon_col)
