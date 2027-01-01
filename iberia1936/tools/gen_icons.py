#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""HOI4 tarzi UI ikonlarini uretir -> assets/icons/*.png
Altin/tunc tonunda, koyu konturlu, seffaf zeminli 64x64 PNG'ler.
Cizim 4x supersample ile yapilip kucultulur (yumuşak kenar)."""
import math
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "icons"
OUT.mkdir(parents=True, exist_ok=True)

S = 256          # canvas (supersample)
F = 64           # final size
GOLD = (216, 182, 76, 255)
GOLD_D = (160, 128, 48, 255)
DARK = (24, 20, 12, 255)
RED = (188, 78, 58, 255)
SILVER = (205, 200, 180, 255)
TRANS = (0, 0, 0, 0)


def canvas():
    im = Image.new("RGBA", (S, S), TRANS)
    return im, ImageDraw.Draw(im)


def scale_poly(pts, k, cx=S / 2, cy=S / 2):
    return [((x - cx) * k + cx, (y - cy) * k + cy) for x, y in pts]


def rot(pts, deg, cx=S / 2, cy=S / 2):
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    return [((x - cx) * c - (y - cy) * s + cx, (x - cx) * s + (y - cy) * c + cy) for x, y in pts]


def shape(d, pts, col, outline=True, k=1.10):
    """Koyu kontur + dolgu."""
    if outline:
        d.polygon(scale_poly(pts, k), fill=DARK)
    d.polygon(pts, fill=col)


def circle(d, cx, cy, r, col, outline=True, ko=1.14):
    if outline:
        d.ellipse([cx - r * ko, cy - r * ko, cx + r * ko, cy + r * ko], fill=DARK)
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=col)


def star_pts(cx, cy, R, r, n=5, rot_deg=-90):
    pts = []
    for i in range(n * 2):
        ang = math.radians(rot_deg + i * 180.0 / n)
        rr = R if i % 2 == 0 else r
        pts.append((cx + rr * math.cos(ang), cy + rr * math.sin(ang)))
    return pts


def ic_pp():
    im, d = canvas()
    circle(d, 128, 128, 96, GOLD)
    d.ellipse([128 - 58, 128 - 58, 128 + 58, 128 + 58], fill=(0, 0, 0, 0))
    d.ellipse([128 - 52, 128 - 52, 128 + 52, 128 + 52], fill=DARK)
    d.polygon(star_pts(128, 130, 46, 19), fill=GOLD)
    return im


def ic_man():
    im, d = canvas()
    circle(d, 128, 88, 40, GOLD)
    shape(d, [(52, 232), (52, 196), (72, 156), (184, 156), (204, 196), (204, 232)], GOLD)
    # omuz vurgusu
    d.polygon([(96, 156), (160, 156), (172, 232), (84, 232)], fill=GOLD_D)
    return im


def ic_air():
    im, d = canvas()
    # govde
    shape(d, [(128, 18), (146, 96), (146, 176), (162, 208), (150, 224),
              (128, 236), (106, 224), (94, 208), (110, 176), (110, 96)], GOLD)
    # kanatlar
    shape(d, [(128, 104), (240, 148), (240, 176), (128, 148), (16, 176), (16, 148)], GOLD)
    # kuyruk
    shape(d, [(128, 186), (184, 208), (184, 228), (128, 214), (72, 228), (72, 208)], GOLD)
    return im


def ic_equip():
    im, d = canvas()
    # tufek (capraz)
    body = [(118, 26), (138, 26), (138, 150), (150, 168), (150, 190), (120, 190),
            (104, 168), (118, 150)]
    stock = [(150, 168), (206, 226), (188, 240), (138, 190)]
    mag = [(112, 150), (142, 150), (138, 196), (108, 186)]
    body = rot(body, -38)
    stock = rot(stock, -38)
    mag = rot(mag, -38)
    shape(d, body, GOLD)
    shape(d, stock, GOLD)
    shape(d, mag, GOLD_D)
    d.ellipse(list(map(lambda v: v - 7, [128, 128])) and
              [128 - 7, 128 - 7, 128 + 7, 128 + 7] if False else [121, 121, 135, 135], fill=DARK)
    return im


def ic_gear(d=None, cx=128, cy=128, R=96, teeth=8, col=GOLD, hole=40):
    own = d is None
    if own:
        im, d = canvas()
    for i in range(teeth):
        a0 = i * 360.0 / teeth
        tooth = [(cx - 24, cy - R - 14), (cx + 24, cy - R - 14),
                 (cx + 18, cy - R + 18), (cx - 18, cy - R + 18)]
        tooth = rot(tooth, a0, cx, cy)
        shape(d, tooth, col)
    circle(d, cx, cy, R, col)
    d.ellipse([cx - hole, cy - hole, cx + hole, cy + hole], fill=(0, 0, 0, 0))
    d.ellipse([cx - hole + 6, cy - hole + 6, cx + hole - 6, cy + hole - 6], fill=DARK)
    return im if own else None


def ic_civ():
    im, _ = canvas()
    ic_gear(ImageDraw.Draw(im), col=GOLD)
    return im


def ic_mil():
    im, d = canvas()
    # fabrika
    base = [(36, 224), (36, 132), (78, 158), (78, 132), (120, 158), (120, 132),
            (162, 158), (162, 92), (196, 92), (196, 224)]
    shape(d, base, RED)
    # baca
    shape(d, [(166, 92), (186, 92), (188, 44), (168, 44)], RED)
    # pencere
    for wx in (60, 104, 148):
        d.rectangle([wx, 186, wx + 26, 208], fill=DARK)
    return im


def ic_focus():
    im, d = canvas()
    # direk
    shape(d, [(64, 36), (84, 36), (84, 232), (64, 232)], GOLD)
    # sancak
    shape(d, [(84, 48), (216, 82), (150, 108), (216, 130), (84, 162)], GOLD)
    d.polygon(star_pts(132, 104, 22, 9), fill=DARK)
    return im


def ic_build():
    im, d = canvas()
    # cekic capraz
    handle = rot([(116, 88), (140, 88), (140, 226), (116, 226)], 40)
    head = rot([(52, 52), (204, 52), (204, 104), (52, 104)], 40, 128, 78)
    shape(d, head, GOLD)
    shape(d, handle, GOLD_D)
    return im


def ic_gear_icon():
    im, _ = canvas()
    ic_gear(ImageDraw.Draw(im), col=SILVER)
    return im


def ic_flag(name, cols):
    im, d = canvas()
    shape(d, [(28, 20), (48, 20), (48, 236), (28, 236)], DARK, outline=False)
    x0, y0, x1, y1 = 48, 40, 232, 176
    n = len(cols)
    hh = (y1 - y0) / n
    for i, c in enumerate(cols):
        d.rectangle([x0, y0 + i * hh, x1, y0 + (i + 1) * hh], fill=c)
    d.rectangle([x0, y0, x1, y1], outline=DARK, width=6)
    return im


def save(im, name):
    im = im.resize((F, F), Image.LANCZOS)
    im.save(OUT / (name + ".png"))
    print("icon:", name)


save(ic_pp(), "pp")
save(ic_man(), "man")
save(ic_air(), "air")
save(ic_equip(), "equip")
save(ic_civ(), "civ")
save(ic_mil(), "mil")
save(ic_focus(), "focus")
save(ic_build(), "build")
save(ic_gear_icon(), "gear")
save(ic_flag("rep", [(170, 60, 150), (230, 190, 60), (170, 60, 150)]), "flag_rep")
save(ic_flag("nac", [(180, 40, 40), (230, 190, 60), (180, 40, 40)]), "flag_nac")
