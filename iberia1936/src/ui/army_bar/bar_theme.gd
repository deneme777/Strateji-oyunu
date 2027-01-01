extends RefCounted
## General / ordular paneli (alt panel) -- ortak renk, olcu ve cizim yardimcilari.
## Node degildir. Kullanim:  const BarTheme := preload("res://src/ui/army_bar/bar_theme.gd")
## Tum simgeler kodla cizilir (resim dosyasi yok): her ekran yogunlugunda keskin kalir.

# YZ gorusu degerleri -- world.gd'deki VERDICT_* ile AYNI sayilar
const V_NONE := 0
const V_GOOD := 1
const V_RISKY := 2
const V_BAD := 3

# --- renkler (oyunun koyu/bronz temasi)
const COL_PANEL := Color(0.055, 0.065, 0.085, 0.94)
const COL_SLOT := Color(0.095, 0.110, 0.140, 1.0)
const COL_SLOT_HOVER := Color(0.150, 0.170, 0.210, 1.0)
const COL_SLOT_DOWN := Color(0.045, 0.052, 0.070, 1.0)
const COL_BORDER := Color(0.44, 0.36, 0.20, 1.0)
const COL_BORDER_HI := Color(0.80, 0.66, 0.36, 1.0)
const COL_TEXT := Color(0.92, 0.89, 0.78, 1.0)
const COL_DIM := Color(0.50, 0.48, 0.42, 1.0)
const COL_GOOD := Color(0.38, 0.86, 0.48, 1.0)
const COL_RISK := Color(1.00, 0.82, 0.28, 1.0)
const COL_BAD := Color(0.95, 0.33, 0.30, 1.0)
const COL_ATTACK := Color(0.96, 0.46, 0.20, 1.0)
const COL_DEFENSE := Color(0.46, 0.72, 1.00, 1.0)
const COL_STOP := Color(0.66, 0.72, 0.82, 1.0)
const COL_SILHOUETTE := Color(0.19, 0.21, 0.26, 1.0)
const COL_PORTRAIT_BG := Color(0.075, 0.085, 0.11, 1.0)
const COL_PLATE := Color(0.03, 0.035, 0.05, 0.92)

# --- olculer (tasarim pikseli; oyun 1280x720 tabanli canvas_items olceklemesi kullanir)
const CARD_W := 116.0
const HEAD_H := 38.0
const BODY_H := 78.0
const CARD_H := 116.0          # HEAD_H + BODY_H
const CARD_GAP := 6.0
const PLUS_W := 50.0
const SLOT_W := 34.0
const SLOT_H := 30.0
const SLOT_GAP := 3.0
const SLOT_N := 6
const STRIP_PAD := 4.0

static func with_a(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, a)

static func verdict_color(v: int) -> Color:
	if v == V_GOOD:
		return COL_GOOD
	if v == V_RISKY:
		return COL_RISK
	if v == V_BAD:
		return COL_BAD
	return COL_DIM

static func verdict_text(v: int) -> String:
	if v == V_GOOD:
		return "YZ görüşü: saldırı uygun"
	if v == V_RISKY:
		return "YZ görüşü: riskli"
	if v == V_BAD:
		return "YZ görüşü: kayıp çok, ilerleme imkânı yok"
	return "YZ görüşü: saldırı planı yok"

# Yuvarlak koseli kutu (dolgu + istege bagli kenarlik)
static func box(ci: CanvasItem, r: Rect2, radius: int, fill: Color, border: Color, bw: int) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(radius)
	if bw > 0:
		sb.border_color = border
		sb.set_border_width_all(bw)
	ci.draw_style_box(sb, r)

# ------------------------------------------------------------------ simgeler
static func icon_check(ci: CanvasItem, r: Rect2, col: Color) -> void:
	var s: float = minf(r.size.x, r.size.y)
	var c: Vector2 = r.get_center()
	var w: float = maxf(2.2, s * 0.17)
	var a: Vector2 = c + Vector2(-0.30, 0.02) * s
	var b: Vector2 = c + Vector2(-0.08, 0.25) * s
	var d: Vector2 = c + Vector2(0.32, -0.22) * s
	ci.draw_polyline(PackedVector2Array([a, b, d]), col, w, true)
	ci.draw_circle(a, w * 0.5, col)
	ci.draw_circle(d, w * 0.5, col)

static func icon_exclaim(ci: CanvasItem, r: Rect2, col: Color) -> void:
	var s: float = minf(r.size.x, r.size.y)
	var c: Vector2 = r.get_center()
	var w: float = maxf(2.4, s * 0.19)
	var top: Vector2 = c + Vector2(0.0, -0.32) * s
	var bot: Vector2 = c + Vector2(0.0, 0.07) * s
	ci.draw_line(top, bot, col, w, true)
	ci.draw_circle(top, w * 0.5, col)
	ci.draw_circle(bot, w * 0.5, col)
	ci.draw_circle(c + Vector2(0.0, 0.31) * s, w * 0.62, col)

static func icon_cross(ci: CanvasItem, r: Rect2, col: Color) -> void:
	var s: float = minf(r.size.x, r.size.y)
	var c: Vector2 = r.get_center()
	var w: float = maxf(2.3, s * 0.17)
	var k: float = 0.26 * s
	var p1: Vector2 = c + Vector2(-k, -k)
	var p2: Vector2 = c + Vector2(k, k)
	var p3: Vector2 = c + Vector2(k, -k)
	var p4: Vector2 = c + Vector2(-k, k)
	ci.draw_line(p1, p2, col, w, true)
	ci.draw_line(p3, p4, col, w, true)
	ci.draw_circle(p1, w * 0.5, col)
	ci.draw_circle(p2, w * 0.5, col)
	ci.draw_circle(p3, w * 0.5, col)
	ci.draw_circle(p4, w * 0.5, col)

static func icon_dash(ci: CanvasItem, r: Rect2, col: Color) -> void:
	var s: float = minf(r.size.x, r.size.y)
	var c: Vector2 = r.get_center()
	var w: float = maxf(2.0, s * 0.14)
	ci.draw_line(c + Vector2(-0.22, 0.0) * s, c + Vector2(0.22, 0.0) * s, col, w, true)

# (2) Saldiriyi durdur: kare dugme. Emir YOKKEN ortasi dolu (renkli), emir VARKEN bos.
static func icon_stop(ci: CanvasItem, r: Rect2, filled: bool, col: Color, hot: bool, down: bool) -> void:
	var side: float = minf(r.size.x, r.size.y)
	var c: Vector2 = r.get_center()
	var sq := Rect2(c - Vector2(side, side) * 0.5, Vector2(side, side))
	var fill: Color = COL_SLOT
	if down:
		fill = COL_SLOT_DOWN
	elif hot:
		fill = COL_SLOT_HOVER
	box(ci, sq, 3, fill, col, 2)
	if filled:
		box(ci, sq.grow(-6.0), 2, col, col, 0)

# (4) Saldiri emri: saga bakan uzun ok. Emir VARKEN dolu (turuncu, ilerleyen parlak serit), yokken yalniz kontur.
static func icon_arrow(ci: CanvasItem, r: Rect2, on: bool, col: Color, glow: float) -> void:
	var cy: float = r.position.y + r.size.y * 0.5
	var hl: float = minf(15.0, r.size.x * 0.36)
	var hh: float = minf(11.5, r.size.y * 0.34)
	var sh: float = hh * 0.40
	var x0: float = r.position.x + 1.0
	var x1: float = r.position.x + r.size.x - 1.0
	var xh: float = x1 - hl
	if on:
		ci.draw_rect(Rect2(x0, cy - sh, xh - x0 + 0.5, sh * 2.0), col)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(xh, cy - hh), Vector2(x1, cy), Vector2(xh, cy + hh)]), col)
		var hi: Color = col.lerp(Color(1, 1, 1, 1), 0.45)
		hi.a = 0.55
		var bx: float = x0 + glow * maxf(0.0, xh - x0 - 7.0)
		ci.draw_rect(Rect2(bx, cy - sh, 7.0, sh * 2.0), hi)
	else:
		var pts := PackedVector2Array([
			Vector2(x0, cy - sh), Vector2(xh, cy - sh), Vector2(xh, cy - hh), Vector2(x1, cy),
			Vector2(xh, cy + hh), Vector2(xh, cy + sh), Vector2(x0, cy + sh), Vector2(x0, cy - sh)])
		ci.draw_polyline(pts, col, 1.8, true)

# (1) Savunma hatti: kalkan + hat
static func icon_defense(ci: CanvasItem, r: Rect2, col: Color) -> void:
	var c: Vector2 = r.get_center()
	var k: float = minf(r.size.x, r.size.y)
	var hw: float = k * 0.44
	var top: float = c.y - k * 0.50
	var mid: float = c.y + k * 0.06
	var tip: float = c.y + k * 0.52
	var pts := PackedVector2Array([
		Vector2(c.x - hw, top), Vector2(c.x + hw, top), Vector2(c.x + hw, mid), Vector2(c.x, tip), Vector2(c.x - hw, mid)])
	ci.draw_colored_polygon(pts, with_a(col, 0.22))
	var outline := PackedVector2Array(pts)
	outline.append(pts[0])
	ci.draw_polyline(outline, col, 1.9, true)
	ci.draw_line(Vector2(c.x - hw * 0.62, c.y - k * 0.16), Vector2(c.x + hw * 0.62, c.y - k * 0.16), col, 2.1, true)
	ci.draw_line(Vector2(c.x - hw * 0.36, c.y + k * 0.12), Vector2(c.x + hw * 0.36, c.y + k * 0.12), with_a(col, 0.55), 1.9, true)

# (strip 2. hucre) Ofansif hat: saga uzanan ok + ok ucunun otesinde tirtikli hedef cizgisi
static func icon_offense(ci: CanvasItem, r: Rect2, col: Color) -> void:
	var c: Vector2 = r.get_center()
	var k: float = minf(r.size.x, r.size.y)
	var x0: float = c.x - k * 0.50
	var x1: float = c.x + k * 0.16
	var hh: float = k * 0.30
	var sh: float = k * 0.10
	var xh: float = x1 - k * 0.26
	ci.draw_rect(Rect2(x0, c.y - sh, xh - x0 + 0.5, sh * 2.0), col)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(xh, c.y - hh), Vector2(x1, c.y), Vector2(xh, c.y + hh)]), col)
	var lx: float = c.x + k * 0.38
	var half: float = k * 0.42
	ci.draw_line(Vector2(lx, c.y - half), Vector2(lx, c.y + half), with_a(col, 0.95), 2.2, true)
	for i in range(4):
		var ty: float = c.y - half + half * 2.0 * (float(i) + 0.5) / 4.0
		ci.draw_line(Vector2(lx - 3.0, ty), Vector2(lx + 3.0, ty), with_a(col, 0.8), 1.6, true)

static func icon_plus(ci: CanvasItem, r: Rect2, col: Color, w: float) -> void:
	var c: Vector2 = r.get_center()
	var k: float = minf(r.size.x, r.size.y) * 0.22
	ci.draw_line(c + Vector2(-k, 0.0), c + Vector2(k, 0.0), col, w, true)
	ci.draw_line(c + Vector2(0.0, -k), c + Vector2(0.0, k), col, w, true)

# (5) General gorseli yer tutucusu: sade bust silueti (gorsel sonra gelecek)
static func silhouette(ci: CanvasItem, r: Rect2, col: Color) -> void:
	var cx: float = r.position.x + r.size.x * 0.5
	var hr: float = r.size.x * 0.125
	var head_y: float = r.position.y + 5.0 + hr
	ci.draw_circle(Vector2(cx, head_y), hr, col)
	var rx: float = r.size.x * 0.34
	var sy: float = head_y + hr + 3.0
	var ry: float = r.position.y + r.size.y - sy
	if ry < 3.0:
		return
	var pts := PackedVector2Array()
	var n: int = 16
	for i in range(n + 1):
		var a: float = PI + PI * float(i) / float(n)
		pts.append(Vector2(cx + cos(a) * rx, sy + ry + sin(a) * ry))
	ci.draw_colored_polygon(pts, col)

# ------------------------------------------------------------------ yazi
static func fit_text(font: Font, text: String, fs: int, max_w: float) -> String:
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= max_w:
		return text
	var t: String = text
	while t.length() > 1 and font.get_string_size(t + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > max_w:
		t = t.substr(0, t.length() - 1)
	return t + "…"

static func text_width(font: Font, text: String, fs: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x

# Kalin gorunum: ayni yaziyi 0.7 px kaydirarak iki kez cizer (kalin yazi tipi yok)
static func draw_bold(ci: CanvasItem, font: Font, pos: Vector2, text: String, fs: int, col: Color) -> void:
	ci.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	ci.draw_string(font, pos + Vector2(0.7, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
