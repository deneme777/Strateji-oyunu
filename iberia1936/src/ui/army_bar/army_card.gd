extends RefCounted
## Tek bir ordu kartinin CIZIMI ve isabet testi (Node degil; ArmyRow icinden cagrilir).
##
## Kart yerlesimi (cizim 3):
##   ustte baslik satiri:  [2 durdur ■] | [3 YZ gorusu] [4 saldiri oku →]
##   altta govde:          [5 general gorseli (simdilik siluet)] + isim levhasi (ordu adi, birlik sayisi)
##
## Kart verisi (Dictionary):
##   id:int  name:String  general:String  has_general:bool  units:int  color:Color
##   selected:bool  attack:bool (saldiri emri var mi)  verdict:int (BarTheme.V_*)
##   bonus:int (v0.24 planlama bonusu %, -1 = plan yok)  waiting:bool (savas ilani bekliyor)

const BarTheme := preload("res://src/ui/army_bar/bar_theme.gd")

const PART_STOP := "stop"
const PART_VERDICT := "verdict"
const PART_ATTACK := "attack"
const PART_BODY := "body"

# Parca dikdortgenleri (kart yerel koordinati)
static func rect_stop() -> Rect2:
	return Rect2(4.0, 4.0, 32.0, BarTheme.HEAD_H - 8.0)

static func rect_verdict() -> Rect2:
	return Rect2(40.0, 4.0, 26.0, BarTheme.HEAD_H - 8.0)

static func rect_attack() -> Rect2:
	return Rect2(70.0, 4.0, BarTheme.CARD_W - 74.0, BarTheme.HEAD_H - 8.0)

# p: kartin sol ustune gore konum. Dokunma alani gorselden biraz genistir (parmak icin).
static func part_at(p: Vector2) -> String:
	if p.x < 0.0 or p.y < 0.0 or p.x >= BarTheme.CARD_W or p.y >= BarTheme.CARD_H:
		return ""
	if p.y < BarTheme.HEAD_H:
		if p.x < 39.0:
			return PART_STOP
		if p.x < 69.0:
			return PART_VERDICT
		return PART_ATTACK
	return PART_BODY

static func tip(d: Dictionary, part: String) -> String:
	var nm: String = String(d.get("name", ""))
	if part == PART_STOP:
		if bool(d.get("attack", false)):
			return "Saldırıyı durdur (%s)" % nm
		return "Saldırı emri yok"
	if part == PART_ATTACK:
		if bool(d.get("waiting", false)) and bool(d.get("attack", false)):
			return "Sınırda toplanıyor, savaş ilanı bekleniyor (%s)" % nm
		if bool(d.get("attack", false)):
			return "Saldırı emri verildi (%s)" % nm
		return "Saldırı emri ver (%s)" % nm
	if part == PART_VERDICT:
		return BarTheme.verdict_text(int(d.get("verdict", 0)))
	var g: String = String(d.get("general", ""))
	return "%s · %d birlik\nKomutan: %s" % [nm, int(d.get("units", 0)), g if g != "" else "yok"]

# pos: kartin sol ust kosesi (cizen Control'un yerel koordinati)
# hover/down: "" ya da PART_*;  t: animasyon zamani (sn)
static func draw(ci: Control, pos: Vector2, d: Dictionary, hover: String, down: String, t: float) -> void:
	var w: float = BarTheme.CARD_W
	var h: float = BarTheme.CARD_H
	var head_h: float = BarTheme.HEAD_H
	var army_col: Color = d.get("color", Color(0.8, 0.8, 0.8))
	var selected: bool = bool(d.get("selected", false))
	var attack_on: bool = bool(d.get("attack", false))
	var verdict: int = int(d.get("verdict", 0))
	var font: Font = ci.get_theme_default_font()
	ci.draw_set_transform(pos)

	# --- cerceve: ordu renginde; secili ise parlak + kalin
	var bord: Color = army_col
	if selected:
		bord = army_col.lerp(Color(1, 1, 1, 1), 0.55)
	elif hover == PART_BODY:
		bord = army_col.lightened(0.18)
	BarTheme.box(ci, Rect2(0.0, 0.0, w, h), 5, BarTheme.COL_PANEL, bord, 3 if selected else 2)

	# --- govde: general gorseli yer tutucusu
	var pr := Rect2(3.0, head_h + 1.0, w - 6.0, BarTheme.BODY_H - 5.0)
	BarTheme.box(ci, pr, 3, BarTheme.COL_PORTRAIT_BG, BarTheme.COL_PORTRAIT_BG, 0)
	var sil: Color = BarTheme.COL_SILHOUETTE
	if not bool(d.get("has_general", false)):
		sil = sil.darkened(0.35)
	BarTheme.silhouette(ci, Rect2(pr.position, Vector2(pr.size.x, pr.size.y - 18.0)), sil)
	if down == PART_BODY:
		BarTheme.box(ci, pr, 3, Color(0, 0, 0, 0.30), Color(0, 0, 0, 0), 0)

	# --- v0.24: planlama bonusu (sag ust) ve savas bekleme isareti (sol ust)
	var bonus: int = int(d.get("bonus", -1))
	if bonus >= 0:
		var bt: String = "+%%%d" % bonus
		var bw: float = BarTheme.text_width(font, bt, 10) + 6.0
		var br := Rect2(pr.end.x - bw - 1.0, pr.position.y + 1.0, bw, 13.0)
		BarTheme.box(ci, br, 3, Color(0.03, 0.04, 0.05, 0.85), Color(0, 0, 0, 0), 0)
		ci.draw_string(font, br.position + Vector2(3.0, 10.0), bt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.55, 0.95, 0.60) if bonus > 0 else BarTheme.COL_DIM)
	if bool(d.get("waiting", false)):
		var wr := Rect2(pr.position.x + 1.0, pr.position.y + 1.0, 13.0, 13.0)
		BarTheme.box(ci, wr, 3, Color(0.03, 0.04, 0.05, 0.85), Color(0, 0, 0, 0), 0)
		var wc: Vector2 = wr.get_center()
		ci.draw_arc(wc, 4.5, 0.0, TAU, 16, Color(0.60, 0.75, 1.0), 1.4, true)
		ci.draw_polyline(PackedVector2Array([wc + Vector2(0.0, -3.0), wc, wc + Vector2(2.5, 1.0)]), Color(0.60, 0.75, 1.0), 1.4, true)

	# --- isim levhasi: ordu adi (solda) + birlik sayisi (sagda)
	var plate := Rect2(3.0, head_h + BarTheme.BODY_H - 21.0, w - 6.0, 18.0)
	BarTheme.box(ci, plate, 3, BarTheme.COL_PLATE, BarTheme.COL_PLATE, 0)
	var cnt: String = str(int(d.get("units", 0)))
	var cw: float = BarTheme.text_width(font, cnt, 12) + 1.0
	var nm: String = BarTheme.fit_text(font, String(d.get("name", "")), 11, plate.size.x - cw - 14.0)
	ci.draw_string(font, plate.position + Vector2(5.0, 13.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, BarTheme.COL_TEXT)
	BarTheme.draw_bold(ci, font, plate.position + Vector2(plate.size.x - 5.0 - cw, 13.5), cnt, 12, army_col.lerp(Color(1, 1, 1, 1), 0.35))

	# --- baslik ayiricilari
	ci.draw_line(Vector2(3.0, head_h), Vector2(w - 3.0, head_h), BarTheme.COL_BORDER, 1.5)
	ci.draw_line(Vector2(38.0, 6.0), Vector2(38.0, head_h - 6.0), BarTheme.with_a(BarTheme.COL_BORDER, 0.6), 1.0)

	# --- (2) saldiriyi durdur: emir yokken ortasi dolu
	var stop_filled: bool = not attack_on
	var stop_col: Color = BarTheme.COL_STOP if stop_filled else BarTheme.COL_DIM
	BarTheme.icon_stop(ci, rect_stop(), stop_filled, stop_col, hover == PART_STOP, down == PART_STOP)

	# --- (3) YZ gorusu: yesil tik / sari unlem / kirmizi capraz / (plan yok: soluk tire)
	var vr: Rect2 = rect_verdict()
	var vc: Vector2 = vr.get_center()
	var vcol: Color = BarTheme.verdict_color(verdict)
	ci.draw_circle(vc, 12.0, Color(0.04, 0.045, 0.06, 1.0))
	ci.draw_arc(vc, 12.0, 0.0, TAU, 36, BarTheme.with_a(vcol, 0.9 if verdict != BarTheme.V_NONE else 0.45), 1.8, true)
	var ir := Rect2(vc - Vector2(7.5, 7.5), Vector2(15.0, 15.0))
	if verdict == BarTheme.V_GOOD:
		BarTheme.icon_check(ci, ir, vcol)
	elif verdict == BarTheme.V_RISKY:
		BarTheme.icon_exclaim(ci, ir, vcol)
	elif verdict == BarTheme.V_BAD:
		BarTheme.icon_cross(ci, ir, vcol)
	else:
		BarTheme.icon_dash(ci, ir, BarTheme.COL_DIM)

	# --- (4) saldiri emri: saga uzun ok
	var acol: Color = BarTheme.COL_ATTACK if attack_on else BarTheme.COL_DIM
	if hover == PART_ATTACK:
		acol = acol.lightened(0.2)
	if down == PART_ATTACK:
		acol = acol.darkened(0.25)
	var glow: float = 0.5 + 0.5 * sin(t * 2.2)
	BarTheme.icon_arrow(ci, rect_attack(), attack_on, acol, glow)

	ci.draw_set_transform(Vector2.ZERO)

# "+" karti (yeni ordu): kart boyunda, soluk yesil kenarli
static func draw_plus(ci: Control, pos: Vector2, hover: bool, down: bool) -> void:
	var w: float = BarTheme.PLUS_W
	var h: float = BarTheme.CARD_H
	var font: Font = ci.get_theme_default_font()
	ci.draw_set_transform(pos)
	var edge: Color = BarTheme.with_a(BarTheme.COL_GOOD, 0.85 if hover else 0.55)
	var fill: Color = BarTheme.with_a(BarTheme.COL_PANEL, 0.7)
	if down:
		fill = BarTheme.with_a(BarTheme.COL_SLOT_DOWN, 0.9)
	BarTheme.box(ci, Rect2(0.0, 0.0, w, h), 5, fill, edge, 2)
	BarTheme.icon_plus(ci, Rect2(0.0, 0.0, w, h - 14.0), BarTheme.COL_GOOD, 3.0)
	var lw: float = BarTheme.text_width(font, "Ordu", 10)
	ci.draw_string(font, Vector2((w - lw) * 0.5, h - 6.0), "Ordu", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, BarTheme.with_a(BarTheme.COL_GOOD, 0.9))
	ci.draw_set_transform(Vector2.ZERO)
